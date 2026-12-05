-- 0130 — CR-071 (product owner's final decision, 2026-12-05): NO MANDATORY HUMAN APPROVAL OF EVERY ORDINARY PHOTO.
--
-- CR-070 (0129) published only SYNTHETIC accounts' photos on upload. The owner's final decision removes that
-- distinction on DEV: every account's ordinary photo goes live on upload; moderation remains for photos that are
-- HELD (PhotoGuard flagged it and the person used it anyway, or the check could not run), photos of a person with an
-- open REPORT, and photos sent back to review by a later report. Production auto-publication stays DISABLED.
--
--   * `policy.environment` — which kind of environment THIS database is. Append-only, set by hand with an approver and
--     a reason. NO MIGRATION SETS IT: a database that was never marked is `unmarked`, and an unmarked, beta or
--     production database can never use the new mode.
--   * a third publication mode, `dev_all_auto`: publishes ANY account's unheld upload, and ONLY while the database is
--     marked `dev` — checked when the mode is chosen AND again at every publication (fail closed).
--   * SECRET SPARK gets the same upload experience (README §5 visibility rules unchanged: approved is still not shared;
--     only a per-connection grant after chat unlock lets anyone see it, `app.secret_spark_access`).
--   * a report re-queues the person's policy-published Secret Spark too; the queue and decision handle it.
--   * `app.publish_waiting()` publishes what is waiting and eligible, both kinds (for when a mode is switched on).
begin;

-- ================================================================ 1. the environment marker
create table policy.environment (
  version     integer primary key check (version >= 1),
  kind        text not null check (kind in ('dev', 'beta', 'production')),
  approver    text not null check (btrim(approver) <> ''),
  reason      text not null check (btrim(reason) <> ''),
  decided_at  timestamptz not null default now()
);
comment on table policy.environment is
  'CR-071. Which kind of environment this database is. Append-only; set by hand, NEVER by a migration. Unmarked is
   treated as not-dev everywhere.';
alter table policy.environment enable row level security;
revoke all on policy.environment from public, anon, authenticated;
create trigger environment_append_only before update or delete on policy.environment
  for each row execute function policy.photo_publication_append_only();

create or replace function app.environment_kind() returns text
language sql stable security definer set search_path = policy, pg_temp as $$
  select coalesce((select e.kind from policy.environment e order by e.version desc limit 1), 'unmarked')
$$;
revoke all on function app.environment_kind() from public, anon, authenticated;

create or replace function policy.mark_environment(p_kind text, p_approver text, p_reason text) returns integer
language plpgsql security definer set search_path = policy, app, audit, pg_temp as $$
declare v integer;
begin
  if btrim(coalesce(p_approver, '')) = '' or btrim(coalesce(p_reason, '')) = '' then
    raise exception 'environment_requires_approver_and_reason' using errcode = '22023';
  end if;
  lock table policy.environment in exclusive mode;
  v := coalesce((select max(version) from policy.environment), 0) + 1;
  insert into policy.environment (version, kind, approver, reason) values (v, p_kind, p_approver, p_reason);
  perform app.audit_write('environment.marked', 'policy', 'environment', 'operator', null, null,
                          jsonb_build_object('kind', p_kind, 'version', v, 'approver', p_approver), p_reason);
  return v;
end $$;
revoke all on function policy.mark_environment(text, text, text) from public, anon, authenticated;

-- ================================================================ 2. the DEV-only mode
alter table policy.photo_publication drop constraint photo_publication_mode_check;
alter table policy.photo_publication add constraint photo_publication_mode_check
  check (mode in ('human_review', 'synthetic_auto', 'dev_all_auto'));
comment on table policy.photo_publication is
  'CR-070/CR-071. How an uploaded photo becomes visible. Append-only; the highest version is current.
   synthetic_auto: synthetic accounts only. dev_all_auto: every account, ONLY in a database marked dev. There is no
   mode that auto-publishes real people outside DEV.';

create or replace function policy.set_photo_publication(p_mode text, p_approver text, p_reason text)
returns integer
language plpgsql security definer set search_path = policy, app, audit, pg_temp
as $$
declare v_old record; v_new integer;
begin
  if btrim(coalesce(p_approver, '')) = '' then
    raise exception 'photo_publication_requires_approver' using errcode = '22023';
  end if;
  if btrim(coalesce(p_reason, '')) = '' then
    raise exception 'photo_publication_requires_reason' using errcode = '22023';
  end if;
  if p_mode = 'dev_all_auto' and app.environment_kind() <> 'dev' then
    raise exception 'dev_all_auto_requires_dev_environment' using errcode = 'insufficient_privilege';
  end if;
  lock table policy.photo_publication in exclusive mode;
  select * into v_old from app.photo_publication_current();
  v_new := v_old.version + 1;
  insert into policy.photo_publication (version, mode, approver, reason) values (v_new, p_mode, p_approver, p_reason);
  perform app.audit_write('photo_publication.changed', 'policy', 'photo_publication', 'operator', null,
                          jsonb_build_object('mode', v_old.mode, 'version', v_old.version),
                          jsonb_build_object('mode', p_mode, 'version', v_new, 'approver', p_approver), p_reason,
                          null, v_new);
  return v_new;
end;
$$;
revoke all on function policy.set_photo_publication(text, text, text) from public, anon, authenticated;

-- May THIS account's unheld upload be published by policy right now? One decision for both kinds of photo.
create or replace function app.policy_may_publish(p_user_id uuid, p_hold boolean)
returns integer   -- the policy version that allows it, or null
language plpgsql stable security definer set search_path = app, pg_temp
as $$
declare v_policy record;
begin
  if coalesce(p_hold, true) then return null; end if;                 -- held or unknown: a human decides
  if exists (select 1 from app.user_reports r where r.subject_id = p_user_id and r.reviewed_at is null) then
    return null;                                                      -- an open report: a human decides
  end if;
  select * into v_policy from app.photo_publication_current();
  if v_policy.mode = 'dev_all_auto' and app.environment_kind() = 'dev' then return v_policy.version; end if;
  if v_policy.mode = 'synthetic_auto' and app.is_synthetic_account(p_user_id) then return v_policy.version; end if;
  return null;
end;
$$;
revoke all on function app.policy_may_publish(uuid, boolean) from public, anon, authenticated;

create or replace function app.publish_on_upload(p_user_id uuid, p_id uuid, p_hold boolean)
returns text
language plpgsql volatile security definer set search_path = app, pg_temp
as $$
declare v_row app.profile_media; v_version integer; v_mode text;
begin
  select * into v_row from app.profile_media
   where id = p_id and user_id = p_user_id and uploaded_at is not null and retired_at is null
   for update;
  if not found then raise exception 'unknown photo' using errcode = 'no_data_found'; end if;
  if v_row.state <> 'pending_review' then return v_row.state::text; end if;

  v_version := app.policy_may_publish(p_user_id, p_hold);
  if v_version is null then return 'pending_review'; end if;
  select mode into v_mode from policy.photo_publication where version = v_version;

  update app.profile_media
     set state = 'approved', reviewed_at = now(), reviewed_by = 'policy:photo_publication:v' || v_version,
         review_reason = null, published_by_policy = v_version
   where id = p_id;
  perform app.audit_write(
    p_event_type => 'media.auto_published', p_subject_type => 'user', p_subject_id => p_user_id::text,
    p_actor_type => 'service', p_actor_id => null,
    p_after => jsonb_build_object('photo_id', p_id, 'mode', v_mode),
    p_reason => 'published on upload by photo publication policy (CR-070/CR-071)',
    p_policy_version => v_version);
  return 'approved';
end;
$$;
revoke all on function app.publish_on_upload(uuid, uuid, boolean) from public, anon, authenticated;

-- ================================================================ 3. Secret Spark: the same upload experience
alter table app.secret_sparks
  add column published_by_policy integer references policy.photo_publication(version),
  add column rereview_requested_at timestamptz;
alter table app.secret_sparks add constraint secret_sparks_rereview_only_policy_published
  check (rereview_requested_at is null or published_by_policy is not null);

create or replace function app.publish_secret_spark_on_upload(p_user_id uuid, p_id uuid, p_hold boolean)
returns text
language plpgsql volatile security definer set search_path = app, pg_temp
as $$
declare v_row app.secret_sparks; v_version integer; v_mode text;
begin
  select * into v_row from app.secret_sparks
   where id = p_id and user_id = p_user_id and uploaded_at is not null and retired_at is null
   for update;
  if not found then raise exception 'unknown photo' using errcode = 'no_data_found'; end if;
  if v_row.state <> 'pending_review' then return v_row.state::text; end if;

  v_version := app.policy_may_publish(p_user_id, p_hold);
  if v_version is null then return 'pending_review'; end if;
  select mode into v_mode from policy.photo_publication where version = v_version;

  -- `approved` makes it SHAREABLE, never visible: nobody sees it without a grant after chat unlock (0127).
  update app.secret_sparks
     set state = 'approved', reviewed_at = now(), reviewed_by = 'policy:photo_publication:v' || v_version,
         review_reason = null, published_by_policy = v_version
   where id = p_id;
  perform app.audit_write(
    p_event_type => 'media.auto_published', p_subject_type => 'user', p_subject_id => p_user_id::text,
    p_actor_type => 'service', p_actor_id => null,
    p_after => jsonb_build_object('photo_id', p_id, 'kind', 'secret_spark', 'mode', v_mode),
    p_reason => 'approved on upload by photo publication policy (CR-071)',
    p_policy_version => v_version);
  return 'approved';
end;
$$;
revoke all on function app.publish_secret_spark_on_upload(uuid, uuid, boolean) from public, anon, authenticated;

-- ================================================================ 4. reports re-queue both kinds
create or replace function app.rereview_on_report() returns trigger
language plpgsql security definer set search_path = app, pg_temp
as $$
begin
  update app.profile_media
     set rereview_requested_at = now()
   where user_id = new.subject_id and state = 'approved' and published_by_policy is not null
     and retired_at is null and rereview_requested_at is null;
  update app.secret_sparks
     set rereview_requested_at = now()
   where user_id = new.subject_id and state = 'approved' and published_by_policy is not null
     and retired_at is null and rereview_requested_at is null;
  return new;
end $$;
revoke all on function app.rereview_on_report() from public, anon, authenticated;

-- ================================================================ 5. backfill: everything waiting that policy allows
create or replace function app.publish_waiting()
returns integer
language plpgsql volatile security definer set search_path = app, pg_temp
as $$
declare r record; n integer := 0;
begin
  for r in select m.id, m.user_id from app.profile_media m
            where m.state = 'pending_review' and m.uploaded_at is not null and m.retired_at is null
  loop
    -- No client hold was ever recorded for these; a waiting photo is published only where policy allows it now.
    if app.publish_on_upload(r.user_id, r.id, false) = 'approved' then n := n + 1; end if;
  end loop;
  for r in select s.id, s.user_id from app.secret_sparks s
            where s.state = 'pending_review' and s.uploaded_at is not null and s.retired_at is null
  loop
    if app.publish_secret_spark_on_upload(r.user_id, r.id, false) = 'approved' then n := n + 1; end if;
  end loop;
  return n;
end;
$$;
revoke all on function app.publish_waiting() from public, anon, authenticated;

-- ================================================================ 6. the review queue and the Secret Spark decision
create or replace function app.media_review_queue_all(p_operator uuid, p_limit integer default 50)
returns jsonb
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare v jsonb; v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 50);
begin
  perform app.require_operator_permission(p_operator, 'media.review');
  select coalesce(jsonb_agg(r order by (r ->> 'uploaded_at')), '[]'::jsonb) into v
    from (
      select * from (
        select jsonb_build_object('photo_id', m.id, 'kind', 'profile', 'bucket', 'profile-media',
                 'user_id', m.user_id, 'display_name', p.display_name, 'position', m.position,
                 'uploaded_at', coalesce(m.rereview_requested_at, m.uploaded_at), 'content_type', m.content_type,
                 'storage_path', m.storage_path, 'rereview', m.state = 'approved') r
          from app.profile_media m left join app.profiles p on p.user_id = m.user_id
         where m.uploaded_at is not null and m.retired_at is null
           and (m.state = 'pending_review' or (m.state = 'approved' and m.rereview_requested_at is not null))
        union all
        select jsonb_build_object('photo_id', s.id, 'kind', 'secret_spark', 'bucket', 'secret-spark',
                 'user_id', s.user_id, 'display_name', p.display_name, 'position', null,
                 'uploaded_at', coalesce(s.rereview_requested_at, s.uploaded_at), 'content_type', s.content_type,
                 'storage_path', s.storage_path, 'rereview', s.state = 'approved')
          from app.secret_sparks s left join app.profiles p on p.user_id = s.user_id
         where s.uploaded_at is not null and s.retired_at is null
           and (s.state = 'pending_review' or (s.state = 'approved' and s.rereview_requested_at is not null))
      ) u order by (r ->> 'uploaded_at') limit v_limit) s;
  v := coalesce((select jsonb_agg(e || jsonb_build_object('waiting',
         (select count(*) from app.profile_media w where w.uploaded_at is not null and w.retired_at is null
             and (w.state = 'pending_review' or (w.state = 'approved' and w.rereview_requested_at is not null)))
         + (select count(*) from app.secret_sparks w where w.uploaded_at is not null and w.retired_at is null
             and (w.state = 'pending_review' or (w.state = 'approved' and w.rereview_requested_at is not null)))))
         from jsonb_array_elements(v) e), '[]'::jsonb);
  perform app.audit_write(
    p_event_type => 'media.review_queue_viewed', p_subject_type => 'operator', p_subject_id => p_operator::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('photo_ids', coalesce((select jsonb_agg(e -> 'photo_id')
                                                           from jsonb_array_elements(v) e), '[]'::jsonb)),
    p_reason => 'photo review queue opened (CR-066)');
  return v;
end;
$fn$;
revoke all on function app.media_review_queue_all(uuid, integer) from public, anon, authenticated;

create or replace function app.media_review_decide_any(p_operator uuid, p_photo uuid, p_approve boolean, p_reason text)
returns table (bucket text, rejected_path text)
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare o app.operators; v_row app.secret_sparks; v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  if exists (select 1 from app.profile_media where id = p_photo) then
    return query select 'profile-media'::text, app.media_review_decide(p_operator, p_photo, p_approve, p_reason);
    return;
  end if;
  o := app.require_operator_permission(p_operator, 'media.review');
  if p_approve is null then raise exception 'decision_required' using errcode = 'invalid_parameter_value'; end if;
  if not p_approve and v_reason is null then raise exception 'reason_required' using errcode = 'invalid_parameter_value'; end if;
  if v_reason is not null and length(v_reason) > 300 then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  select * into v_row from app.secret_sparks where id = p_photo for update;
  if v_row.id is null then raise exception 'unknown photo' using errcode = 'no_data_found'; end if;

  if v_row.state = 'approved' and v_row.rereview_requested_at is not null and v_row.retired_at is null then
    -- A rejection on re-review also withdraws every share: a rejected Secret Spark is shown to nobody.
    update app.secret_sparks
       set rereview_requested_at = null,
           state = case when p_approve then state else 'rejected'::app.media_state end,
           reviewed_at = now(), reviewed_by = 'operator:' || o.id::text,
           review_reason = case when p_approve then null else v_reason end
     where id = p_photo;
    if not p_approve then
      update app.secret_spark_grants set revoked_at = now() where spark_id = p_photo and revoked_at is null;
    end if;
  elsif not app.review_secret_spark(p_photo, p_approve, 'operator:' || o.id::text, v_reason) then
    raise exception 'not_reviewable' using errcode = 'invalid_parameter_value';
  end if;
  perform app.audit_write(
    p_event_type => 'media.reviewed', p_subject_type => 'user', p_subject_id => v_row.user_id::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('photo_id', p_photo, 'kind', 'secret_spark', 'approved', p_approve,
                                  'rereview', v_row.state = 'approved'),
    p_reason => coalesce(v_reason, 'approved in photo review (CR-066)'));
  return query select 'secret-spark'::text, case when p_approve then null else v_row.storage_path end;
end;
$fn$;
revoke all on function app.media_review_decide_any(uuid, uuid, boolean, text) from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('environment.marked', 'This database was marked as a kind of environment (CR-071)')
on conflict do nothing;

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, disposition) values
  ('policy.environment', false, 'none', null, 'which kind of environment this database is (CR-071)',
   'not_applicable');

commit;
