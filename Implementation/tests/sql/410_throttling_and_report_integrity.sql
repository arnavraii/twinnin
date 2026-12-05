-- 410_throttling_and_report_integrity.sql — M11-F, CR-051 (approved 2026-11-18).
--
-- WHAT THIS SUITE DEFENDS:
--
--   A. THROTTLING IS POLICY DATA: buckets are rows; a policy edit advances the version; an
--      unknown bucket is an error, never "unlimited".
--   B. THE LIMIT HOLDS: exactly `max_requests` allowed in a window, the next refused with a
--      retry hint; ANY over-limit bucket refuses the request; people are counted separately;
--      the counter row carries the policy version; ended windows are pruned.
--   C. REPORT CONTEXT (F3): a stranger and a nonexistent id are refused IDENTICALLY; every kind
--      of real interaction — connection, historical conversation, match, game session, the
--      reporter's own discovery decision — permits a report; a supplied conversation or session
--      must contain both people; the subject's decision about the reporter is not a context.
--   D. DEDUPLICATION (F2): a repeat while open is merged and counted, not a new row; a narrative
--      is kept as an additional statement; a different reason, a different context, or a
--      reviewed earlier report makes a NEW report; every submission is audited; the merged and
--      new acknowledgements have the same shape.
--   E. AVAILABILITY DOES NOT CHANGE THE ANSWER: reporting a restricted or ineligible person with a
--      context answers exactly as for anyone else.
--   F. MODERATORS SEE IT, AUDITED; NOT CLIENT SURFACE.
--
-- Rules 7, 44, 45, 50, 52, 58, 63, 74.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_vv integer; v_a uuid; v_b uuid; v_c uuid; v_d uuid; v_e uuid; v_f uuid; v_g uuid;
        v_conv uuid; v_conv2 uuid; v_sess uuid; v_mod uuid;
        r record; r2 record; i integer; v_err text; v_err2 text; v_n integer; v_ver0 integer;
begin
  v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  v_vv := (select version from policy.versions where id = v_ver);
  v_a := gen_random_uuid(); v_b := gen_random_uuid(); v_c := gen_random_uuid(); v_d := gen_random_uuid();
  v_e := gen_random_uuid(); v_f := gen_random_uuid(); v_g := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b), (v_c), (v_d), (v_e), (v_f), (v_g);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version,
                         declared_birth_date, timezone)
  select u, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, v_vv, '1995-05-05', 'America/Toronto'
    from unnest(array[v_a, v_b, v_c, v_d, v_e, v_f, v_g]) u;

  -- A–B: connected, with a persistent conversation. A–E: a match, since ended. A–F: a game
  -- session only. A passed on D in discovery. G liked A (A never saw G). C: a stranger to A.
  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id) values (v_conv, v_a), (v_conv, v_b);
  insert into app.connections (user_a, user_b, conversation_id) values (least(v_a, v_b), greatest(v_a, v_b), v_conv);
  insert into app.matches (user_lo, user_hi, ended_at, end_reason,
                           policy_a_id, policy_a_version, policy_b_id, policy_b_version, effective_ceiling)
  values (least(v_a, v_e), greatest(v_a, v_e), now(), 'test', v_ver, v_vv, v_ver, v_vv, 'icebreaker');
  insert into app.game_sessions (game_type, user_lo, user_hi, reachable_ceiling,
                                 policy_a_id, policy_a_version, policy_b_id, policy_b_version)
  values ('would_you_rather', least(v_a, v_f), greatest(v_a, v_f), 'icebreaker', v_ver, v_vv, v_ver, v_vv)
  returning id into v_sess;
  insert into app.discovery_decisions (actor_id, subject_id, decision, policy_a_id, policy_a_version,
                                       policy_b_id, policy_b_version, effective_ceiling)
  values (v_a, v_d, 'pass', v_ver, v_vv, v_ver, v_vv, 'icebreaker'),
         (v_g, v_a, 'like', v_ver, v_vv, v_ver, v_vv, 'icebreaker');
  -- A second conversation that does NOT contain A, for the supplied-context check.
  insert into app.conversations (scope) values ('persistent') returning id into v_conv2;
  insert into app.conversation_participants (conversation_id, user_id) values (v_conv2, v_b), (v_conv2, v_c);

  -- ================================================================ A. policy data
  perform chk('A1 the general ceiling and the abuse buckets are policy rows',
    (select count(*) from policy.rate_limits) >= 10 and exists (select 1 from policy.rate_limits where bucket = 'general'));
  v_ver0 := (select version from policy.rate_limits where bucket = 'chat_send_minute');
  update policy.rate_limits set max_requests = 3 where bucket = 'chat_send_minute';
  perform chk('A2 a policy edit advances the version (rule 45)',
    (select version from policy.rate_limits where bucket = 'chat_send_minute') = v_ver0 + 1);
  begin
    perform app.rate_limit_take(v_a, 'general,no_such_bucket');
    perform chk('A3 an unknown bucket raises, never means unlimited', false);
  exception when invalid_parameter_value then
    perform chk('A3 an unknown bucket raises, never means unlimited', true);
  end;
  perform chk('A4 and that refused call counted nothing',
    not exists (select 1 from app.rate_counters where user_id = v_a));

  -- ================================================================ B. the limit holds
  for i in 1 .. 3 loop
    select * into r from app.rate_limit_take(v_a, 'general,chat_send_minute');
    perform chk('B1 request ' || i || ' of 3 allowed (positive control)', r.allowed);
  end loop;
  select * into r from app.rate_limit_take(v_a, 'general,chat_send_minute');
  perform chk('B2 the 4th is refused, naming the bucket', not r.allowed and r.bucket = 'chat_send_minute', r::text);
  perform chk('B3 with a retry hint inside the window', r.retry_after between 0 and 60, r.retry_after::text);
  perform chk('B4 the refusal is recorded on the counter',
    (select refused from app.rate_counters where user_id = v_a and bucket = 'chat_send_minute') = 1);
  perform chk('B5 the counter carries the policy version in force',
    (select policy_version from app.rate_counters where user_id = v_a and bucket = 'chat_send_minute') = v_ver0 + 1);
  select * into r from app.rate_limit_take(v_b, 'general,chat_send_minute');
  perform chk('B6 another person is counted separately', r.allowed);
  select * into r from app.rate_limit_take(v_a, 'general');
  perform chk('B7 a bucket not over its limit still serves A elsewhere', r.allowed);
  -- An ended window is pruned by the next request anywhere.
  insert into app.rate_counters (user_id, bucket, window_start, hits, policy_version)
  values (v_c, 'general', now() - interval '1 hour', 5, 1);
  perform app.rate_limit_take(v_b, 'general');
  perform chk('B8 an ended window is pruned (retention: until the window ends)',
    not exists (select 1 from app.rate_counters where user_id = v_c and window_start < now() - interval '30 minutes'));

  -- ================================================================ C. report context
  begin
    perform app.report_user(v_a, v_c, 'harassment');
    v_err := 'none';
  exception when others then v_err := sqlstate || ':' || sqlerrm;
  end;
  begin
    perform app.report_user(v_a, gen_random_uuid(), 'harassment');
    v_err2 := 'none';
  exception when others then v_err2 := sqlstate || ':' || sqlerrm;
  end;
  perform chk('C1 a stranger is refused: report_context_required', v_err = '42501:report_context_required', v_err);
  perform chk('C2 a nonexistent id is refused IDENTICALLY (no existence oracle)', v_err = v_err2, v_err2);
  perform chk('C3 and neither stored anything',
    not exists (select 1 from app.user_reports where reporter_id = v_a));

  select * into r from app.report_user(v_a, v_b, 'harassment');
  perform chk('C4 a connection is a context (positive control)', r.report_id is not null);
  select * into r from app.report_user(v_a, v_e, 'harassment');
  perform chk('C5 a past match is a context', r.report_id is not null);
  select * into r from app.report_user(v_a, v_f, 'harassment');
  perform chk('C6 a game session is a context', r.report_id is not null);
  select * into r from app.report_user(v_a, v_d, 'harassment');
  perform chk('C7 the reporter''s own discovery decision is a context', r.report_id is not null);
  begin
    perform app.report_user(v_a, v_g, 'harassment');
    perform chk('C8 the SUBJECT''s decision about the reporter is not a context', false);
  exception when insufficient_privilege then
    perform chk('C8 the SUBJECT''s decision about the reporter is not a context', true);
  end;
  -- Historical: the connection ends and the conversation closes; the report still works.
  update app.connections set ended_at = now(), end_reason = 'test' where user_a = least(v_a, v_b);
  update app.conversations set closed_at = now() where id = v_conv;
  select * into r from app.report_user(v_b, v_a, 'other', null, v_conv, null);
  perform chk('C9 a historical conversation is still a context', r.report_id is not null);
  begin
    perform app.report_user(v_a, v_b, 'other', null, v_conv2, null);
    perform chk('C10 a supplied conversation must contain both', false);
  exception when insufficient_privilege then
    perform chk('C10 a supplied conversation must contain both', true);
  end;
  begin
    perform app.report_user(v_a, v_b, 'other', null, null, v_sess);
    perform chk('C11 a supplied session must be the pair''s', false);
  exception when insufficient_privilege then
    perform chk('C11 a supplied session must be the pair''s', true);
  end;
  select * into r from app.report_user(v_a, v_f, 'other', null, null, v_sess);
  perform chk('C12 the pair''s own session is accepted (positive control)', r.report_id is not null);
  begin
    perform app.report_user(v_a, v_a, 'other');
    perform chk('C13 self-report is still refused as before', false);
  exception when check_violation then
    perform chk('C13 self-report is still refused as before', true);
  end;

  -- ================================================================ D. deduplication
  v_n := (select count(*) from app.user_reports where reporter_id = v_a and subject_id = v_b);
  select * into r from app.report_user(v_a, v_b, 'harassment');
  select * into r2 from app.report_user(v_a, v_b, 'harassment', 'It happened again tonight.');
  perform chk('D1 a repeat while open is merged: same report, no new row',
    r.report_id = r2.report_id
    and (select count(*) from app.user_reports where reporter_id = v_a and subject_id = v_b) = v_n);
  perform chk('D2 and counted', (select repeat_count from app.user_reports where id = r.report_id) = 3
    and (select last_repeated_at from app.user_reports where id = r.report_id) is not null);
  perform chk('D3 the new narrative is kept as an additional statement, never discarded',
    (select narrative from app.user_report_additions where report_id = r.report_id) = 'It happened again tonight.');
  perform chk('D4 every submission is audited (merged ones marked)',
    (select count(*) from audit.events where event_type = 'safety.report_submitted'
       and after_state ->> 'report_id' = r.report_id::text) = 3
    and (select count(*) from audit.events where event_type = 'safety.report_submitted'
       and after_state ->> 'report_id' = r.report_id::text and (after_state ->> 'merged')::boolean) = 2);
  perform chk('D5 the ledger carries no narrative',
    not exists (select 1 from audit.events where after_state::text like '%happened again%'));
  select * into r2 from app.report_user(v_a, v_b, 'underage');
  perform chk('D6 a different reason is a NEW report (priority triage is never lost)', r2.report_id <> r.report_id);
  select * into r2 from app.report_user(v_a, v_b, 'harassment', null, v_conv, null);
  perform chk('D7 a different context is a NEW report', r2.report_id <> r.report_id);
  update app.user_reports set reviewed_at = now() where id = r.report_id;
  select * into r2 from app.report_user(v_a, v_b, 'harassment');
  perform chk('D8 once reviewed, a repeat is a NEW report', r2.report_id <> r.report_id);
  select * into r2 from app.report_user(v_a, v_b, 'harassment', null, null, null, true);
  perform chk('D9 merged and new acknowledge in the same shape; also-block still honoured',
    r2.report_id is not null and r2.blocked is true);

  -- ================================================================ E. availability
  update app.users set age_eligibility_state = 'ineligible' where id = v_e;
  select * into r from app.report_user(v_a, v_e, 'other');
  perform chk('E1 an ineligible person with a context: same acknowledgement', r.report_id is not null and r.blocked is false);
  update app.users set deleted_at = now() where id = v_f;
  select * into r from app.report_user(v_a, v_f, 'safety_concern');
  perform chk('E2 a deletion-pending person with a context: same acknowledgement', r.report_id is not null);

  -- ================================================================ F. moderators; not client surface
  insert into auth.users (id) values (gen_random_uuid());
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Mod', 'moderator' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_mod;
  select id as report_id into r from app.user_reports
   where reporter_id = v_a and subject_id = v_b and repeat_count = 3;
  select * into r2 from app.moderation_report_additions(v_mod, r.report_id);
  perform chk('F1 a moderator sees the count and the additional statement',
    r2.repeat_count = 3 and jsonb_array_length(r2.additions) = 1);
  perform chk('F2 and that read is audited',
    exists (select 1 from audit.events where event_type = 'moderation.report_viewed'
              and subject_id = r.report_id::text and after_state ->> 'part' = 'additional_statements'));
  perform chk('F3 not client surface: counters, additions and the functions',
    not has_table_privilege('authenticated', 'app.rate_counters', 'select')
    and not has_table_privilege('authenticated', 'app.user_report_additions', 'select')
    and not has_function_privilege('authenticated', 'app.rate_limit_take(uuid, text)', 'execute')
    and not has_function_privilege('authenticated', 'app.report_context_exists(uuid, uuid, uuid, uuid)', 'execute'));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '410_throttling_and_report_integrity: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '410_throttling_and_report_integrity FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: throttling is policy data, versioned, and an unknown bucket is an error';
  raise notice 'PASS: the limit holds per person and window; ended windows are pruned';
  raise notice 'PASS: a report needs a real interaction; stranger and nonexistent id refused identically';
  raise notice 'PASS: repeats while open are merged and counted, statements kept, every submission audited';
  raise notice 'PASS: availability does not change the acknowledgement; moderators see it, audited';
end $$;

rollback;
