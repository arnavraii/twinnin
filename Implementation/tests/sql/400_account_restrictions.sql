-- 400_account_restrictions.sql — M11-A. CR-047: account restriction beside age eligibility.
--
-- WHAT THIS SUITE DEFENDS:
--
--   A. THE MATRIX IS POLICY DATA: 7 capabilities × 3 kinds refused; a protected capability can
--      never be added to it or un-protected; an unknown capability is an error; the entitlement
--      catalogue gains nothing (nothing a restriction refuses can be sold).
--   B. RULE 63 UNTOUCHED: a restricted person is still `is_interactive`; the two states differ.
--   C. APPLYING: only after a review that found a violation; a moderator applies a TEMPORARY
--      one only; durations bounded by policy; rationale required; one at a time; a live call
--      ends `unavailable` and an active game is `abandoned` in the same transaction; audited
--      with the category as reason and NO rationale.
--   D. BEHAVIOUR A, BOTH SIDES: sending, dates, calls, discovery and games refused — the
--      restricted person is told `account_restricted`, everyone else `unavailable`.
--   E. HISTORY AND SAFETY PRESERVED: reads, the date read path and connections still answer
--      for both; nothing the restricted person caused is notified, but their own reminders are.
--   F. THE PERSON'S VIEW: kind, category, dates, appeal state — no rationale, operator or report.
--   G. APPEAL: escalated straight to safety leads; one open at a time; an agent cannot act; the
--      operator who applied it cannot decide it; an independent lead lifts it; generic resolve
--      refused; audited.
--   H. LIFT AND EXPIRY: a lift needs a reason and reopens every gate; an expired restriction is
--      not active.
--   I. NOT CLIENT SURFACE.
--
-- CR-047 (approved 2026-11-18); rules 6, 44, 50, 63, 64, 78.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_a uuid; v_b uuid; v_c uuid; v_conv uuid; v_conn uuid; v_mod uuid; v_lead uuid;
        v_lead2 uuid; v_agent uuid; v_rep uuid; v_call uuid; v_sess uuid; i integer;
begin
  -- A FULL policy in force (discovery and calls resolve the release state and ceilings).
  v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  v_a := gen_random_uuid(); v_b := gen_random_uuid(); v_c := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b), (v_c);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version,
                         declared_birth_date, timezone)
  values (v_a, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver), '1996-01-01', 'America/Toronto'),
         (v_b, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver), '1995-05-05', 'America/Toronto'),
         (v_c, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver), '1994-04-04', 'America/Toronto');
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  values (v_a, 'Ada', '1996-01-01', 'woman', 'women'), (v_b, 'Bo', '1995-05-05', 'man', 'men'),
         (v_c, 'Cy', '1994-04-04', 'man', 'men');

  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id) values (v_conv, v_a), (v_conv, v_b);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_a, v_b), greatest(v_a, v_b), v_conv) returning id into v_conn;

  for i in 1 .. 4 loop insert into auth.users (id) values (gen_random_uuid()); end loop;
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Mod', 'moderator' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_mod;
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Lead One', 'safety_lead' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_lead;
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Lead Two', 'safety_lead' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_lead2;
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Agent', 'support_agent' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_agent;

  -- One message of history, sent BEFORE any restriction.
  perform app.send_message(v_a, v_conv, 'hello before', gen_random_uuid());

  -- A reports B; the report is NOT yet reviewed.
  select report_id into v_rep from app.report_user(v_a, v_b, 'harassment', 'RATIONALE-NEVER-LEAKS narrative', null, null, false);

  -- A live call between them, and an active game session.
  select call_id into v_call from app.start_call(v_a, v_conn, 'voice');
  insert into app.game_sessions (game_type, user_lo, user_hi, reachable_ceiling,
                                 policy_a_id, policy_a_version, policy_b_id, policy_b_version)
  values ('would_you_rather', least(v_a, v_b), greatest(v_a, v_b), 'icebreaker', v_ver, 1, v_ver, 1)
  returning id into v_sess;

  create temporary table ids(a uuid, b uuid, c uuid, conv uuid, conn uuid, md uuid, lead uuid, lead2 uuid,
                             agent uuid, rep uuid, call uuid, sess uuid, restr uuid, appeal uuid) on commit drop;
  insert into ids (a, b, c, conv, conn, md, lead, lead2, agent, rep, call, sess)
  values (v_a, v_b, v_c, v_conv, v_conn, v_mod, v_lead, v_lead2, v_agent, v_rep, v_call, v_sess);
end $$;

-- ====================================================================== A. the matrix
do $$
declare v_err text;
begin
  perform chk('A1 the approved matrix: 7 capabilities refused under each of the 3 kinds',
              (select count(*) from policy.restriction_capabilities) = 21
              and (select count(distinct capability_key) from policy.restriction_capabilities) = 7);
  begin
    insert into policy.restriction_capabilities values ('permanent', 'safety.report');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('A2 a PROTECTED capability can never be restricted (report)', v_err = 'refused', v_err);
  begin
    insert into policy.restriction_capabilities values ('suspension', 'account.data_rights');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('A3 … nor data rights', v_err = 'refused', v_err);
  begin
    update policy.enforcement_capabilities set never_restricted = false where key = 'account.support';
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('A4 a protected capability cannot be un-protected', v_err = 'refused', v_err);
  perform chk('A5 all eight protected rows (10–14) are protected',
              (select count(*) from policy.enforcement_capabilities where never_restricted) = 8);
  begin
    perform app.restricted_for((select a from ids), 'made.up');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := 'refused';
  end;
  perform chk('A6 an unknown capability is an error, never a silent allow', v_err = 'refused', v_err);
  perform chk('A7 NOTHING a restriction refuses entered the entitlement catalogue (nothing to sell)',
              not exists (select 1 from policy.capabilities c
                           join policy.enforcement_capabilities e on e.key = c.key and not e.never_restricted
                          where not c.never_gated));
end $$;

-- ====================================================================== C. applying
do $$
declare v record; v_err text; v_id uuid;
begin
  select * into v from ids;
  begin
    perform app.apply_restriction(v.md, v.rep, 'temporary_restriction', 'harassment', 7, 'x');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('C1 no restriction before a REVIEW found a violation', v_err = 'review_required', v_err);
  perform app.review_report(v.md, v.rep, 'violation_noted', null);

  begin
    perform app.apply_restriction(v.md, v.rep, 'suspension', 'harassment', 30, 'x');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('C2 a MODERATOR cannot suspend', v_err = 'refused', v_err);
  begin
    perform app.apply_restriction(v.md, v.rep, 'temporary_restriction', 'harassment', 31, 'x');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('C3 a temporary restriction is bounded by policy (30 days)', v_err = 'duration_invalid', v_err);
  begin
    perform app.apply_restriction(v.lead, v.rep, 'permanent', 'harassment', 10, 'x');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('C4 a permanent restriction carries no duration', v_err = 'duration_invalid', v_err);
  begin
    perform app.apply_restriction(v.lead, v.rep, 'suspension', 'harassment', 30, '  ');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('C5 a rationale is required', v_err = 'rationale_required', v_err);

  v_id := app.apply_restriction(v.lead, v.rep, 'suspension', 'harassment', 30, 'RATIONALE-NEVER-LEAKS repeated contact');
  update ids set restr = v_id;
  perform chk('C6 POSITIVE CONTROL — a safety lead suspends the reviewed subject',
              app.is_restricted(v.b) and not app.is_restricted(v.a));
  perform chk('C7 the live call ENDED as `unavailable`, attributed to nobody',
              (select state = 'ended' and end_reason = 'unavailable' and ended_by is null from app.calls where id = v.call));
  perform chk('C8 the active game was closed as `abandoned`, never `complete`',
              (select status from app.game_sessions where id = v.sess) = 'abandoned');
  perform chk('C9 the connection and the conversation are NOT destroyed',
              (select ended_at is null from app.connections where id = v.conn)
              and (select closed_at is null from app.conversations where id = v.conv));
  perform chk('C10 audited with the CATEGORY as reason — the rationale never enters the ledger',
              exists (select 1 from audit.events where event_type = 'moderation.restriction_applied'
                        and subject_id = v_id::text and reason = 'harassment' and actor_type = 'operator')
              and not exists (select 1 from audit.events
                               where coalesce(after_state::text, '') ~ 'RATIONALE-NEVER-LEAKS'
                                  or coalesce(reason, '') ~ 'RATIONALE-NEVER-LEAKS'));
  begin
    perform app.apply_restriction(v.lead, v.rep, 'permanent', 'harassment', null, 'again');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('C11 one restriction at a time (change = lift, then apply)', v_err = 'already_restricted', v_err);
  begin
    update app.account_restrictions set expires_at = expires_at + interval '1 day' where id = v_id;
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('C12 a restriction is immutable apart from lifting', v_err = 'refused', v_err);
end $$;

-- ====================================================================== B, D, E. behaviour
do $$
declare v record; e record; v_err text;
begin
  select * into v from ids;
  perform chk('B1 RULE 63 UNTOUCHED: the restricted person is still age-eligible and interactive',
              app.is_interactive(v.b) and app.restricted_for(v.b, 'connection.basic_messaging'));

  select * into e from app.conversation_send_eligibility(v.b, v.conv);
  perform chk('D1 the RESTRICTED person cannot send — and is told why (their notice says so)',
              not e.permitted and e.reason = 'account_restricted', e.reason);
  select * into e from app.conversation_send_eligibility(v.a, v.conv);
  perform chk('D2 the OTHER person cannot send either — told only `unavailable` (behaviour A)',
              not e.permitted and e.reason = 'unavailable', e.reason);
  select * into e from app.date_plan_eligibility(v.a, v.conv);
  perform chk('D3 date WRITES refused for the other person too, as `unavailable`',
              not e.permitted and e.reason = 'unavailable', e.reason);
  select * into e from app.call_eligibility(v.b, v.conn);
  perform chk('D4 the restricted person cannot call', not e.permitted and e.reason = 'account_restricted', e.reason);
  select * into e from app.call_eligibility(v.a, v.conn);
  perform chk('D5 nor can they be called — `unavailable`', not e.permitted and e.reason = 'unavailable', e.reason);
  perform chk('D6 invisible in discovery, and blind to it, in both directions',
              not app.pair_discoverable(v.c, v.b) and not app.pair_discoverable(v.b, v.c));
  perform chk('D7 POSITIVE CONTROL — two unrestricted people remain discoverable to each other',
              app.pair_discoverable(v.a, v.c));
  perform chk('D8 nothing the restricted person causes is notified to anyone',
              not app.notification_permitted(v.a, v.b, v.conv, v.conn));
  perform chk('D9 … but their OWN reminders and support replies still reach them (no actor)',
              app.notification_permitted(v.b, null, null, null));

  select * into e from app.date_plan_access(v.a, v.conv);
  perform chk('E1 HISTORY PRESERVED: the date read path still answers for the other person',
              e.permitted, e.reason);
  select * into e from app.date_plan_access(v.b, v.conv);
  perform chk('E2 … and for the restricted person (read-only, row 8)', e.permitted, e.reason);
  perform chk('E3 the connection is still listed for BOTH (behaviour A: read-only, not gone)',
              exists (select 1 from app.list_connections(v.a) where counterparty_id = v.b)
              and exists (select 1 from app.list_connections(v.b) where counterparty_id = v.a));
  -- The first draft asserted count >= 0, which nothing could fail; it now reads the one
  -- message sent before the restriction, from both sides.
  perform chk('E4 the conversation history still reads for BOTH, restricted person included',
              (select count(*) from app.list_messages(v.b, v.conv)) = 1
              and (select count(*) from app.list_messages(v.a, v.conv)) = 1);
end $$;

-- ====================================================================== F, G. the person; the appeal
do $$
declare v record; m record; v_err text; v_case uuid;
begin
  select * into v from ids;
  select * into m from app.my_restriction(v.b);
  perform chk('F1 the person sees kind, category, dates and appeal state',
              m.kind = 'suspension' and m.category = 'harassment' and m.expires_at is not null and m.appeal = 'none');
  perform chk('F2 … and NO rationale, operator, report or reporter (by the function''s shape)',
              (select array_agg(p.parameter_name::text order by p.ordinal_position)
                 from information_schema.routines r
                 join information_schema.parameters p on p.specific_name = r.specific_name
                where r.routine_schema = 'app' and r.routine_name = 'my_restriction' and p.parameter_mode = 'OUT')
              = array['kind', 'category', 'effective_from', 'expires_at', 'appeal']);
  perform chk('F3 an unrestricted person has no restriction to see',
              not exists (select 1 from app.my_restriction(v.a)));

  v_case := app.restriction_appeal(v.b, 'I think this is a mistake.');
  update ids set appeal = v_case;
  perform chk('G1 the appeal opens straight to safety leads (escalated, urgent)',
              (select status = 'escalated' and urgent and category = 'appeal' from app.support_cases where id = v_case)
              and (select appeal from app.my_restriction(v.b)) = 'open');
  begin
    perform app.restriction_appeal(v.b, 'again');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('G2 one open appeal at a time', v_err = 'appeal_open', v_err);
  begin
    perform app.decide_appeal(v.agent, v_case, true, 'x');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('G3 a support AGENT cannot decide an appeal', v_err = 'refused', v_err);
  begin
    perform app.decide_appeal(v.lead, v_case, true, 'x');
    v_err := 'none';
  exception when insufficient_privilege then v_err := sqlerrm;
  end;
  perform chk('G4 the lead who APPLIED it cannot decide the appeal (independence)',
              v_err = 'appeal_not_independent', v_err);
  begin
    perform app.lift_restriction(v.lead, v.restr, 'self-review');
    v_err := 'none';
  exception when insufficient_privilege then v_err := sqlerrm;
  end;
  perform chk('G5 … nor lift it around the appeal while it is open', v_err = 'appeal_not_independent', v_err);
  begin
    perform app.support_resolve(v.lead2, v_case, 'answered');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('G6 an appeal cannot be closed by a generic resolve', v_err = 'use_appeal_decision', v_err);

  perform app.decide_appeal(v.lead2, v_case, true, 'contact was mutual; restriction lifted');
  perform chk('G7 POSITIVE CONTROL — an INDEPENDENT lead lifts it; the case resolves as lifted',
              not app.is_restricted(v.b)
              and (select resolution from app.support_cases where id = v_case) = 'restriction_lifted'
              and (select appeal from app.my_restriction(v.b) union all select 'none' limit 1) = 'none');
  perform chk('G8 the decision and the lift are audited, with the reason, as the operator',
              exists (select 1 from audit.events where event_type = 'moderation.appeal_decided' and subject_id = v_case::text)
              and exists (select 1 from audit.events where event_type = 'moderation.restriction_lifted'
                            and subject_id = v.restr::text and actor_id = v.lead2));
end $$;

-- ====================================================================== H. lift and expiry
do $$
declare v record; e record; v_err text;
begin
  select * into v from ids;
  select * into e from app.conversation_send_eligibility(v.a, v.conv);
  perform chk('H1 after the lift every gate opens again (sending)', e.permitted, e.reason);
  perform chk('H2 … discovery', app.pair_discoverable(v.c, v.b));
  begin
    perform app.lift_restriction(v.lead2, v.restr, 'again');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('H3 a lifted restriction cannot be lifted again', v_err = 'already_lifted', v_err);
  -- On a LIVE restriction (the first draft tried an already-lifted one and accepted either
  -- refusal): the reason is checked before anything else.
  begin
    perform app.lift_restriction(v.lead2,
      app.apply_restriction(v.md, v.rep, 'temporary_restriction', 'harassment', 3, 'second'), '');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('H4 a lift needs a reason', v_err = 'reason_required', v_err);

  -- An EXPIRED restriction (written directly with past dates) is not active.
  insert into app.account_restrictions (user_id, kind, category, internal_rationale, applied_by,
                                        effective_from, expires_at)
  values (v.c, 'temporary_restriction', 'spam_or_scam', 'old', v.md,
          now() - interval '10 days', now() - interval '3 days');
  perform chk('H5 an EXPIRED restriction refuses nothing',
              not app.is_restricted(v.c) and not app.restricted_for(v.c, 'connection.basic_messaging'));
end $$;

-- ====================================================================== P. disclosure parity (CR-050)
-- To OTHER users, a RESTRICTED counterparty and an INELIGIBLE one must look identical, so no
-- outcome can be inferred. A has b (restricted) and c (made ineligible) as connections and matches.
do $$
declare v record; v_conv_c uuid; v_conn_c uuid; v_pol record; e1 record; e2 record;
begin
  select * into v from ids;
  perform app.apply_restriction(v.md, v.rep, 'temporary_restriction', 'harassment', 3, 'parity');
  insert into app.conversations (scope) values ('persistent') returning id into v_conv_c;
  insert into app.conversation_participants (conversation_id, user_id) values (v_conv_c, v.a), (v_conv_c, v.c);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v.a, v.c), greatest(v.a, v.c), v_conv_c) returning id into v_conn_c;
  select id, version into v_pol from policy.versions where jurisdiction_code = 'CA-ON' order by version desc limit 1;
  insert into app.matches (user_lo, user_hi, policy_a_id, policy_a_version, policy_b_id, policy_b_version, effective_ceiling)
  values (least(v.a, v.b), greatest(v.a, v.b), v_pol.id, v_pol.version, v_pol.id, v_pol.version, 'icebreaker'),
         (least(v.a, v.c), greatest(v.a, v.c), v_pol.id, v_pol.version, v_pol.id, v_pol.version, 'icebreaker');
  -- c loses age eligibility (rule 63's state, written directly for the fixture).
  update app.users set age_eligibility_state = 'unknown', age_eligible_at = null where id = v.c;

  perform chk('P0 premise: b is restricted and eligible; c is unrestricted and NOT eligible',
              app.is_restricted(v.b) and app.is_interactive(v.b) and not app.is_restricted(v.c) and not app.is_interactive(v.c));
  perform chk('P1 connections: BOTH stay listed for A, read-only (was: the ineligible one vanished)',
              exists (select 1 from app.list_connections(v.a) where counterparty_id = v.b)
              and exists (select 1 from app.list_connections(v.a) where counterparty_id = v.c));
  select * into e1 from app.conversation_send_eligibility(v.a, v.conv);
  select * into e2 from app.conversation_send_eligibility(v.a, v_conv_c);
  perform chk('P2 sending: the SAME answer for both', not e1.permitted and not e2.permitted
              and e1.reason = 'unavailable' and e2.reason = 'unavailable', e1.reason || '/' || e2.reason);
  select * into e1 from app.date_plan_access(v.a, v.conv);
  select * into e2 from app.date_plan_access(v.a, v_conv_c);
  perform chk('P3 date reads / cancel / check-in: the SAME answer for both (history kept)',
              e1.permitted and e2.permitted, coalesce(e1.reason, '-') || '/' || coalesce(e2.reason, '-'));
  select * into e1 from app.call_eligibility(v.a, v.conn);
  select * into e2 from app.call_eligibility(v.a, v_conn_c);
  perform chk('P4 calls: the SAME answer for both', not e1.permitted and not e2.permitted
              and e1.reason = e2.reason, e1.reason || '/' || e2.reason);
  perform chk('P5 matches: BOTH hidden (pre-connection state is inert and invisible)',
              not exists (select 1 from app.list_matches(v.a) where counterparty_id in (v.b, v.c)));
  -- A REAL block (the first draft only counted rows): a block is a different event, ends the
  -- connection, and is not what parity hides.
  perform app.block_user(v.a, v.c);
  perform chk('P6 a BLOCKED counterparty still disappears — parity does not hide a block',
              not exists (select 1 from app.list_connections(v.a) where counterparty_id = v.c)
              and exists (select 1 from app.list_connections(v.a) where counterparty_id = v.b));
end $$;

-- ====================================================================== I. surface
do $$
begin
  perform chk('I1 no client role reads restrictions or the matrix',
              not has_table_privilege('authenticated', 'app.account_restrictions', 'select')
              and not has_table_privilege('authenticated', 'policy.restriction_capabilities', 'select'));
  perform chk('I2 no client role applies, lifts, appeals or resolves anything directly',
              not has_function_privilege('authenticated', 'app.apply_restriction(uuid, uuid, app.restriction_kind, app.restriction_category, integer, text)', 'execute')
              and not has_function_privilege('authenticated', 'app.lift_restriction(uuid, uuid, text)', 'execute')
              and not has_function_privilege('authenticated', 'app.restriction_appeal(uuid, text)', 'execute')
              and not has_function_privilege('anon', 'app.my_restriction(uuid)', 'execute')
              and not has_function_privilege('authenticated', 'app.restricted_for(uuid, text)', 'execute'));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '400_account_restrictions: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '400_account_restrictions FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: the matrix is policy data; protected rows can never be restricted or sold';
  raise notice 'PASS: rule 63 untouched — restriction is a separate state beside eligibility';
  raise notice 'PASS: applied only after a violation review, bounded, audited without the rationale; calls end, games abandon';
  raise notice 'PASS: behaviour A — both sides refused; account_restricted to the person, unavailable to others';
  raise notice 'PASS: history, date reads, connections and own reminders preserved';
  raise notice 'PASS: the person sees kind, category, dates and appeal only';
  raise notice 'PASS: appeals go to an independent safety lead; generic resolve refused; audited';
  raise notice 'PASS: lifting and expiry reopen every gate';
  raise notice 'PASS: restricted and ineligible counterparties are indistinguishable to others (CR-050)';
  raise notice 'PASS: not client surface';
end $$;

rollback;
