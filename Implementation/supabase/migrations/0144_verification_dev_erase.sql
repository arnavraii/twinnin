-- 0144 — CR-087 (owner, 2026-12-11): "provide an erase button in the verification screen for my testing so I can
-- upload photo and video and then delete and reupload".
--
-- A DEV-ONLY TEST RESET of the CALLER'S OWN verification: it refuses on any database not marked `dev` (re-checked on
-- every call, CR-071's marker), so it cannot exist in beta or production. It:
--   * withdraws the caller's live verification and AI-training consents (records are append-only — a withdrawal, never
--     a delete), so the consent screen is offered again;
--   * returns every capture object (selfie and video) and training copy for the endpoint to delete now;
--   * deletes the caller's attempts (their training contributions go with them), so the daily attempt limit resets and
--     a fresh capture can be made. An earned reward row stays (never revoked); its contribution link is cleared.
-- It is audited, and it only ever touches the caller's own rows.
begin;

create or replace function app.verification_dev_erase(p_user uuid)
returns table (bucket text, object_path text)
language plpgsql volatile security definer set search_path = app, pg_temp
as $$
begin
  if app.environment_kind() <> 'dev' then
    raise exception 'dev_only' using errcode = 'TWV14';
  end if;
  update app.verification_consents set withdrawn_at = now() where user_id = p_user and withdrawn_at is null;
  return query
    select 'verification-captures'::text, p
      from app.photo_verification_attempts a, unnest(array[a.capture_path, a.selfie_path]) p
     where a.user_id = p_user and p is not null
    union all
    select 'training-captures'::text, p
      from app.training_contributions c, unnest(array[c.storage_path, c.selfie_storage_path]) p
     where c.user_id = p_user and p is not null;
  delete from app.photo_verification_attempts where user_id = p_user;
  perform app.audit_write('verification.dev_erased', 'user', p_user::text, 'user', p_user,
                          null, jsonb_build_object('environment', 'dev'), 'DEV test reset of own verification');
end $$;
revoke all on function app.verification_dev_erase(uuid) from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('verification.dev_erased', 'A DEV-only test reset of a person''s own verification (CR-087)')
on conflict do nothing;

-- The status says whether the test reset exists here (only on a database marked dev).
create or replace function app.verification_status(p_user uuid)
returns jsonb
language sql stable security definer set search_path = app, policy, pg_temp
as $$
  with a as (select * from app.verification_availability()),
       last as (select * from app.photo_verification_attempts where user_id = p_user
                 order by issued_at desc limit 1),
       kept as (select count(*) as n, count(*) filter (where training_allowed) as allowed
                  from app.verification_captures where user_id = p_user)
  select jsonb_build_object(
    'video_available', (select video from a),
    'training_offered', (select video from a),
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
    'captures_kept', (select n from kept),
    'captures_training_allowed', (select allowed from kept),
    'dev_erase', app.environment_kind() = 'dev',
    'reward', (select state from app.training_rewards where user_id = p_user))
$$;

commit;
