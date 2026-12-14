-- 0140 — CR-085 (owner, 2026-12-11): VIDEO SELFIE VERIFICATION (manual review), an OPTIONAL AI-training contribution,
-- and a one-time contribution reward — the FRAMEWORK, built DISABLED.
--
--   * TWO SEPARATE CONSENTS, each its own record: `video_verification` (required to verify) and `ai_training`
--     (optional; never a condition of verifying). A training consent needs a live verification consent.
--   * MANUAL REVIEW: a guided capture (centre, then left/right/up/down in a server-chosen order) is compared by an
--     operator holding `verification.review` (OWNER ONLY, by trigger) with the person's approved photos. The capture
--     is DELETED after every decision (rule 46); only the result, the consent and the audit trail stay.
--   * "PHOTO VERIFIED" is its own concept (rule 64): an approved attempt under a LIVE verification consent. It never
--     implies age eligibility or identity, and is never rolled into one "verified".
--   * WITHDRAWAL IS NEVER BLOCKED (rule 57): it works with every switch off and deletes what it covers at once.
--     Withdrawing verification also withdraws training (the privacy-protective branch). An EARNED reward is never
--     revoked by a withdrawal.
--   * THREE GATES, ALL CLOSED, each needing TWO keys:
--       - video verification: feature `video_verification` AND (a database marked `dev`, or a recorded
--         `video_verification` legal approval). Seeded OFF.
--       - training collection: feature `ai_training_collection` AND a recorded `ai_training` approval naming D1, C16
--         (with a retention period), C17 and the jurisdictions. The approvals table ships EMPTY. Seeded OFF.
--       - reward: feature `training_reward` AND training available AND a `premium` entitlement in the catalogue (none
--         exists: the pricing/packaging gate is not opened). Seeded OFF.
--   * PhotoGuard stays removed (CR-073): nothing here screens a photo or runs a model. Age assurance is untouched.
begin;

-- ================================================================ 1. switches (policy data, OFF) and settings
insert into policy.feature_availability (feature, available, approver, reason) values
  ('video_verification', false, 'migration 0140',
   'CR-085: OFF. On DEV only with the synthetic capture source; elsewhere also needs a recorded legal approval.'),
  ('ai_training_collection', false, 'migration 0140',
   'CR-085: OFF until D1, C16, C17 and jurisdiction approvals are recorded in policy.biometric_approvals.'),
  ('training_reward', false, 'migration 0140',
   'CR-085: OFF until training collection is approved AND a premium entitlement exists (pricing gate not opened).')
on conflict (feature) do nothing;

-- Versioned, append-only (never compiled into the client). Timings and notice versions are provisional.
create table policy.verification_settings (
  version                 integer primary key,
  capture_seconds         smallint not null check (capture_seconds between 3 and 15),
  attempt_window          interval not null check (attempt_window between interval '1 minute' and interval '1 hour'),
  max_attempts_per_day    smallint not null check (max_attempts_per_day between 1 and 10),
  video_notice_version    integer not null check (video_notice_version > 0),
  training_notice_version integer not null check (training_notice_version > 0),
  approver                text not null check (btrim(approver) <> ''),
  reason                  text not null check (btrim(reason) <> ''),
  recorded_at             timestamptz not null default now()
);
insert into policy.verification_settings
  (version, capture_seconds, attempt_window, max_attempts_per_day, video_notice_version, training_notice_version,
   approver, reason)
values (1, 6, interval '10 minutes', 3, 1, 1, 'migration 0140', 'CR-085 provisional DEV settings; review before beta.');

-- THE LEGAL KEYS. Empty. A row is recorded by a named approver, never by a migration that turns anything on.
create table policy.biometric_approvals (
  version          integer primary key,
  scope            text not null check (scope in ('video_verification', 'ai_training')),
  d1_ref           text not null check (btrim(d1_ref) <> ''),
  c16_ref          text,
  retention_period interval,
  c17_ref          text,
  jurisdictions    text[] not null check (cardinality(jurisdictions) > 0),
  approver         text not null check (btrim(approver) <> ''),
  reason           text not null check (btrim(reason) <> ''),
  recorded_at      timestamptz not null default now(),
  -- Training data needs ALL of it: the biometric opinion, a counsel-set retention period (C16) and the cross-border
  -- register entry (C17). Never a default period (rule 52).
  constraint training_needs_every_key check (
    scope <> 'ai_training' or (c16_ref is not null and retention_period is not null and c17_ref is not null))
);

alter table policy.verification_settings enable row level security;
alter table policy.biometric_approvals enable row level security;
revoke all on policy.verification_settings, policy.biometric_approvals from public, anon, authenticated;
create trigger verification_settings_append_only before update or delete on policy.verification_settings
  for each row execute function policy.photo_publication_append_only();
create trigger biometric_approvals_append_only before update or delete on policy.biometric_approvals
  for each row execute function policy.photo_publication_append_only();

-- ================================================================ 2. the records
create type app.verification_consent_kind as enum ('video_verification', 'ai_training');
create type app.photo_verification_state as enum ('issued', 'captured', 'approved', 'rejected', 'expired', 'withdrawn');

create table app.verification_consents (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null references app.users(id) on delete cascade,
  kind           app.verification_consent_kind not null,
  notice_version integer not null,
  granted_at     timestamptz not null default now(),
  withdrawn_at   timestamptz,
  constraint consent_withdrawn_after_grant check (withdrawn_at is null or withdrawn_at >= granted_at)
);
create unique index verification_consents_one_live on app.verification_consents (user_id, kind)
  where withdrawn_at is null;
comment on table app.verification_consents is
  'CR-085. Each consent a person gives for video verification or AI training. Append-only: only a withdrawal is ever '
  'written to an existing row, once.';

create table app.photo_verification_attempts (
  id                   uuid primary key default gen_random_uuid(),
  user_id              uuid not null references app.users(id) on delete cascade,
  consent_id           uuid not null references app.verification_consents(id) on delete cascade,
  state                app.photo_verification_state not null default 'issued',
  prompts              text[] not null,
  settings_version     integer not null references policy.verification_settings(version),
  issued_at            timestamptz not null default now(),
  expires_at           timestamptz not null,
  -- Server-generated key in the PRIVATE `verification-captures` bucket. Never returned to a client.
  capture_path         text,
  capture_content_type text check (capture_content_type in ('video/mp4', 'image/jpeg')),
  capture_bytes        integer check (capture_bytes between 1 and 26214400),
  -- Allow-listed technical facts only (camera kind, size, frame rate, per-prompt timing): never an identifier.
  capture_meta         jsonb,
  captured_at          timestamptz,
  reviewed_by          uuid references app.operators(id) on delete set null,
  decided_at           timestamptz,
  reject_reason        text check (reject_reason in
                         ('face_not_visible', 'not_matching', 'prompts_not_followed', 'poor_quality', 'other')),
  capture_deleted_at   timestamptz,
  constraint prompts_shape check (cardinality(prompts) = 5 and prompts[1] = 'centre'),
  constraint decided_shape check ((state in ('approved', 'rejected')) = (decided_at is not null)),
  constraint rejection_reasoned check ((state = 'rejected') = (reject_reason is not null))
);
create unique index photo_verification_one_open on app.photo_verification_attempts (user_id)
  where state in ('issued', 'captured');
comment on table app.photo_verification_attempts is
  'CR-085. One guided capture and its manual decision. The capture object is deleted after the decision.';

create table app.training_contributions (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references app.users(id) on delete cascade,
  attempt_id        uuid not null unique references app.photo_verification_attempts(id) on delete cascade,
  consent_id        uuid not null references app.verification_consents(id) on delete cascade,
  approval_version  integer not null references policy.biometric_approvals(version),
  -- Key in the PRIVATE `training-captures` bucket (own lifecycle; never in a backup of this database).
  storage_path      text not null,
  contributed_at    timestamptz not null default now(),
  withdrawn_at      timestamptz,
  object_deleted_at timestamptz
);
comment on table app.training_contributions is
  'CR-085. An approved capture the person chose to contribute to AI training, under a recorded legal approval.';

create table app.training_rewards (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null unique references app.users(id) on delete cascade,  -- ONE per person, ever
  contribution_id uuid references app.training_contributions(id) on delete set null,
  state           text not null default 'eligible' check (state in ('eligible', 'redeemed')),
  eligible_at     timestamptz not null default now(),
  redeemed_at     timestamptz,
  grant_id        uuid references app.entitlement_grants(id) on delete set null,
  constraint redeemed_shape check ((state = 'redeemed') = (redeemed_at is not null))
);
comment on table app.training_rewards is
  'CR-085. The one-time contribution reward: eligible, then redeemed once as a non-renewing month. Never revoked by '
  'a consent withdrawal.';

alter table app.verification_consents enable row level security;
alter table app.photo_verification_attempts enable row level security;
alter table app.training_contributions enable row level security;
alter table app.training_rewards enable row level security;
revoke all on app.verification_consents, app.photo_verification_attempts, app.training_contributions,
  app.training_rewards from public, anon, authenticated;

-- Consents are append-only except ONE withdrawal; nothing is ever deleted except by the account's own deletion.
create or replace function app.verification_consents_guard() returns trigger
language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    if pg_trigger_depth() > 1 then return old; end if;  -- the account-deletion cascade
    raise exception 'verification consents are append-only' using errcode = 'restrict_violation';
  end if;
  if new.user_id <> old.user_id or new.kind <> old.kind or new.notice_version <> old.notice_version
     or new.granted_at <> old.granted_at or old.withdrawn_at is not null then
    raise exception 'a consent record is never edited; only one withdrawal is recorded'
      using errcode = 'restrict_violation';
  end if;
  return new;
end $$;
revoke all on function app.verification_consents_guard() from public, anon, authenticated;
create trigger verification_consents_guard before update or delete on app.verification_consents
  for each row execute function app.verification_consents_guard();

-- ================================================================ 3. permission: owner only
insert into policy.operator_permissions (role, permission) values ('owner', 'verification.review')
on conflict do nothing;

create or replace function policy.verification_review_permission_designation() returns trigger
language plpgsql as $$
begin
  if new.permission = 'verification.review' and new.role::text <> 'owner' then
    raise exception '% may only be granted to owner (CR-085)', new.permission using errcode = 'insufficient_privilege';
  end if;
  return new;
end $$;
revoke all on function policy.verification_review_permission_designation() from public, anon, authenticated;
create trigger operator_permissions_verification_review before insert or update on policy.operator_permissions
  for each row execute function policy.verification_review_permission_designation();

-- ================================================================ 4. availability (the two keys, read live)
create or replace function app.verification_availability()
returns table (video boolean, training boolean, reward boolean, training_approval integer,
               settings_version integer, capture_seconds smallint, video_notice integer, training_notice integer)
language sql stable security definer set search_path = app, policy, pg_temp
as $$
  with s as (select * from policy.verification_settings order by version desc limit 1),
       ta as (select max(version) as v from policy.biometric_approvals where scope = 'ai_training'),
       v as (select app.feature_available('video_verification')
                    and (app.environment_kind() = 'dev'
                         or exists (select 1 from policy.biometric_approvals where scope = 'video_verification'))
                    as ok),
       t as (select (select ok from v) and app.feature_available('ai_training_collection')
                    and (select ta.v from ta) is not null as ok)
  select (select ok from v),
         (select ok from t),
         (select ok from t) and app.feature_available('training_reward')
           and exists (select 1 from policy.entitlements e where e.key = 'premium'),
         (select ta.v from ta),
         s.version, s.capture_seconds, s.video_notice_version, s.training_notice_version
    from s
$$;
revoke all on function app.verification_availability() from public, anon, authenticated;

create or replace function app.photo_verified(p_user uuid) returns boolean
language sql stable security definer set search_path = app, pg_temp
as $$
  select exists (
    select 1 from app.photo_verification_attempts a
      join app.verification_consents c on c.id = a.consent_id
     where a.user_id = p_user and a.state = 'approved' and c.withdrawn_at is null)
$$;
revoke all on function app.photo_verified(uuid) from public, anon, authenticated;

-- ================================================================ 5. consent and withdrawal
create or replace function app.verification_consent(p_user uuid, p_kind app.verification_consent_kind,
                                                     p_notice_version integer)
returns uuid
language plpgsql volatile security definer set search_path = app, policy, pg_temp
as $$
declare a record; v_id uuid; v_notice integer;
begin
  select * into a from app.verification_availability();
  if (p_kind = 'video_verification' and not coalesce(a.video, false))
     or (p_kind = 'ai_training' and not coalesce(a.training, false)) then
    raise exception 'feature_unavailable' using errcode = 'TWV01';
  end if;
  v_notice := case p_kind when 'video_verification' then a.video_notice else a.training_notice end;
  if p_notice_version is distinct from v_notice then
    raise exception 'notice_outdated' using errcode = 'TWV02';
  end if;
  if p_kind = 'ai_training' and not exists (select 1 from app.verification_consents
                                             where user_id = p_user and kind = 'video_verification'
                                               and withdrawn_at is null) then
    raise exception 'video_consent_required' using errcode = 'TWV03';
  end if;
  select id into v_id from app.verification_consents
   where user_id = p_user and kind = p_kind and withdrawn_at is null;
  if v_id is not null then return v_id; end if;   -- idempotent
  insert into app.verification_consents (user_id, kind, notice_version) values (p_user, p_kind, p_notice_version)
  returning id into v_id;
  perform app.audit_write('verification.consent_granted', 'user', p_user::text, 'user', p_user,
                          null, jsonb_build_object('kind', p_kind, 'notice_version', p_notice_version), null);
  return v_id;
end $$;
revoke all on function app.verification_consent(uuid, app.verification_consent_kind, integer)
  from public, anon, authenticated;

-- NEVER refused, whatever the switches say (rule 57). Returns the objects to delete NOW; the rows record that they
-- were. Withdrawing verification withdraws training too. Rewards are untouched.
create or replace function app.verification_withdraw(p_user uuid, p_kind app.verification_consent_kind)
returns table (bucket text, object_path text)
language plpgsql volatile security definer set search_path = app, pg_temp
as $$
declare v_kinds app.verification_consent_kind[];
begin
  v_kinds := case p_kind when 'video_verification' then array['video_verification', 'ai_training']
                         else array['ai_training'] end::app.verification_consent_kind[];
  update app.verification_consents set withdrawn_at = now()
   where user_id = p_user and kind = any (v_kinds) and withdrawn_at is null;

  if p_kind = 'video_verification' then
    update app.photo_verification_attempts set state = 'withdrawn'
     where user_id = p_user and state in ('issued', 'captured');
    return query
      update app.photo_verification_attempts set capture_deleted_at = now()
       where user_id = p_user and capture_path is not null and capture_deleted_at is null
      returning 'verification-captures'::text, capture_path;
  end if;
  return query
    update app.training_contributions
       set withdrawn_at = coalesce(withdrawn_at, now()), object_deleted_at = now()
     where user_id = p_user and object_deleted_at is null
    returning 'training-captures'::text, storage_path;

  perform app.audit_write('verification.consent_withdrawn', 'user', p_user::text, 'user', p_user,
                          null, jsonb_build_object('kind', p_kind), null);
end $$;
revoke all on function app.verification_withdraw(uuid, app.verification_consent_kind)
  from public, anon, authenticated;

-- ================================================================ 6. the capture
create or replace function app.verification_start(p_user uuid)
returns table (attempt_id uuid, prompts text[], expires_at timestamptz, capture_seconds smallint)
language plpgsql volatile security definer set search_path = app, policy, pg_temp
as $$
declare a record; s policy.verification_settings; v_consent uuid; v app.photo_verification_attempts;
begin
  select * into a from app.verification_availability();
  if not coalesce(a.video, false) then raise exception 'feature_unavailable' using errcode = 'TWV01'; end if;
  select id into v_consent from app.verification_consents
   where user_id = p_user and kind = 'video_verification' and withdrawn_at is null;
  if v_consent is null then raise exception 'consent_required' using errcode = 'TWV04'; end if;
  if not app.is_interactive(p_user) then raise exception 'not_eligible' using errcode = 'TWV05'; end if;
  -- Something to compare WITH: at least one approved, live profile photo.
  if not exists (select 1 from app.profile_media m where m.user_id = p_user and m.state = 'approved'
                    and m.retired_at is null) then
    raise exception 'no_approved_photo' using errcode = 'TWV06';
  end if;
  select * into s from policy.verification_settings order by version desc limit 1;

  update app.photo_verification_attempts set state = 'expired'
   where user_id = p_user and state = 'issued' and photo_verification_attempts.expires_at <= now();
  select * into v from app.photo_verification_attempts
   where user_id = p_user and state in ('issued', 'captured');
  if v.id is not null then
    if v.state = 'captured' then raise exception 'awaiting_review' using errcode = 'TWV07'; end if;
    return query select v.id, v.prompts, v.expires_at, s.capture_seconds;   -- the same open attempt
    return;
  end if;
  if (select count(*) from app.photo_verification_attempts x
       where x.user_id = p_user and x.issued_at > now() - interval '1 day') >= s.max_attempts_per_day then
    raise exception 'too_many_attempts' using errcode = 'TWV08';
  end if;
  insert into app.photo_verification_attempts (user_id, consent_id, prompts, settings_version, expires_at)
  values (p_user, v_consent,
          array['centre'] || (select array_agg(p order by random())
                                from unnest(array['left', 'right', 'up', 'down']) p),
          s.version, now() + s.attempt_window)
  returning * into v;
  return query select v.id, v.prompts, v.expires_at, s.capture_seconds;
end $$;
revoke all on function app.verification_start(uuid) from public, anon, authenticated;

-- The server names the object key; the client never does.
create or replace function app.verification_claim_upload(p_user uuid, p_attempt uuid, p_content_type text)
returns text
language plpgsql volatile security definer set search_path = app, pg_temp
as $$
declare v_path text;
begin
  if p_content_type not in ('video/mp4', 'image/jpeg') then
    raise exception 'content_type_invalid' using errcode = 'TWV09';
  end if;
  v_path := p_user::text || '/' || gen_random_uuid()::text || case p_content_type when 'video/mp4' then '.mp4'
                                                                                   else '.jpg' end;
  update app.photo_verification_attempts
     set capture_path = v_path, capture_content_type = p_content_type
   where id = p_attempt and user_id = p_user and state = 'issued' and expires_at > now()
     and capture_path is null;
  if not found then raise exception 'attempt_not_open' using errcode = 'TWV10'; end if;
  return v_path;
end $$;
revoke all on function app.verification_claim_upload(uuid, uuid, text) from public, anon, authenticated;

create or replace function app.verification_confirm(p_user uuid, p_attempt uuid, p_bytes integer, p_meta jsonb)
returns void
language plpgsql volatile security definer set search_path = app, pg_temp
as $$
declare v_meta jsonb;
begin
  -- Allow-listed technical facts only; anything else is dropped, never stored.
  select coalesce(jsonb_object_agg(k, v), '{}'::jsonb) into v_meta
    from jsonb_each(coalesce(p_meta, '{}'::jsonb)) as e(k, v)
   where k in ('camera', 'width', 'height', 'fps', 'prompt_timings_ms', 'synthetic');
  update app.photo_verification_attempts
     set state = 'captured', capture_bytes = p_bytes, capture_meta = v_meta, captured_at = now()
   where id = p_attempt and user_id = p_user and state = 'issued' and capture_path is not null
     and expires_at > now();
  if not found then raise exception 'attempt_not_open' using errcode = 'TWV10'; end if;
end $$;
revoke all on function app.verification_confirm(uuid, uuid, integer, jsonb) from public, anon, authenticated;

-- ================================================================ 7. the person's own status (states, never a path)
create or replace function app.verification_status(p_user uuid)
returns jsonb
language sql stable security definer set search_path = app, policy, pg_temp
as $$
  with a as (select * from app.verification_availability()),
       last as (select * from app.photo_verification_attempts where user_id = p_user
                 order by issued_at desc limit 1)
  select jsonb_build_object(
    'video_available', (select video from a),
    'training_available', (select training from a),
    'reward_available', (select reward from a),
    'capture_seconds', (select capture_seconds from a),
    'video_notice_version', (select video_notice from a),
    'training_notice_version', (select training_notice from a),
    'photo_verified', app.photo_verified(p_user),
    'state', coalesce((select state::text from last), 'none'),
    'reject_reason', (select reject_reason from last),
    'video_consent', exists (select 1 from app.verification_consents
                              where user_id = p_user and kind = 'video_verification' and withdrawn_at is null),
    'training_consent', exists (select 1 from app.verification_consents
                                 where user_id = p_user and kind = 'ai_training' and withdrawn_at is null),
    'reward', (select state from app.training_rewards where user_id = p_user))
$$;
revoke all on function app.verification_status(uuid) from public, anon, authenticated;

-- ================================================================ 8. the manual review (owner only, audited)
create or replace function app.verification_review_queue(p_operator uuid)
returns jsonb
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare v jsonb;
begin
  perform app.require_operator_permission(p_operator, 'verification.review');
  select coalesce(jsonb_agg(r order by (r ->> 'captured_at')), '[]'::jsonb) into v
    from (select jsonb_build_object(
                   'attempt_id', a.id, 'user_id', a.user_id, 'display_name', p.display_name,
                   'prompts', a.prompts, 'captured_at', a.captured_at,
                   'capture_path', a.capture_path, 'capture_content_type', a.capture_content_type,
                   'synthetic', coalesce((a.capture_meta ->> 'synthetic')::boolean, false),
                   'reference_paths', coalesce((select jsonb_agg(m.storage_path order by m.position)
                                                  from (select * from app.profile_media m
                                                         where m.user_id = a.user_id and m.state = 'approved'
                                                           and m.retired_at is null
                                                         order by m.position limit 3) m), '[]'::jsonb)) r
            from app.photo_verification_attempts a
            left join app.profiles p on p.user_id = a.user_id
           where a.state = 'captured' and a.capture_deleted_at is null
           order by a.captured_at limit 50) s;
  perform app.audit_write(
    p_event_type => 'verification.review_queue_viewed', p_subject_type => 'operator',
    p_subject_id => p_operator::text, p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('attempt_ids', coalesce((select jsonb_agg(e -> 'attempt_id')
                                                             from jsonb_array_elements(v) e), '[]'::jsonb)),
    p_reason => 'video verification queue opened (CR-085)');
  return v;
end $fn$;
revoke all on function app.verification_review_queue(uuid) from public, anon, authenticated;

-- The decision. Returns what the endpoint must do with the objects, IN ORDER: an optional COPY into the training
-- bucket (only where every training key is in place), then the DELETE of the verification capture (always).
create or replace function app.verification_review_decide(p_operator uuid, p_attempt uuid, p_approve boolean,
                                                          p_reason text)
returns table (action text, bucket text, object_path text, target_path text)
language plpgsql volatile security definer set search_path = app, policy, pg_temp
as $fn$
declare o app.operators; v app.photo_verification_attempts; a record; v_training uuid; v_contrib uuid;
        v_target text;
begin
  o := app.require_operator_permission(p_operator, 'verification.review');
  if p_approve is null then raise exception 'decision_required' using errcode = 'invalid_parameter_value'; end if;
  if not p_approve and (p_reason is null or p_reason not in
       ('face_not_visible', 'not_matching', 'prompts_not_followed', 'poor_quality', 'other')) then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  select * into v from app.photo_verification_attempts where id = p_attempt for update;
  if v.id is null then raise exception 'unknown attempt' using errcode = 'no_data_found'; end if;
  if v.state <> 'captured' then raise exception 'not_reviewable' using errcode = 'invalid_parameter_value'; end if;

  update app.photo_verification_attempts
     set state = case when p_approve then 'approved' else 'rejected' end::app.photo_verification_state,
         reject_reason = case when p_approve then null else p_reason end,
         reviewed_by = o.id, decided_at = now(), capture_deleted_at = now()
   where id = p_attempt;
  perform app.audit_write(
    p_event_type => 'verification.decided', p_subject_type => 'user', p_subject_id => v.user_id::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('attempt_id', p_attempt, 'approved', p_approve),
    p_reason => coalesce(p_reason, 'approved in video verification review (CR-085)'));

  -- TRAINING: only on approval, only with a live optional consent, only while every key is in place.
  select * into a from app.verification_availability();
  select id into v_training from app.verification_consents
   where user_id = v.user_id and kind = 'ai_training' and withdrawn_at is null;
  if p_approve and coalesce(a.training, false) and v_training is not null then
    v_target := v.user_id::text || '/' || gen_random_uuid()::text
                || case v.capture_content_type when 'video/mp4' then '.mp4' else '.jpg' end;
    insert into app.training_contributions (user_id, attempt_id, consent_id, approval_version, storage_path)
    values (v.user_id, p_attempt, v_training, a.training_approval, v_target)
    returning id into v_contrib;
    perform app.audit_write('verification.training_contributed', 'user', v.user_id::text, 'operator', p_operator,
                            null, jsonb_build_object('approval_version', a.training_approval),
                            'approved capture contributed under consent (CR-085)');
    if coalesce(a.reward, false) then
      insert into app.training_rewards (user_id, contribution_id) values (v.user_id, v_contrib)
      on conflict (user_id) do nothing;   -- ONE per person, ever
    end if;
    return query select 'copy'::text, 'verification-captures'::text, v.capture_path, v_target;
  end if;
  return query select 'delete'::text, 'verification-captures'::text, v.capture_path, null::text;
end $fn$;
revoke all on function app.verification_review_decide(uuid, uuid, boolean, text) from public, anon, authenticated;

-- ================================================================ 9. the reward (one-time, non-renewing)
create or replace function app.training_reward_redeem(p_user uuid)
returns timestamptz
language plpgsql volatile security definer set search_path = app, policy, pg_temp
as $$
declare a record; r app.training_rewards; v_grant uuid; v_ends timestamptz := now() + interval '1 month';
begin
  select * into a from app.verification_availability();
  if not coalesce(a.reward, false) then raise exception 'reward_unavailable' using errcode = 'TWV11'; end if;
  select * into r from app.training_rewards where user_id = p_user for update;
  if r.id is null then raise exception 'reward_not_earned' using errcode = 'TWV12'; end if;
  if r.state = 'redeemed' then raise exception 'reward_already_redeemed' using errcode = 'TWV13'; end if;
  v_grant := app.grant_entitlement(p_user, 'premium', 'promotion', 'service', null,
                                   'CR-085 one-time AI training contribution reward', now(), v_ends);
  update app.training_rewards set state = 'redeemed', redeemed_at = now(), grant_id = v_grant where id = r.id;
  perform app.audit_write('verification.reward_redeemed', 'user', p_user::text, 'service', null,
                          null, jsonb_build_object('grant_id', v_grant, 'ends_at', v_ends), null);
  return v_ends;
end $$;
revoke all on function app.training_reward_redeem(uuid) from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('verification.consent_granted', 'A person consented to video verification or AI training (CR-085)'),
  ('verification.consent_withdrawn', 'A person withdrew a verification or AI-training consent (CR-085, rule 57)'),
  ('verification.review_queue_viewed', 'An operator looked at video verification captures (CR-085)'),
  ('verification.decided', 'An operator approved or rejected a video verification (CR-085)'),
  ('verification.training_contributed', 'An approved capture entered the AI training store (CR-085)'),
  ('verification.reward_redeemed', 'A one-time contribution reward was granted (CR-085)')
on conflict do nothing;

-- ================================================================ 10. storage (private buckets) and lifecycle
do $$
begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
      ('verification-captures', 'verification-captures', false, 26214400, array['video/mp4', 'image/jpeg']),
      ('training-captures', 'training-captures', false, 26214400, array['video/mp4', 'image/jpeg'])
    on conflict (id) do nothing;
  end if;
end $$;

create or replace function privacy.enqueue_storage_cleanup(p_request uuid)
returns integer
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_req privacy.deletion_requests; v_n integer;
begin
  select * into v_req from privacy.deletion_requests where id = p_request;
  if v_req.id is null or v_req.state in ('completed', 'cancelled') then
    raise exception 'deletion_request_not_open' using errcode = 'invalid_parameter_value';
  end if;
  insert into privacy.storage_cleanup_tasks (request_id, bucket, object_path)
  select p_request, 'profile-media', m.storage_path from app.profile_media m where m.user_id = v_req.user_id
  union all
  select p_request, 'secret-spark', s.storage_path from app.secret_sparks s where s.user_id = v_req.user_id
  union all
  -- 0140: verification captures and training contributions too.
  select p_request, 'verification-captures', a.capture_path from app.photo_verification_attempts a
   where a.user_id = v_req.user_id and a.capture_path is not null
  union all
  select p_request, 'training-captures', t.storage_path from app.training_contributions t
   where t.user_id = v_req.user_id
  on conflict (request_id, bucket, object_path) do nothing;
  get diagnostics v_n = row_count;
  perform app.audit_write('privacy.storage_cleanup_enqueued', 'user', v_req.user_id::text, 'service', null,
                          null, jsonb_build_object('request_id', p_request, 'new_tasks', v_n), null);
  return v_n;
end $$;

create or replace function privacy.storage_outstanding(p_request uuid, p_user uuid)
returns table (outstanding bigint, failed bigint)
language sql stable security definer set search_path = privacy, app, pg_temp
as $$
  select count(*) filter (where t.state is distinct from 'removed'),
         count(*) filter (where t.state = 'failed')
    from (select 'profile-media'::text as bucket, m.storage_path from app.profile_media m where m.user_id = p_user
          union all
          select 'secret-spark', s.storage_path from app.secret_sparks s where s.user_id = p_user
          union all
          select 'verification-captures', a.capture_path from app.photo_verification_attempts a
           where a.user_id = p_user and a.capture_path is not null
          union all
          select 'training-captures', c.storage_path from app.training_contributions c where c.user_id = p_user) o
    left join privacy.storage_cleanup_tasks t
      on t.request_id = p_request and t.bucket = o.bucket and t.object_path = o.storage_path
$$;

-- ================================================================ 11. privacy registers (suites 420, 450)
insert into privacy.data_categories (name, description) values
  ('photo_verification', 'video verification consents, attempts and decisions (captures deleted after decision)'),
  ('training_capture', 'opted-in AI training captures (separate store; blocked until D1/C16/C17)')
on conflict (name) do nothing;

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, on_user_delete, disposition)
values
  ('app.verification_consents', true, 'user', 'photo_verification',
   'the consents a person gave (and withdrew) for video verification and AI training', 'cascade', 'pending_policy'),
  ('app.photo_verification_attempts', true, 'user', 'photo_verification',
   'guided-capture attempts and their manual decision; the capture object is deleted after the decision',
   'cascade', 'pending_policy'),
  ('app.training_contributions', true, 'user', 'training_capture',
   'opted-in captures contributed to AI training under a recorded legal approval (none exists)',
   'cascade', 'pending_policy'),
  ('app.training_rewards', true, 'user', 'photo_verification',
   'the one-time contribution reward and whether it was redeemed', 'cascade', 'pending_policy'),
  ('policy.verification_settings', false, 'none', null, 'provisional capture timings and notice versions',
   'not_linked', 'not_applicable'),
  ('policy.biometric_approvals', false, 'none', null,
   'recorded legal approvals that open video verification or AI training (empty)', 'not_linked', 'not_applicable');

insert into privacy.storage_inventory (bucket, personal, subject, data_category, purpose, deletion_dependency) values
  ('verification-captures', true, 'user', 'photo_verification',
   'guided verification captures; PRIVATE, read only by the owner-only reviewer through a short signed link, '
   'deleted after every decision and on withdrawal',
   'NOT reached by any database cascade: objects are removed by the decision, the withdrawal or the deletion lifecycle'),
  ('training-captures', true, 'user', 'training_capture',
   'opted-in AI training captures; PRIVATE; written only under a recorded D1/C16/C17 approval (none exists)',
   'NOT reached by any database cascade: objects are removed by withdrawal or the deletion lifecycle');

insert into privacy.export_rules (table_name, mode, own_filter, columns, reason) values
  ('app.verification_consents', 'own_rows', 't.user_id = $1',
   array['kind', 'notice_version', 'granted_at', 'withdrawn_at'], 'the person''s own consents'),
  ('app.photo_verification_attempts', 'own_rows', 't.user_id = $1',
   array['state', 'prompts', 'issued_at', 'captured_at', 'decided_at', 'reject_reason'],
   'the person''s own attempts and outcomes; never the object key or the reviewer'),
  ('app.training_contributions', 'own_rows', 't.user_id = $1',
   array['contributed_at', 'withdrawn_at', 'object_deleted_at'],
   'the person''s own contributions; never the object key'),
  ('app.training_rewards', 'own_rows', 't.user_id = $1',
   array['state', 'eligible_at', 'redeemed_at'], 'the person''s own reward');

commit;
