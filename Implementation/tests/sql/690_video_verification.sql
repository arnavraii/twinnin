-- 690_video_verification.sql — 0140 (CR-085, owner 2026-12-11): video selfie verification, the optional AI-training
-- contribution and the one-time reward — a FRAMEWORK BUILT DISABLED.
--
--   A. SHIPPED CLOSED: the three switches are OFF, the legal approvals table is EMPTY, and nothing is available.
--   B. TWO SEPARATE CONSENTS: verification and training are separate records; training needs a live verification
--      consent; neither is accepted while its gate is closed; the notice version must be current.
--   C. THE CAPTURE: consent, eligibility and an approved photo are required; five prompts, centre first; the server
--      names the object key; only allow-listed technical metadata is kept.
--   D. MANUAL REVIEW: owner only (trigger); a rejection needs a reason code; EVERY decision deletes the capture;
--      "photo verified" is an approved attempt under a LIVE consent.
--   E. TRAINING NEEDS EVERY KEY: no contribution without the switch AND a recorded D1/C16/C17 approval, and only with
--      the optional consent. Declining training changes nothing about verification.
--   F. THE REWARD: needs its switch, training, and a premium entitlement in the catalogue; one per person; a
--      non-renewing month; never revoked by a withdrawal.
--   G. WITHDRAWAL IS NEVER BLOCKED (rule 57): it works with every switch OFF and returns every object to delete.
--   H. Not client surface; consents append-only.
--   I. CR-086 (0141): a SELFIE and the VIDEO, both server-named; confirmed only with BOTH.
--   K. 0144: the DEV-only test erase — refused outside a database marked dev.
--   J. CR-087 (0143): captures are KEPT after the decision and each part is LABELLED for AI training by consent — true
--      only under a live training consent given no later than the capture; a training withdrawal flips it; a
--      verification withdrawal deletes every capture.
-- RULE 58 (0143, owner 2026-12-11 "make sure the video and images are saved ... each shows which are allowed for AI
-- training"): D5/D6/I5 used to assert that every decision DELETES the capture. The owner reversed that; they now assert
-- the capture is KEPT, and withdrawal (G, J) remains the path that deletes.
-- RULE 58 (0141, owner 2026-12-11 "both consent options like a prod model"): B3 used to assert the training consent
-- was REFUSED while collection was closed. The consent is now RECORDED whenever verification is open; what stays
-- closed is COLLECTION — asserted by D8/E1 (no contribution without every key), which is the protection that matters.
-- Every positive path runs on synthetic, transaction-scoped data and is rolled back (rule 74's paired controls).

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;
create or replace function pg_temp.refused(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return 'allowed';
exception when others then
  return sqlstate || ' ' || sqlerrm;
end $$;
create or replace function pg_temp.person(p_ver uuid) returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid(); b date := (current_date - interval '30 years')::date;
begin
  insert into auth.users (id, email) values (v, 'r690-' || v || '@twinnin-dev.invalid');
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  values (v, 'CA-ON', 'en-CA', 'eligible', now(), p_ver, (select version from policy.versions where id = p_ver),
          b, 'America/Toronto');
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  values (v, 'Vee', b, 'woman', 'women');
  return v;
end $$;

do $$
declare v_ver uuid; u uuid; u2 uuid; v_owner uuid; v_mod uuid; r record; v_r text; v_attempt uuid; v_path text;
        v_n integer; v_ends timestamptz; v_meta jsonb;
begin
  select id into v_ver from policy.versions
   where jurisdiction_code = 'CA-ON' and effective_from <= now() order by version desc limit 1;
  if v_ver is null then v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint); end if;
  u := pg_temp.person(v_ver);
  perform fixtures.finish_profile(u);        -- approved photos to compare with
  u2 := pg_temp.person(v_ver);               -- no photo at all
  insert into app.operators (auth_subject, issuer, display_name, role)
  values (gen_random_uuid(), 'r690', 'Owner (synthetic)', 'owner') returning id into v_owner;
  insert into app.operators (auth_subject, issuer, display_name, role)
  values (gen_random_uuid(), 'r690', 'Moderator (synthetic)', 'moderator') returning id into v_mod;

  -- ================================================================ A. shipped closed
  -- Training and the reward must NEVER have been opened on this database (each needs counsel's keys).
  perform pg_temp.chk('A1 training and the reward are OFF (never opened)',
    not app.feature_available('ai_training_collection') and not app.feature_available('training_reward'));
  -- The owner may open VERIFICATION on DEV (CR-085). Section A tests the CLOSED state, so it closes it inside this
  -- transaction; the rollback restores whatever the owner set.
  perform policy.set_feature_availability('video_verification', false, 'r690', 'suite 690: test the closed state');
  perform pg_temp.chk('A1b the migration seeded every switch OFF',
    (select bool_and(approver = 'migration 0140') from policy.feature_availability
      where feature in ('ai_training_collection', 'training_reward')));
  perform pg_temp.chk('A2 the legal approvals table ships EMPTY', not exists (select 1 from policy.biometric_approvals));
  select * into r from app.verification_availability();
  perform pg_temp.chk('A3 nothing is available', not r.video and not r.training and not r.reward);
  v_r := pg_temp.refused(format('select app.verification_consent(%L, %L, 1)', u, 'video_verification'));
  perform pg_temp.chk('A4 a verification consent is REFUSED while closed (TWV01)', v_r like 'TWV01%', v_r);

  -- ================================================================ B. two separate consents
  perform policy.set_feature_availability('video_verification', true, 'r690', 'suite 690 positive control');
  perform pg_temp.chk('B1 the switch alone opens verification ONLY on a database marked dev',
    (select video from app.verification_availability()) = (app.environment_kind() = 'dev'),
    'environment=' || app.environment_kind());
  if app.environment_kind() <> 'dev' then
    -- outside DEV the second key is a recorded approval
    insert into policy.biometric_approvals (version, scope, d1_ref, jurisdictions, approver, reason)
    values (900, 'video_verification', 'r690-d1', array['CA-ON'], 'r690', 'suite positive control');
  end if;
  v_r := pg_temp.refused(format('select app.verification_consent(%L, %L, 99)', u, 'video_verification'));
  perform pg_temp.chk('B2 an outdated notice version is refused (TWV02)', v_r like 'TWV02%', v_r);
  v_r := pg_temp.refused(format('select app.verification_consent(%L, %L, 1)', u, 'ai_training'));
  perform pg_temp.chk('B3 a training consent needs a LIVE verification consent first (TWV03)', v_r like 'TWV03%', v_r);
  v_r := pg_temp.refused(format('select app.verification_consent(%L, %L, 1)', u, 'video_verification'));
  perform pg_temp.chk('B4 POSITIVE CONTROL: verification consent accepted once open', v_r = 'allowed', v_r);
  v_r := pg_temp.refused(format('select app.verification_consent(%L, %L, 1)', u, 'ai_training'));
  perform pg_temp.chk('B3b (0141) the optional training consent is RECORDED like production, collection still closed',
    v_r = 'allowed' and not (select training from app.verification_availability())
    and (app.verification_status(u) ->> 'training_offered')::boolean
    and not (app.verification_status(u) ->> 'training_available')::boolean, v_r);
  perform pg_temp.chk('B5 consent is idempotent: one live record',
    (select count(*) from app.verification_consents where user_id = u and kind = 'video_verification'
                                                       and withdrawn_at is null) = 1
    and app.verification_consent(u, 'video_verification', 1)
        = (select id from app.verification_consents where user_id = u and kind = 'video_verification'
                                                      and withdrawn_at is null));

  -- ================================================================ C. the capture
  v_r := pg_temp.refused(format('select * from app.verification_start(%L)', u2));
  perform pg_temp.chk('C1 no consent: start refused (TWV04)', v_r like 'TWV04%', v_r);
  perform app.verification_consent(u2, 'video_verification', 1);
  v_r := pg_temp.refused(format('select * from app.verification_start(%L)', u2));
  perform pg_temp.chk('C2 nothing to compare with (no approved photo): refused (TWV06)', v_r like 'TWV06%', v_r);
  select * into r from app.verification_start(u);
  v_attempt := r.attempt_id;
  perform pg_temp.chk('C3 five prompts, centre first, the other four each once',
    cardinality(r.prompts) = 5 and r.prompts[1] = 'centre'
    and (select array_agg(p order by p) from unnest(r.prompts[2:5]) p) = array['down', 'left', 'right', 'up']);
  perform pg_temp.chk('C4 a second start returns the SAME open attempt',
    (select attempt_id from app.verification_start(u)) = v_attempt);
  v_path := app.verification_claim_upload(u, v_attempt, 'image/jpeg');
  perform pg_temp.chk('C5 the SERVER names the key, under the person''s own folder',
    v_path like u::text || '/%.jpg', v_path);
  v_r := pg_temp.refused(format('select app.verification_claim_upload(%L, %L, %L)', u, v_attempt, 'image/gif'));
  perform pg_temp.chk('C6 only video/mp4 or image/jpeg (TWV09)', v_r like 'TWV09%', v_r);
  perform app.verification_confirm(u, v_attempt, 1234,
    '{"camera":"synthetic","width":640,"height":480,"fps":24,"synthetic":true,"prompt_timings_ms":[0,900],
      "device_id":"abc","email":"x@y.invalid"}'::jsonb);
  select capture_meta into v_meta from app.photo_verification_attempts where id = v_attempt;
  perform pg_temp.chk('C7 only allow-listed technical metadata is kept (no identifier)',
    v_meta ? 'width' and v_meta ? 'synthetic' and not v_meta ? 'device_id' and not v_meta ? 'email', v_meta::text);
  v_r := pg_temp.refused(format('select * from app.verification_start(%L)', u));
  perform pg_temp.chk('C8 a captured attempt waits for review (TWV07)', v_r like 'TWV07%', v_r);

  -- ================================================================ D. manual review
  v_r := pg_temp.refused(format('select app.verification_review_queue(%L)', v_mod));
  perform pg_temp.chk('D1 a non-owner operator is FORBIDDEN', v_r like '42501%', v_r);
  v_r := pg_temp.refused($q$insert into policy.operator_permissions (role, permission)
                             values ('safety_lead', 'verification.review')$q$);
  perform pg_temp.chk('D2 verification.review can be granted to NO role but owner', v_r like '42501%', v_r);
  perform pg_temp.chk('D3 POSITIVE CONTROL: the owner sees the capture in the queue',
    exists (select 1 from jsonb_array_elements(app.verification_review_queue(v_owner)) e
             where (e ->> 'attempt_id')::uuid = v_attempt and jsonb_array_length(e -> 'reference_paths') > 0));
  v_r := pg_temp.refused(format('select * from app.verification_review_decide(%L, %L, false, null)', v_owner, v_attempt));
  perform pg_temp.chk('D4 a rejection needs a reason code', v_r like '22023%', v_r);
  select count(*) into v_n from app.verification_review_decide(v_owner, v_attempt, true, null);
  perform pg_temp.chk('D5 (0143) approval asks for NO object action: the capture is kept, training use is closed',
    v_n = 0, v_n::text);
  perform pg_temp.chk('D6 (0143) the attempt is approved and its capture KEPT',
    (select state = 'approved' and capture_deleted_at is null and reviewed_by = v_owner
       from app.photo_verification_attempts where id = v_attempt));
  perform pg_temp.chk('D7 PHOTO VERIFIED is true, and it implies nothing else (rule 64)',
    app.photo_verified(u) and (app.verification_status(u) ->> 'photo_verified')::boolean);
  perform pg_temp.chk('D8 a training CONSENT collects nothing while the gate is closed: no contribution, no reward',
    not exists (select 1 from app.training_contributions where user_id = u)
    and not exists (select 1 from app.training_rewards where user_id = u));

  -- ================================================================ E. training needs every key
  perform policy.set_feature_availability('ai_training_collection', true, 'r690', 'suite 690 positive control');
  perform pg_temp.chk('E1 the switch alone does NOT open training (no recorded approval)',
    not (select training from app.verification_availability()));
  v_r := pg_temp.refused($q$insert into policy.biometric_approvals (version, scope, d1_ref, jurisdictions, approver,
                              reason) values (901, 'ai_training', 'd1', array['CA-ON'], 'x', 'y')$q$);
  perform pg_temp.chk('E2 a training approval without C16 period and C17 is refused', v_r like '23514%', v_r);
  insert into policy.biometric_approvals (version, scope, d1_ref, c16_ref, retention_period, c17_ref, jurisdictions,
                                          approver, reason)
  values (902, 'ai_training', 'r690-d1', 'r690-c16', interval '1 year', 'r690-c17', array['CA-ON'], 'r690',
          'suite positive control (rolled back)');
  perform pg_temp.chk('E3 POSITIVE CONTROL: with switch AND approval, training is available',
    (select training from app.verification_availability()));
  v_r := pg_temp.refused(format('select app.verification_consent(%L, %L, 1)', u2, 'ai_training'));
  perform pg_temp.chk('E4 POSITIVE CONTROL: a training consent is accepted with a live verification consent',
    v_r = 'allowed', v_r);
  perform app.verification_withdraw(u2, 'ai_training');
  perform app.verification_withdraw(u2, 'video_verification');
  v_r := pg_temp.refused(format('select app.verification_consent(%L, %L, 1)', u2, 'ai_training'));
  perform pg_temp.chk('E5 training needs a LIVE verification consent (TWV03)', v_r like 'TWV03%', v_r);

  -- ================================================================ F. the reward
  perform app.verification_consent(u, 'ai_training', 1);
  perform policy.set_feature_availability('training_reward', true, 'r690', 'suite 690 positive control');
  perform pg_temp.chk('F1 the reward stays closed without a premium entitlement in the catalogue',
    not (select reward from app.verification_availability()));
  insert into policy.entitlements (key, description) values ('premium', 'suite 690 positive control (rolled back)')
  on conflict do nothing;
  perform pg_temp.chk('F2 POSITIVE CONTROL: switch + training + premium entitlement opens the reward',
    (select reward from app.verification_availability()));
  -- a second, approved attempt, now contributed
  delete from app.photo_verification_attempts where id = v_attempt;   -- free the daily window for this control
  select attempt_id into v_attempt from app.verification_start(u);
  perform app.verification_claim_upload(u, v_attempt, 'video/mp4');
  perform app.verification_confirm(u, v_attempt, 4321, '{"camera":"synthetic","synthetic":true}');
  select * into r from app.verification_review_decide(v_owner, v_attempt, true, null);
  perform pg_temp.chk('F3 an approval WITH training consent returns a COPY into the training bucket',
    r.action = 'copy' and r.target_path like u::text || '/%.mp4', r::text);
  perform pg_temp.chk('F4 the contribution and an ELIGIBLE reward are recorded',
    exists (select 1 from app.training_contributions where user_id = u and approval_version = 902)
    and (select state from app.training_rewards where user_id = u) = 'eligible');
  v_ends := app.training_reward_redeem(u);
  perform pg_temp.chk('F5 redeemed: a NON-RENEWING month of premium, granted as a promotion',
    exists (select 1 from app.entitlement_grants g where g.user_id = u and g.entitlement_key = 'premium'
              and g.source = 'promotion' and g.ends_at = v_ends
              and g.ends_at between now() + interval '27 days' and now() + interval '32 days'));
  v_r := pg_temp.refused(format('select app.training_reward_redeem(%L)', u));
  perform pg_temp.chk('F6 ONE redemption per person, ever (TWV13)', v_r like 'TWV13%', v_r);
  v_r := pg_temp.refused(format('select app.training_reward_redeem(%L)', u2));
  perform pg_temp.chk('F7 no contribution, no reward (TWV12)', v_r like 'TWV12%', v_r);

  -- ================================================================ G. withdrawal is never blocked
  perform policy.set_feature_availability('video_verification', false, 'r690', 'close everything again');
  perform policy.set_feature_availability('ai_training_collection', false, 'r690', 'close everything again');
  perform policy.set_feature_availability('training_reward', false, 'r690', 'close everything again');
  select count(*) into v_n from app.verification_withdraw(u, 'ai_training');
  perform pg_temp.chk('G1 training withdrawal works with EVERY switch off and returns the training object',
    v_n = 1 and exists (select 1 from app.training_contributions where user_id = u and object_deleted_at is not null));
  perform pg_temp.chk('G2 photo verified SURVIVES a training-only withdrawal', app.photo_verified(u));
  perform pg_temp.chk('G3 an EARNED reward is never revoked by a withdrawal',
    (select state from app.training_rewards where user_id = u) = 'redeemed'
    and exists (select 1 from app.entitlement_grants where user_id = u and revoked_at is null));
  perform app.verification_withdraw(u, 'video_verification');
  perform pg_temp.chk('G4 withdrawing verification ends PHOTO VERIFIED and every live consent',
    not app.photo_verified(u)
    and not exists (select 1 from app.verification_consents where user_id = u and withdrawn_at is null));

  -- ================================================================ I. selfie + video (0141)
  perform policy.set_feature_availability('video_verification', true, 'r690', 'suite 690 section I');
  perform app.verification_consent(u, 'video_verification', 1);
  select attempt_id into v_attempt from app.verification_start(u);
  v_r := pg_temp.refused(format('select app.verification_claim_part(%L, %L, %L, %L)', u, v_attempt, 'selfie',
                                'video/mp4'));
  perform pg_temp.chk('I1 a selfie is an image, never a video (TWV09)', v_r like 'TWV09%', v_r);
  v_path := app.verification_claim_part(u, v_attempt, 'video', 'video/mp4');
  v_r := pg_temp.refused(format('select app.verification_confirm_parts(%L, %L, 10, 10, %L)', u, v_attempt, '{}'));
  perform pg_temp.chk('I2 the attempt is NOT confirmed without the selfie (TWV10)', v_r like 'TWV10%', v_r);
  perform app.verification_claim_part(u, v_attempt, 'selfie', 'image/jpeg');
  perform app.verification_confirm_parts(u, v_attempt, 1000, 200, '{"lens":"front","duration_ms":18000,"x":1}');
  perform pg_temp.chk('I3 POSITIVE CONTROL: with both parts it is captured; unknown metadata dropped',
    (select state = 'captured' and selfie_bytes = 200 and not capture_meta ? 'x' and capture_meta ? 'lens'
       from app.photo_verification_attempts where id = v_attempt));
  perform pg_temp.chk('I4 the queue shows the selfie beside the video',
    exists (select 1 from jsonb_array_elements(app.verification_review_queue(v_owner)) e
             where (e ->> 'attempt_id')::uuid = v_attempt and e ->> 'selfie_path' is not null));
  select count(*) into v_n from app.verification_review_decide(v_owner, v_attempt, false, 'poor_quality')
   where action = 'delete';
  perform pg_temp.chk('I5 (0143) a decision deletes NOTHING; both parts are kept',
    v_n = 0 and (select count(*) from app.verification_captures where attempt_id = v_attempt) = 2, v_n::text);

  -- ================================================================ J. kept and labelled (0143)
  perform pg_temp.chk('J1 each kept part is listed: one selfie and one video',
    (select array_agg(part order by part) from app.verification_captures where attempt_id = v_attempt)
      = array['selfie', 'video']);
  perform pg_temp.chk('J2 NOT allowed for training without a live training consent',
    (select bool_and(not training_allowed) from app.verification_captures where user_id = u)
    and (app.verification_status(u) ->> 'captures_training_allowed')::int = 0);
  -- a new capture under a live training consent. Inside ONE transaction every now() is the same instant, so the
  -- earlier capture is dated a minute back, as it would be in reality (a consent never reaches back past it).
  update app.photo_verification_attempts set captured_at = now() - interval '1 minute' where user_id = u;
  perform app.verification_consent(u, 'ai_training', 1);
  delete from app.photo_verification_attempts where user_id = u and id <> v_attempt
     and issued_at > now() - interval '1 day' and state not in ('issued', 'captured');
  select attempt_id into v_attempt from app.verification_start(u);
  perform app.verification_claim_part(u, v_attempt, 'video', 'video/mp4');
  perform app.verification_claim_part(u, v_attempt, 'selfie', 'image/png');
  perform app.verification_confirm_parts(u, v_attempt, 1000, 200, '{}');
  perform pg_temp.chk('J3 POSITIVE CONTROL: under a live training consent BOTH parts are labelled ALLOWED',
    (select bool_and(training_allowed) and count(*) = 2 from app.verification_captures where attempt_id = v_attempt)
    and (select content_type from app.verification_captures where attempt_id = v_attempt and part = 'selfie')
        = 'image/png');
  perform pg_temp.chk('J4 the person''s status counts what is kept and what is allowed',
    (app.verification_status(u) ->> 'captures_training_allowed')::int = 2
    and (app.verification_status(u) ->> 'captures_kept')::int >= 4
    and (select count(*) from app.verification_captures where user_id = u and not training_allowed) >= 2,
    (app.verification_status(u) ->> 'captures_kept') || ' kept, '
      || (app.verification_status(u) ->> 'captures_training_allowed') || ' allowed');
  perform pg_temp.chk('J5 the owner''s library lists every kept part WITH its label',
    exists (select 1 from jsonb_array_elements(app.verification_capture_library(v_owner)) e
             where (e ->> 'attempt_id')::uuid = v_attempt and (e ->> 'training_allowed')::boolean));
  v_r := pg_temp.refused(format('select app.verification_capture_library(%L)', v_mod));
  perform pg_temp.chk('J6 a non-owner cannot list the library', v_r like '42501%', v_r);
  perform app.verification_withdraw(u, 'ai_training');
  perform pg_temp.chk('J7 a training WITHDRAWAL flips every label to NOT allowed at once, and keeps the captures',
    (select bool_and(not training_allowed) and count(*) >= 2 from app.verification_captures where user_id = u));
  select count(*) into v_n from app.verification_withdraw(u, 'video_verification');
  perform pg_temp.chk('J8 a verification WITHDRAWAL returns every kept part to delete, and nothing stays listed',
    v_n >= 4 and not exists (select 1 from app.verification_captures where user_id = u), v_n::text);
  perform policy.set_feature_availability('video_verification', false, 'r690', 'close again');

  -- ================================================================ K. the DEV-only test erase (0144)
  perform policy.set_feature_availability('video_verification', true, 'r690', 'suite 690 section K');
  perform app.verification_consent(u2, 'video_verification', 1);
  perform fixtures.finish_profile(u2);
  select attempt_id into v_attempt from app.verification_start(u2);
  perform app.verification_claim_part(u2, v_attempt, 'video', 'video/mp4');
  perform app.verification_claim_part(u2, v_attempt, 'selfie', 'image/png');
  perform app.verification_confirm_parts(u2, v_attempt, 10, 10, '{}');
  if app.environment_kind() = 'dev' then
    select count(*) into v_n from app.verification_dev_erase(u2);
    perform pg_temp.chk('K1 the erase returns both parts to delete, removes the attempts and withdraws the consents',
      v_n = 2 and not exists (select 1 from app.photo_verification_attempts where user_id = u2)
      and not exists (select 1 from app.verification_consents where user_id = u2 and withdrawn_at is null)
      and exists (select 1 from app.verification_consents where user_id = u2), v_n::text);
    perform pg_temp.chk('K2 POSITIVE CONTROL: after the erase a fresh capture can start again',
      app.verification_consent(u2, 'video_verification', 1) is not null
      and (select attempt_id from app.verification_start(u2)) is not null);
  end if;
  perform policy.mark_environment('beta', 'r690', 'suite 690: the erase outside dev (rolled back)');
  v_r := pg_temp.refused(format('select * from app.verification_dev_erase(%L)', u2));
  perform pg_temp.chk('K3 OUTSIDE dev the erase is REFUSED (TWV14)', v_r like 'TWV14%', v_r);
  perform pg_temp.chk('K4 ...and the status does not offer it', not (app.verification_status(u2) ->> 'dev_erase')::boolean);

  -- ================================================================ H. not client surface; append-only
  perform pg_temp.chk('H1 no client role may execute the domain functions',
    not has_function_privilege('authenticated', 'app.verification_start(uuid)', 'execute')
    and not has_function_privilege('authenticated', 'app.verification_withdraw(uuid, app.verification_consent_kind)',
                                   'execute')
    and not has_function_privilege('anon', 'app.training_reward_redeem(uuid)', 'execute'));
  perform pg_temp.chk('H2 no client role may read the tables',
    not has_table_privilege('authenticated', 'app.photo_verification_attempts', 'select')
    and not has_table_privilege('authenticated', 'app.training_contributions', 'select'));
  v_r := pg_temp.refused(format('delete from app.verification_consents where user_id = %L', u));
  perform pg_temp.chk('H3 consents are append-only: no delete', v_r like '23001%', v_r);
  v_r := pg_temp.refused(format('update app.verification_consents set withdrawn_at = null where user_id = %L', u));
  perform pg_temp.chk('H4 ...and a withdrawal is never undone', v_r like '23001%', v_r);
end $$;

select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '690_video_verification: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '690_video_verification FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: built disabled; two consents; owner-only review; training and reward need every key';
end $$;

rollback;
