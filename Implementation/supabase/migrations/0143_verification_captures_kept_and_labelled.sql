-- 0143 — CR-087 (owner, 2026-12-11): "make sure the video and images are saved in database and each shows which are
-- allowed for AI dataset training and which are not, like for consent".
--
--   * KEPT: a decision no longer deletes the capture. The selfie and the video stay in the PRIVATE
--     `verification-captures` bucket, recorded on their attempt, until the person withdraws verification (which deletes
--     every one at once — rule 57) or the account is deleted (the deletion lifecycle reaches them). No retention period
--     is assumed (rule 52, C16 open): there is none, so none runs.
--   * LABELLED: `app.verification_captures` lists every kept part — selfie and video — with `training_allowed`, TRUE only
--     while the person holds a LIVE `ai_training` consent given no later than the capture. A training withdrawal flips
--     every label to false at once; it is computed live, never a stale copy.
--   * A LABEL IS NOT A USE: "allowed" records the person's permission. Using a capture for training still needs the
--     `ai_training_collection` switch AND a recorded D1/C16/C17 approval (empty) — unchanged.
--   * Forward-only (rule 53).
begin;

create view app.verification_captures as
  select a.id as attempt_id,
         a.user_id,
         p.part,
         p.storage_path,
         p.content_type,
         p.byte_size,
         a.captured_at,
         a.state::text as attempt_state,
         tc.id as training_consent_id,
         (tc.id is not null) as training_allowed
    from app.photo_verification_attempts a
    cross join lateral (values
      ('selfie', a.selfie_path,
       case when a.selfie_path like '%.png' then 'image/png' else 'image/jpeg' end, a.selfie_bytes),
      ('video', a.capture_path, a.capture_content_type, a.capture_bytes)) p(part, storage_path, content_type, byte_size)
    left join lateral (
      select c.id from app.verification_consents c
       where c.user_id = a.user_id and c.kind = 'ai_training' and c.withdrawn_at is null
         and c.granted_at <= a.captured_at
       order by c.granted_at desc limit 1) tc on true
   where p.storage_path is not null and a.captured_at is not null and a.capture_deleted_at is null;
comment on view app.verification_captures is
  'CR-087. Every KEPT verification capture part (selfie, video) and whether the person currently allows it for AI '
  'training (a live ai_training consent given no later than the capture). Computed live. Not client surface.';
revoke all on app.verification_captures from public, anon, authenticated;

-- ---------------------------------------------------------------- the decision KEEPS the capture
drop function app.verification_review_decide(uuid, uuid, boolean, text);
create function app.verification_review_decide(p_operator uuid, p_attempt uuid, p_approve boolean, p_reason text)
returns table (action text, bucket text, object_path text, target_path text)
language plpgsql volatile security definer set search_path = app, policy, pg_temp
as $fn$
declare o app.operators; v app.photo_verification_attempts; a record; v_training uuid; v_contrib uuid;
        v_target text; v_selfie_target text;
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

  -- CR-087: the capture is KEPT (no capture_deleted_at).
  update app.photo_verification_attempts
     set state = case when p_approve then 'approved' else 'rejected' end::app.photo_verification_state,
         reject_reason = case when p_approve then null else p_reason end,
         reviewed_by = o.id, decided_at = now()
   where id = p_attempt;
  perform app.audit_write(
    p_event_type => 'verification.decided', p_subject_type => 'user', p_subject_id => v.user_id::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('attempt_id', p_attempt, 'approved', p_approve),
    p_reason => coalesce(p_reason, 'approved in video verification review (CR-085)'));

  -- TRAINING USE: unchanged — only on approval, only with the live consent, only under every key (none recorded).
  select * into a from app.verification_availability();
  select id into v_training from app.verification_consents
   where user_id = v.user_id and kind = 'ai_training' and withdrawn_at is null;
  if p_approve and coalesce(a.training, false) and v_training is not null then
    v_target := v.user_id::text || '/' || gen_random_uuid()::text
                || case v.capture_content_type when 'video/mp4' then '.mp4' else '.jpg' end;
    v_selfie_target := case when v.selfie_path is null then null
                            else v.user_id::text || '/' || gen_random_uuid()::text
                                 || case when v.selfie_path like '%.png' then '.png' else '.jpg' end end;
    insert into app.training_contributions (user_id, attempt_id, consent_id, approval_version, storage_path,
                                            selfie_storage_path)
    values (v.user_id, p_attempt, v_training, a.training_approval, v_target, v_selfie_target)
    returning id into v_contrib;
    perform app.audit_write('verification.training_contributed', 'user', v.user_id::text, 'operator', p_operator,
                            null, jsonb_build_object('approval_version', a.training_approval),
                            'approved capture contributed under consent (CR-085)');
    if coalesce(a.reward, false) then
      insert into app.training_rewards (user_id, contribution_id) values (v.user_id, v_contrib)
      on conflict (user_id) do nothing;
    end if;
    return query select 'copy'::text, 'verification-captures'::text, v.capture_path, v_target;
    if v.selfie_path is not null then
      return query select 'copy'::text, 'verification-captures'::text, v.selfie_path, v_selfie_target;
    end if;
  end if;
end $fn$;
revoke all on function app.verification_review_decide(uuid, uuid, boolean, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- the review queue shows the label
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
                   'selfie_path', a.selfie_path,
                   'synthetic', coalesce((a.capture_meta ->> 'synthetic')::boolean, false),
                   'training_allowed', coalesce((select bool_or(c.training_allowed) from app.verification_captures c
                                                  where c.attempt_id = a.id), false),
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

-- ---------------------------------------------------------------- the kept captures, with their labels (owner only)
create or replace function app.verification_capture_library(p_operator uuid, p_limit integer default 50)
returns jsonb
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare v jsonb; v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 100);
begin
  perform app.require_operator_permission(p_operator, 'verification.review');
  select coalesce(jsonb_agg(r order by (r ->> 'captured_at') desc), '[]'::jsonb) into v
    from (select jsonb_build_object(
                   'attempt_id', c.attempt_id, 'user_id', c.user_id, 'display_name', p.display_name,
                   'part', c.part, 'content_type', c.content_type, 'byte_size', c.byte_size,
                   'captured_at', c.captured_at, 'attempt_state', c.attempt_state,
                   'training_allowed', c.training_allowed, 'storage_path', c.storage_path) r
            from app.verification_captures c
            left join app.profiles p on p.user_id = c.user_id
           order by c.captured_at desc limit v_limit) s;
  perform app.audit_write(
    p_event_type => 'verification.library_viewed', p_subject_type => 'operator',
    p_subject_id => p_operator::text, p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('items', jsonb_array_length(v)),
    p_reason => 'kept verification captures listed (CR-087)');
  return v;
end $fn$;
revoke all on function app.verification_capture_library(uuid, integer) from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('verification.library_viewed', 'An operator listed the kept verification captures (CR-087)')
on conflict do nothing;

-- ---------------------------------------------------------------- the person's own status says what is kept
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
    -- CR-087: what is kept of the person's own captures, and how many they allow for AI training (counts only).
    'captures_kept', (select n from kept),
    'captures_training_allowed', (select allowed from kept),
    'reward', (select state from app.training_rewards where user_id = p_user))
$$;

comment on column app.photo_verification_attempts.capture_deleted_at is
  'When the capture objects were deleted (withdrawal of verification, or the account''s deletion). Since CR-087 a '
  'decision no longer deletes them.';

commit;
