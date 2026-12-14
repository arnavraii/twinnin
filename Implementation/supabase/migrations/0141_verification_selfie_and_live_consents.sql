-- 0141 — CR-086 (owner, 2026-12-11): the verification capture becomes TWO PARTS — an automatically taken SELFIE (a
-- clear, frontal reference photo) and the GUIDED VIDEO — and both consents are offered as they would be in production.
--
--   * BOTH CONSENTS LIVE (owner: "both consent options should be present like we are running a prod model"): the
--     optional AI-training consent can now be RECORDED whenever verification is open. Recording a consent is the
--     person's choice; it collects nothing. COLLECTION is unchanged: a contribution still needs the
--     `ai_training_collection` switch AND a recorded D1/C16/C17 approval (empty). The reward is unchanged.
--   * THE SELFIE is its own object in the same PRIVATE bucket, named by the server, deleted after EVERY decision and on
--     withdrawal, reached by the deletion lifecycle, shown to the owner-only reviewer beside the video, and copied for
--     training ONLY under every key. An attempt with a selfie is confirmed only once BOTH parts have arrived.
--   * Forward-only (rule 53): 0140 is not edited; its functions are replaced here.
begin;

alter table app.photo_verification_attempts
  add column selfie_path  text,
  add column selfie_bytes integer check (selfie_bytes between 1 and 26214400);
comment on column app.photo_verification_attempts.selfie_path is
  'CR-086. The automatically taken reference selfie (image/jpeg) in the PRIVATE verification-captures bucket. '
  'Server-named; never returned to a client; deleted with the capture.';

alter table app.training_contributions add column selfie_storage_path text;

-- ---------------------------------------------------------------- consent: training may be RECORDED while verification is open
create or replace function app.verification_consent(p_user uuid, p_kind app.verification_consent_kind,
                                                     p_notice_version integer)
returns uuid
language plpgsql volatile security definer set search_path = app, policy, pg_temp
as $$
declare a record; v_id uuid; v_notice integer;
begin
  select * into a from app.verification_availability();
  -- Both consents are offered whenever verification is open (CR-086). Collecting training data is a separate gate.
  if not coalesce(a.video, false) then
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
  if v_id is not null then return v_id; end if;
  insert into app.verification_consents (user_id, kind, notice_version) values (p_user, p_kind, p_notice_version)
  returning id into v_id;
  perform app.audit_write('verification.consent_granted', 'user', p_user::text, 'user', p_user,
                          null, jsonb_build_object('kind', p_kind, 'notice_version', p_notice_version), null);
  return v_id;
end $$;

-- ---------------------------------------------------------------- the two parts
create or replace function app.verification_claim_part(p_user uuid, p_attempt uuid, p_part text, p_content_type text)
returns text
language plpgsql volatile security definer set search_path = app, pg_temp
as $$
declare v_path text;
begin
  if not ((p_part = 'selfie' and p_content_type = 'image/jpeg')
          or (p_part = 'video' and p_content_type in ('video/mp4', 'image/jpeg'))) then
    raise exception 'content_type_invalid' using errcode = 'TWV09';
  end if;
  v_path := p_user::text || '/' || gen_random_uuid()::text
            || case p_content_type when 'video/mp4' then '.mp4' else '.jpg' end;
  if p_part = 'selfie' then
    update app.photo_verification_attempts set selfie_path = v_path
     where id = p_attempt and user_id = p_user and state = 'issued' and expires_at > now() and selfie_path is null;
  else
    update app.photo_verification_attempts set capture_path = v_path, capture_content_type = p_content_type
     where id = p_attempt and user_id = p_user and state = 'issued' and expires_at > now() and capture_path is null;
  end if;
  if not found then raise exception 'attempt_not_open' using errcode = 'TWV10'; end if;
  return v_path;
end $$;
revoke all on function app.verification_claim_part(uuid, uuid, text, text) from public, anon, authenticated;

-- Both parts arrived: the attempt waits for a human. (0140's single-part confirm stays for the synthetic DEV source.)
create or replace function app.verification_confirm_parts(p_user uuid, p_attempt uuid, p_video_bytes integer,
                                                          p_selfie_bytes integer, p_meta jsonb)
returns integer
language plpgsql volatile security definer set search_path = app, pg_temp
as $$
declare v_meta jsonb;
begin
  select coalesce(jsonb_object_agg(k, v), '{}'::jsonb) into v_meta
    from jsonb_each(coalesce(p_meta, '{}'::jsonb)) as e(k, v)
   where k in ('camera', 'width', 'height', 'fps', 'prompt_timings_ms', 'synthetic', 'duration_ms',
               'selfie_width', 'selfie_height', 'lens');
  update app.photo_verification_attempts
     set state = 'captured', capture_bytes = p_video_bytes, selfie_bytes = p_selfie_bytes,
         capture_meta = v_meta, captured_at = now()
   where id = p_attempt and user_id = p_user and state = 'issued'
     and capture_path is not null and selfie_path is not null and expires_at > now();
  if not found then raise exception 'attempt_not_open' using errcode = 'TWV10'; end if;
  return 1;
end $$;
revoke all on function app.verification_confirm_parts(uuid, uuid, integer, integer, jsonb)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- status: what is OFFERED vs what is COLLECTED
create or replace function app.verification_status(p_user uuid)
returns jsonb
language sql stable security definer set search_path = app, policy, pg_temp
as $$
  with a as (select * from app.verification_availability()),
       last as (select * from app.photo_verification_attempts where user_id = p_user
                 order by issued_at desc limit 1)
  select jsonb_build_object(
    'video_available', (select video from a),
    -- CR-086: the optional consent is OFFERED whenever verification is open; COLLECTION is `training_available`.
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
    'reward', (select state from app.training_rewards where user_id = p_user))
$$;

-- ---------------------------------------------------------------- review: the selfie beside the video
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

-- The decision returns EVERY object action, in order: copies first (only under every training key), then deletes.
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

  select * into a from app.verification_availability();
  select id into v_training from app.verification_consents
   where user_id = v.user_id and kind = 'ai_training' and withdrawn_at is null;
  if p_approve and coalesce(a.training, false) and v_training is not null then
    v_target := v.user_id::text || '/' || gen_random_uuid()::text
                || case v.capture_content_type when 'video/mp4' then '.mp4' else '.jpg' end;
    v_selfie_target := case when v.selfie_path is null then null
                            else v.user_id::text || '/' || gen_random_uuid()::text || '.jpg' end;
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
  return query select 'delete'::text, 'verification-captures'::text, v.capture_path, null::text;
  if v.selfie_path is not null then
    return query select 'delete'::text, 'verification-captures'::text, v.selfie_path, null::text;
  end if;
end $fn$;
revoke all on function app.verification_review_decide(uuid, uuid, boolean, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- withdrawal reaches the selfie too (never blocked)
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
      with gone as (
        update app.photo_verification_attempts set capture_deleted_at = now()
         where user_id = p_user and (capture_path is not null or selfie_path is not null)
           and capture_deleted_at is null
        returning capture_path, selfie_path)
      select 'verification-captures'::text, p from gone, unnest(array[gone.capture_path, gone.selfie_path]) p
       where p is not null;
  end if;
  return query
    with gone as (
      update app.training_contributions
         set withdrawn_at = coalesce(withdrawn_at, now()), object_deleted_at = now()
       where user_id = p_user and object_deleted_at is null
      returning storage_path, selfie_storage_path)
    select 'training-captures'::text, p from gone, unnest(array[gone.storage_path, gone.selfie_storage_path]) p
     where p is not null;

  perform app.audit_write('verification.consent_withdrawn', 'user', p_user::text, 'user', p_user,
                          null, jsonb_build_object('kind', p_kind), null);
end $$;

-- ---------------------------------------------------------------- the deletion lifecycle reaches the selfie too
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
  select p_request, 'verification-captures', p from app.photo_verification_attempts a,
         unnest(array[a.capture_path, a.selfie_path]) p
   where a.user_id = v_req.user_id and p is not null
  union all
  select p_request, 'training-captures', p from app.training_contributions t,
         unnest(array[t.storage_path, t.selfie_storage_path]) p
   where t.user_id = v_req.user_id and p is not null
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
          select 'verification-captures', p from app.photo_verification_attempts a,
                 unnest(array[a.capture_path, a.selfie_path]) p
           where a.user_id = p_user and p is not null
          union all
          select 'training-captures', p from app.training_contributions c,
                 unnest(array[c.storage_path, c.selfie_storage_path]) p
           where c.user_id = p_user and p is not null) o
    left join privacy.storage_cleanup_tasks t
      on t.request_id = p_request and t.bucket = o.bucket and t.object_path = o.storage_path
$$;

commit;
