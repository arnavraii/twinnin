-- 0129 — CR-070 (approved by the product owner 2026-12-05): PHOTO PUBLICATION POLICY.
--
-- The product direction is an immediate, seamless photo upload. The safety requirement that still holds is that NO
-- unattended path publishes a real person's photo until a trustworthy, server-side moderation mechanism exists.
-- PhotoGuard runs on the phone and a modified app can skip it, so its result is never authorisation (rule 6).
--
-- What this adds:
--   * `policy.photo_publication` — VERSIONED, APPEND-ONLY policy data (rule 7). Two modes and no third:
--       `human_review`   — every photo waits for a named human (the CR-066 behaviour; the seeded default);
--       `synthetic_auto` — a SYNTHETIC account's photo (app.is_synthetic_account: every login identifier reserved for
--                          fiction) is published on upload. A real person's account is never synthetic, so in this mode
--                          a real person's photo still waits for a human. THERE IS DELIBERATELY NO MODE THAT
--                          AUTO-PUBLISHES A REAL PERSON'S PHOTO: adding one needs a new CR naming the server-side
--                          moderation mechanism it relies on.
--   * `app.publish_on_upload` — called after an upload is confirmed. It publishes only when the mode allows it, the
--     account is synthetic, nobody has an open report about the person, AND the client did not ask for review. The
--     client's `hold` (PhotoGuard flagged the photo, or could not run) can only make the outcome STRICTER, never
--     looser — exactly like the M9-A alcohol declaration. The score itself is still never sent or stored.
--     Every publication is AUDITED in the same transaction with the policy version that allowed it (rules 44, 45), and
--     the row records that version, so a policy-published photo is always distinguishable from a human-approved one.
--   * RE-REVIEW ON REPORT: when someone reports a person, that person's policy-published photos are put back in the
--     admin review queue (they stay visible until a human decides; a rejection takes one down and deletes its object).
--   * The unified review queue shows re-review items; the decision handles them.
--   * `app.publish_waiting_synthetic` — publishes synthetic photos already waiting, for when the mode is switched on.
--
-- NOT changed: Secret Spark keeps mandatory human review (README §5); approval remains the only state served to another
-- user (`app.servable_media` reads `approved`); replace and remove behave exactly as 0124/0125 define.
begin;

-- ================================================================ 1. the policy (append-only)
create table policy.photo_publication (
  version     integer primary key check (version >= 1),
  mode        text not null check (mode in ('human_review', 'synthetic_auto')),
  approver    text not null check (btrim(approver) <> ''),
  reason      text not null check (btrim(reason) <> ''),
  decided_at  timestamptz not null default now()
);
comment on table policy.photo_publication is
  'CR-070. How an uploaded profile photo becomes visible to others. Append-only; the highest version is current.
   `synthetic_auto` publishes SYNTHETIC accounts'' photos only — there is no mode for real people.';
alter table policy.photo_publication enable row level security;
revoke all on policy.photo_publication from public, anon, authenticated;

create or replace function policy.photo_publication_append_only() returns trigger
language plpgsql as $$
begin
  raise exception 'policy.photo_publication is append-only (CR-070)' using errcode = 'insufficient_privilege';
end $$;
revoke all on function policy.photo_publication_append_only() from public, anon, authenticated;
create trigger photo_publication_append_only before update or delete on policy.photo_publication
  for each row execute function policy.photo_publication_append_only();

insert into policy.photo_publication (version, mode, approver, reason) values
  (1, 'human_review', 'migration 0129', 'Seed: every photo waits for a named human until an environment records otherwise.');

create or replace function app.photo_publication_current()
returns table (version integer, mode text)
language sql stable security definer set search_path = policy, pg_temp
as $$
  select p.version, p.mode from policy.photo_publication p order by p.version desc limit 1
$$;
revoke all on function app.photo_publication_current() from public, anon, authenticated;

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

-- ================================================================ 2. the row records HOW it was published
alter table app.profile_media
  add column published_by_policy integer references policy.photo_publication(version),
  add column rereview_requested_at timestamptz;
comment on column app.profile_media.published_by_policy is
  'CR-070: the photo_publication policy version that published this photo without a human. Null when a human decided.';
comment on column app.profile_media.rereview_requested_at is
  'CR-070: a report about the person put this policy-published photo back in the human review queue. Cleared by the
   decision. The photo stays visible until a human decides.';
alter table app.profile_media add constraint profile_media_rereview_only_policy_published
  check (rereview_requested_at is null or published_by_policy is not null);

-- ================================================================ 3. publish on upload
create or replace function app.publish_on_upload(p_user_id uuid, p_id uuid, p_hold boolean)
returns text
language plpgsql volatile security definer set search_path = app, pg_temp
as $$
declare v_row app.profile_media; v_policy record;
begin
  select * into v_row from app.profile_media
   where id = p_id and user_id = p_user_id and uploaded_at is not null and retired_at is null
   for update;
  if not found then raise exception 'unknown photo' using errcode = 'no_data_found'; end if;
  if v_row.state <> 'pending_review' then return v_row.state::text; end if;

  select * into v_policy from app.photo_publication_current();
  -- Every condition must hold; any one failing leaves the photo for a human. The client's hold only ever adds review.
  if coalesce(p_hold, true)
     or v_policy.mode is distinct from 'synthetic_auto'
     or not app.is_synthetic_account(p_user_id)
     or exists (select 1 from app.user_reports r where r.subject_id = p_user_id and r.reviewed_at is null) then
    return 'pending_review';
  end if;

  update app.profile_media
     set state = 'approved', reviewed_at = now(), reviewed_by = 'policy:photo_publication:v' || v_policy.version,
         review_reason = null, published_by_policy = v_policy.version
   where id = p_id;
  perform app.audit_write(
    p_event_type => 'media.auto_published', p_subject_type => 'user', p_subject_id => p_user_id::text,
    p_actor_type => 'service', p_actor_id => null,
    p_after => jsonb_build_object('photo_id', p_id, 'mode', v_policy.mode),
    p_reason => 'published on upload by photo publication policy (CR-070)',
    p_policy_version => v_policy.version);
  return 'approved';
end;
$$;
revoke all on function app.publish_on_upload(uuid, uuid, boolean) from public, anon, authenticated;
comment on function app.publish_on_upload is
  'CR-070. Publishes a just-confirmed photo ONLY when the current policy is synthetic_auto, the account is synthetic,
   nobody has an open report about the person and the client did not hold it. Otherwise it stays pending_review.
   A null hold is treated as a hold (fail closed).';

-- Publishes synthetic photos already waiting (when the mode is switched on). Same conditions, minus the client hold,
-- which was never recorded: a photo PhotoGuard held before CR-070 is published only on a synthetic account.
create or replace function app.publish_waiting_synthetic()
returns integer
language plpgsql volatile security definer set search_path = app, pg_temp
as $$
declare v_id uuid; v_user uuid; n integer := 0;
begin
  if (select mode from app.photo_publication_current()) is distinct from 'synthetic_auto' then
    return 0;
  end if;
  for v_id, v_user in
    select m.id, m.user_id from app.profile_media m
     where m.state = 'pending_review' and m.uploaded_at is not null and m.retired_at is null
  loop
    if app.is_synthetic_account(v_user) and app.publish_on_upload(v_user, v_id, false) = 'approved' then
      n := n + 1;
    end if;
  end loop;
  return n;
end;
$$;
revoke all on function app.publish_waiting_synthetic() from public, anon, authenticated;

-- ================================================================ 4. a report sends policy-published photos to a human
create or replace function app.rereview_on_report() returns trigger
language plpgsql security definer set search_path = app, pg_temp
as $$
begin
  update app.profile_media
     set rereview_requested_at = now()
   where user_id = new.subject_id and state = 'approved' and published_by_policy is not null
     and retired_at is null and rereview_requested_at is null;
  return new;
end $$;
revoke all on function app.rereview_on_report() from public, anon, authenticated;
create trigger user_reports_rereview_photos after insert on app.user_reports
  for each row execute function app.rereview_on_report();

-- ================================================================ 5. the review queue and the decision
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
                 'uploaded_at', s.uploaded_at, 'content_type', s.content_type, 'storage_path', s.storage_path,
                 'rereview', false)
          from app.secret_sparks s left join app.profiles p on p.user_id = s.user_id
         where s.state = 'pending_review' and s.uploaded_at is not null and s.retired_at is null
      ) u order by (r ->> 'uploaded_at') limit v_limit) s;
  v := coalesce((select jsonb_agg(e || jsonb_build_object('waiting',
         (select count(*) from app.profile_media w where w.uploaded_at is not null and w.retired_at is null
             and (w.state = 'pending_review' or (w.state = 'approved' and w.rereview_requested_at is not null)))
         + (select count(*) from app.secret_sparks w where w.state = 'pending_review' and w.uploaded_at is not null
              and w.retired_at is null)))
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

-- A RE-REVIEW decision: keep (clear the request) or take down (rejected; the object path returned for deletion).
-- Everything else goes through the 0123 decision unchanged.
create or replace function app.media_review_decide(p_operator uuid, p_photo uuid, p_approve boolean, p_reason text)
returns text
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare o app.operators; v_row app.profile_media; v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  o := app.require_operator_permission(p_operator, 'media.review');
  if p_approve is null then
    raise exception 'decision_required' using errcode = 'invalid_parameter_value';
  end if;
  if not p_approve and v_reason is null then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  if v_reason is not null and length(v_reason) > 300 then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  select * into v_row from app.profile_media where id = p_photo for update;
  if v_row.id is null then raise exception 'unknown photo' using errcode = 'no_data_found'; end if;

  if v_row.state = 'approved' and v_row.rereview_requested_at is not null and v_row.retired_at is null then
    update app.profile_media
       set rereview_requested_at = null,
           state = case when p_approve then state else 'rejected'::app.media_state end,
           reviewed_at = now(), reviewed_by = 'operator:' || o.id::text,
           review_reason = case when p_approve then null else v_reason end
     where id = p_photo;
  elsif not app.review_media(p_photo, p_approve, 'operator:' || o.id::text, v_reason) then
    raise exception 'not_reviewable' using errcode = 'invalid_parameter_value';
  end if;

  perform app.audit_write(
    p_event_type => 'media.reviewed', p_subject_type => 'user', p_subject_id => v_row.user_id::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('photo_id', p_photo, 'approved', p_approve,
                                  'rereview', v_row.state = 'approved'),
    p_reason => coalesce(v_reason, 'approved in photo review (CR-066)'));
  return case when p_approve then null else v_row.storage_path end;
end;
$fn$;
revoke all on function app.media_review_decide(uuid, uuid, boolean, text) from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('media.auto_published',      'A synthetic account''s photo was published by photo publication policy (CR-070)'),
  ('photo_publication.changed', 'The photo publication policy changed (CR-070)')
on conflict do nothing;

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, disposition) values
  ('policy.photo_publication', false, 'none', null, 'how an uploaded profile photo becomes visible (CR-070)',
   'not_applicable');

commit;
