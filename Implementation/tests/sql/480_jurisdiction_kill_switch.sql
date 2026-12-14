-- 480_jurisdiction_kill_switch.sql — M11-E E-3: the jurisdiction kill-switch drill, as REQUIREMENTS (CR-055).
--
-- ONE transaction, ROLLED BACK; synthetic users only. The first version of this drill (2026-11-20) pinned four
-- findings (K1–K4) describing what closing a jurisdiction did NOT do. CR-055 was approved and built (0097, 0098), and
-- this suite was rewritten as the product owner required: every requirement is asserted and must PASS — none is a
-- recorded finding (rule 58: the K checks described the defect, not the requirement).
--
-- The drill: A, B, C live in CA-ON; X, Y live in US-TX (an open jurisdiction). A–X is a cross-border connection with
-- history, a live call, an unfinished game, a pending invitation and a match; A–B have a confirmed date. CA-ON is then
-- SUSPENDED and later REOPENED. Every negative has a positive control taken BEFORE suspension (or on the open side),
-- so a refusal is never the result of a path that was not live (rule 74).
--
--   P. POSITIVE CONTROLS before suspension — each path the drill refuses later works now.
--   R. REGISTRATION — ONE decision: refused while suspended; the lever cannot reopen it; `internal` (which forbids
--      registration) is now honoured; the public projection says the same as provisioning.
--   D. DISCOVERY AND MATCHING — the suspended jurisdiction's people are hidden in both directions; the open side still
--      sees each other.
--   I. INTERACTIONS, BOTH PARTICIPANTS — chat, calls, games, invitations and date writes refused for the affected
--      person AND the unaffected counterparty; the counterparty's refusal is the SAME neutral `unavailable` a
--      restricted counterparty gives, naming neither the jurisdiction nor the reason.
--   T. IN-FLIGHT STATE — the live call ended (`unavailable`, key destroyed), the unfinished game abandoned (never
--      completed), the pending invitation withdrawn, the confirmed date preserved.
--   S. PROTECTED CAPABILITIES — block, report, safety resources, check-in, trusted share, Help, appeals, data rights
--      and account access stay available; a check-in can still be set on the confirmed date.
--   H. HISTORY AND EVIDENCE PRESERVED — messages, conversations, connections, reports and date plans readable and
--      undeleted; rule 63 untouched; the suspension audited with its effects.
--   O. REOPENING — needs a stated reason; restores CAPABILITY only; nothing ended, abandoned or withdrawn returns.
--
-- CR-055 (approved 2026-11-20); CR-047; CR-050; CR-049 §3.6; rules 2, 7, 58, 61, 63, 74, 78.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

-- ====================================================================== setup and P. positive controls
do $$
declare
  v_on uuid; v_tx uuid; v_onv integer; v_txv integer;
  v_a uuid; v_b uuid; v_c uuid; v_x uuid; v_y uuid;
  v_conv_ax uuid; v_conn_ax uuid; v_conv_ab uuid; v_conn_ab uuid; v_match uuid; v_inv uuid; v_sess uuid;
  v_call uuid; v_plan uuid; v_opt uuid; v_venue uuid; v_when timestamptz; v_state app.release_state;
  e record; v_err text;
begin
  begin v_on := (policy.resolve('CA-ON')).policy_id; exception when others then v_on := null; end;
  if v_on is null then v_on := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint); end if;
  begin v_tx := (policy.resolve('US-TX')).policy_id; exception when others then v_tx := null; end;
  if v_tx is null then v_tx := fixtures.seed_policy('US-TX', 'flirty', 21::smallint); end if;
  v_onv := (select version from policy.versions where id = v_on);
  v_txv := (select version from policy.versions where id = v_tx);
  select state into v_state from policy.jurisdiction_release where jurisdiction_code = 'CA-ON';

  v_a := gen_random_uuid(); v_b := gen_random_uuid(); v_c := gen_random_uuid();
  v_x := gen_random_uuid(); v_y := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b), (v_c), (v_x), (v_y);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  values (v_a, 'CA-ON', 'en-CA', 'eligible', now(), v_on, v_onv, '1996-01-01', 'America/Toronto'),
         (v_b, 'CA-ON', 'en-CA', 'eligible', now(), v_on, v_onv, '1995-05-05', 'America/Toronto'),
         (v_c, 'CA-ON', 'en-CA', 'eligible', now(), v_on, v_onv, '1994-04-04', 'America/Toronto'),
         (v_x, 'US-TX', 'en-US', 'eligible', now(), v_tx, v_txv, '1993-03-03', 'America/Chicago'),
         (v_y, 'US-TX', 'en-US', 'eligible', now(), v_tx, v_txv, '1992-02-02', 'America/Chicago');
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  values (v_a, 'Ada', '1996-01-01', 'woman', 'women'), (v_b, 'Bo', '1995-05-05', 'man', 'men'),
         (v_c, 'Cy', '1994-04-04', 'man', 'men'), (v_x, 'Xan', '1993-03-03', 'man', 'men'),
         (v_y, 'Yu', '1992-02-02', 'woman', 'women');
  -- Rule 58 (0137): a like is a REQUEST and needs the sender's profile essentials; the drill's likes are POSITIVE
  -- controls, so the people who send them get the essentials first. What the drill tests is unchanged.
  perform fixtures.give_essentials(v_b);
  perform fixtures.give_essentials(v_x);
  perform fixtures.give_essentials(v_y);

  -- A–X: a cross-border connection with a conversation and a live match.
  insert into app.conversations (scope) values ('persistent') returning id into v_conv_ax;
  insert into app.conversation_participants (conversation_id, user_id) values (v_conv_ax, v_a), (v_conv_ax, v_x);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_a, v_x), greatest(v_a, v_x), v_conv_ax) returning id into v_conn_ax;
  insert into app.matches (user_lo, user_hi, policy_a_id, policy_a_version, policy_b_id, policy_b_version,
                           effective_ceiling)
  values (least(v_a, v_x), greatest(v_a, v_x), v_on, v_onv, v_tx, v_txv, 'icebreaker') returning id into v_match;
  -- A–B: a connection with a confirmed date.
  insert into app.conversations (scope) values ('persistent') returning id into v_conv_ab;
  insert into app.conversation_participants (conversation_id, user_id) values (v_conv_ab, v_a), (v_conv_ab, v_b);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_a, v_b), greatest(v_a, v_b), v_conv_ab) returning id into v_conn_ab;

  -- P. every path the drill will refuse is LIVE first.
  perform chk('P1 positive: the jurisdiction answer is `permitted` for both sides before suspension',
              app.jurisdiction_interaction_permitted(v_a) and app.jurisdiction_interaction_permitted(v_x));
  perform chk('P2 positive: X sees the CA-ON people in discovery, and they see X',
              app.pair_discoverable(v_x, v_b) and app.pair_discoverable(v_b, v_x));
  select * into e from app.record_discovery_decision(v_b, v_y, 'like');
  perform chk('P11 positive: B''s like on Y is recorded before suspension',
              exists (select 1 from app.discovery_decisions where actor_id = v_b and subject_id = v_y and decision = 'like'));
  perform chk('P3 positive: the match is listed for X', exists (select 1 from app.list_matches(v_x) where counterparty_id = v_a));
  perform app.send_message(v_x, v_conv_ax, 'drill: before suspension', gen_random_uuid());
  perform app.send_message(v_a, v_conv_ax, 'drill: reply before suspension', gen_random_uuid());
  perform chk('P4 positive: both participants send messages before suspension',
              (select count(*) from app.messages where conversation_id = v_conv_ax) = 2);
  select * into e from app.call_eligibility(v_x, v_conn_ax);
  perform chk('P5 positive: X may call A before suspension', e.permitted, e.reason);
  select call_id into v_call from app.start_call(v_x, v_conn_ax, 'voice');
  perform chk('P6 positive: a call is placed and live', exists (select 1 from app.calls where id = v_call and state <> 'ended'));
  select invitation_id into v_inv from app.invite_to_game(v_x, v_match, 'would_you_rather');
  perform chk('P7 positive: an invitation is created and pending',
              exists (select 1 from app.game_invitations where id = v_inv and status = 'pending'));
  insert into app.game_sessions (game_type, user_lo, user_hi, reachable_ceiling,
                                 policy_a_id, policy_a_version, policy_b_id, policy_b_version)
  values ('would_you_rather', least(v_a, v_x), greatest(v_a, v_x), 'icebreaker', v_on, v_onv, v_tx, v_txv)
  returning id into v_sess;
  select * into e from app.date_plan_eligibility(v_x, v_conv_ax);
  perform chk('P8 positive: X may plan a date with A before suspension', e.permitted, e.reason);

  select plan_id into v_plan from app.create_date_plan(v_a, v_conv_ab);
  select id into v_venue from app.venues where name = 'Dark Horse Espresso';
  v_when := (current_date + 3)::timestamp at time zone 'UTC' + interval '22 hours';
  select option_id into v_opt from app.add_date_option(v_a, v_plan, v_venue, 'coffee', v_when);
  perform app.vote_date_option(v_a, v_opt);
  perform app.vote_date_option(v_b, v_opt);
  perform chk('P9 positive: the A–B date is confirmed before suspension',
              exists (select 1 from app.date_plans where id = v_plan and confirmed_at is not null));

  -- A fresh auth row proves registration is open under the starting state.
  declare v_p uuid := gen_random_uuid(); begin
    insert into auth.users (id) values (v_p);
    begin perform app.provision_user(v_p, 'CA-ON'); v_err := null; exception when others then v_err := sqlerrm; end;
  end;
  perform chk('P10 positive: registration is open in CA-ON before suspension (state ' || v_state || ')',
              v_err is null, coalesce(v_err, ''));

  create temporary table ids(a uuid, b uuid, c uuid, x uuid, y uuid, conv_ax uuid, conn_ax uuid, conv_ab uuid,
                             conn_ab uuid, match uuid, inv uuid, sess uuid, call uuid, plan uuid, opt uuid,
                             at timestamptz, orig app.release_state, msgs integer, convs integer, conns integer,
                             reports integer, plans integer) on commit drop;
  insert into ids values (v_a, v_b, v_c, v_x, v_y, v_conv_ax, v_conn_ax, v_conv_ab, v_conn_ab, v_match, v_inv,
                          v_sess, v_call, v_plan, v_opt, v_when, v_state, 0, 0, 0, 0, 0);
end $$;

-- ====================================================================== SUSPEND (inside the rolled-back transaction)
do $$
declare v record; v_err text;
begin
  select * into v from ids;
  -- A report filed BEFORE suspension is evidence the suspension must not touch.
  perform app.report_user(v.x, v.a, 'other', 'drill: evidence before suspension', v.conv_ax);
  update ids set msgs  = (select count(*) from app.messages where conversation_id in (v.conv_ax, v.conv_ab)),
                 convs = (select count(*) from app.conversations where id in (v.conv_ax, v.conv_ab)),
                 conns = (select count(*) from app.connections where id in (v.conn_ax, v.conn_ab)),
                 reports = (select count(*) from app.user_reports where subject_id in (v.a, v.x) or reporter_id in (v.a, v.x)),
                 plans = (select count(*) from app.date_plans where id = v.plan);
  perform policy.set_release_state('CA-ON', 'suspended', 'TEST-480 drill', 'kill-switch drill');
end $$;

-- ====================================================================== R. registration: ONE decision
do $$
declare v record; v_err text; v_p uuid; v_open boolean;
begin
  select * into v from ids;
  v_p := gen_random_uuid(); insert into auth.users (id) values (v_p);
  begin perform app.provision_user(v_p, 'CA-ON'); v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('R1 a NEW registration in the suspended jurisdiction is refused', v_err = 'registration_closed', coalesce(v_err, 'provisioned'));
  perform chk('R2 the registration lever is ON, yet cannot reopen what the state forbids (one decision)',
              (select registration_open from policy.jurisdiction_release where jurisdiction_code = 'CA-ON')
              and not policy.registration_permitted('CA-ON'));
  select registration_open into v_open from app.public_jurisdiction('CA-ON');
  perform chk('R3 the public projection says exactly what provisioning does', v_open is false, coalesce(v_open::text, 'null'));
  perform chk('R4 provisioning and the projection both read policy.registration_permitted, nothing else',
              (select bool_and(p.prosrc ~ 'registration_permitted\(' and p.prosrc !~ 'r\.registration_open')
                 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                where n.nspname = 'app' and p.proname in ('provision_user_core', 'public_jurisdiction')));
  v_p := gen_random_uuid(); insert into auth.users (id) values (v_p);
  begin perform app.provision_user(v_p, 'US-TX'); v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('R5 positive: registration in the OPEN jurisdiction still works', v_err is null, coalesce(v_err, ''));
  perform chk('R6 `internal` forbids registration, and that is now honoured (formerly two disagreeing switches)',
              not (select registration_permitted from policy.release_state_capabilities where release_state = 'internal')
              and policy.registration_permitted('US-TX'));
end $$;

-- ====================================================================== D. discovery and matching
do $$
declare v record; v_err text; r record;
begin
  select * into v from ids;
  perform chk('D1 the suspended jurisdiction''s people are hidden from the open side',
              not app.pair_discoverable(v.x, v.b) and not app.pair_discoverable(v.y, v.a));
  perform chk('D2 … and see nobody themselves', not app.pair_discoverable(v.b, v.x) and not app.pair_discoverable(v.b, v.c));
  perform chk('D3 positive: two people in the OPEN jurisdiction still see each other',
              app.pair_discoverable(v.x, v.y) and app.pair_discoverable(v.y, v.x));
  perform chk('D4 the existing match is hidden from the unaffected person''s matches',
              not exists (select 1 from app.list_matches(v.x) where counterparty_id = v.a));
  -- B liked Y before suspension (P11). A match needs the reverse like; the domain answers a like on someone it cannot
  -- show with a silent `matched = false` and records nothing — the same answer as for anyone hidden (CR-050).
  select * into r from app.record_discovery_decision(v.y, v.b, 'like');
  perform chk('D5 a like on a suspended person makes NO match and records nothing, even though they liked first',
              r.matched is false and r.match_id is null
              and not exists (select 1 from app.discovery_decisions where actor_id = v.y and subject_id = v.b)
              and not exists (select 1 from app.matches where user_lo = least(v.y, v.b) and user_hi = greatest(v.y, v.b)));
  perform app.record_discovery_decision(v.x, v.y, 'like');
  select * into r from app.record_discovery_decision(v.y, v.x, 'like');
  perform chk('D6 positive: matching on the OPEN side still works', r.matched is true and r.match_id is not null);
end $$;

-- ====================================================================== I. interactions, both participants
do $$
declare v record; e record; v_err text; v_reason_x text;
begin
  select * into v from ids;
  select * into e from app.conversation_send_eligibility(v.a, v.conv_ax);
  perform chk('I1 the affected person cannot send', not e.permitted, e.reason);
  select * into e from app.conversation_send_eligibility(v.x, v.conv_ax);
  v_reason_x := e.reason;
  perform chk('I2 the UNAFFECTED participant cannot send either — told only `unavailable`',
              not e.permitted and e.reason = 'unavailable', e.reason);
  begin perform app.send_message(v.x, v.conv_ax, 'drill: while suspended', gen_random_uuid()); v_err := null;
  exception when others then v_err := 'refused'; end;
  perform chk('I3 an actual send by the unaffected participant is refused', v_err = 'refused', coalesce(v_err, 'sent'));
  select * into e from app.call_eligibility(v.a, v.conn_ax);
  perform chk('I4 the affected person cannot call', not e.permitted, e.reason);
  select * into e from app.call_eligibility(v.x, v.conn_ax);
  perform chk('I5 nor can they be called — `unavailable`', not e.permitted and e.reason = 'unavailable', e.reason);
  begin perform app.start_call(v.x, v.conn_ax, 'video'); v_err := null; exception when others then v_err := 'refused'; end;
  perform chk('I6 an actual call start is refused', v_err = 'refused'
              and (select count(*) from app.calls where (initiator_id, recipient_id) in ((v.x, v.a), (v.a, v.x))) = 1,
              coalesce(v_err, 'started'));
  begin perform app.invite_to_game(v.x, v.match, 'would_you_rather'); v_err := null; exception when others then v_err := 'refused'; end;
  perform chk('I7 a new game invitation is refused', v_err = 'refused', coalesce(v_err, 'invited'));
  select * into e from app.date_plan_eligibility(v.x, v.conv_ax);
  perform chk('I8 date-plan WRITES refused for the unaffected participant — `unavailable`',
              not e.permitted and e.reason = 'unavailable', e.reason);
  select * into e from app.date_plan_eligibility(v.b, v.conv_ab);
  perform chk('I9 … and for the affected people', not e.permitted, e.reason);
  begin perform app.add_date_option(v.a, v.plan, (select id from app.venues where name = 'Dark Horse Espresso'), 'coffee', v.at);
    v_err := null; exception when others then v_err := 'refused'; end;
  perform chk('I10 a new date option is refused', v_err = 'refused', coalesce(v_err, 'added'));
  -- NEUTRALITY: the counterparty learns nothing a restricted or ineligible counterparty would not tell them.
  perform chk('I11 the unaffected person''s refusal names neither jurisdiction nor reason (same `unavailable` as CR-050)',
              v_reason_x = 'unavailable' and v_reason_x !~* '(jurisdiction|suspend|region|release)');
  perform chk('I12 rule 63 untouched: the affected person is still age-eligible and `is_interactive`',
              app.is_interactive(v.a) and app.restricted_for(v.a, 'connection.basic_messaging'));
  perform chk('I13 the affected person has NO account restriction (not a moderation decision; no SF-09)',
              not app.is_restricted(v.a) and not exists (select 1 from app.my_restriction(v.a))
              and not app.jurisdiction_interaction_permitted(v.a) and app.jurisdiction_interaction_permitted(v.x));
end $$;

-- ====================================================================== T. in-flight state
do $$
declare v record;
begin
  select * into v from ids;
  perform chk('T1 the live call ENDED as `unavailable`, unattributed, its key destroyed',
              exists (select 1 from app.calls where id = v.call and state = 'ended' and end_reason = 'unavailable'
                         and ended_by is null and e2ee_key is null));
  perform chk('T2 the unfinished game is ABANDONED, never completed (no Keep Talking follows)',
              (select status from app.game_sessions where id = v.sess) = 'abandoned');
  perform chk('T3 the pending invitation is WITHDRAWN',
              (select status from app.game_invitations where id = v.inv) = 'withdrawn');
  perform chk('T4 the confirmed date is PRESERVED, still confirmed',
              exists (select 1 from app.date_plans where id = v.plan and confirmed_at is not null
                         and selected_option_id = v.opt and cancelled_at is null));
  perform chk('T5 the suspension is audited with its effects (counts only)',
              exists (select 1 from audit.events where event_type = 'release_state.changed' and subject_id = 'CA-ON'
                         and after_state ->> 'state' = 'suspended'
                         and (after_state -> 'suspension_effects' ->> 'calls_ended')::int >= 1
                         and (after_state -> 'suspension_effects' ->> 'sessions_abandoned')::int >= 1
                         and (after_state -> 'suspension_effects' ->> 'invitations_withdrawn')::int >= 1));
end $$;

-- ====================================================================== S. protected capabilities
do $$
declare v record; e record; v_err text; v_case uuid; v_n integer; r record;
begin
  select * into v from ids;
  select count(*) into v_n from policy.enforcement_capabilities c
   where c.never_restricted and (app.restricted_for(v.a, c.key) or app.restricted_for(v.x, c.key));
  perform chk('S1 every protected capability (all eight) stays available on both sides',
              v_n = 0 and (select count(*) from policy.enforcement_capabilities where never_restricted) = 8, v_n::text);
  begin perform app.report_user(v.a, v.x, 'other', 'drill: affected person reports', v.conv_ax); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('S2 the affected person can REPORT', v_err is null, coalesce(v_err, ''));
  begin perform app.report_user(v.y, v.b, 'other', 'drill: open side reports', null); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('S3 … and be reported (a report needs no interaction permission; context per CR-051 aside)',
              v_err is null or v_err ~ 'context', coalesce(v_err, ''));
  begin perform app.block_user(v.a, v.c); v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('S4 the affected person can BLOCK', v_err is null, coalesce(v_err, ''));
  begin v_case := app.support_open_case(v.a, 'technical', 'drill: help still opens'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('S5 Help & support still opens a case', v_err is null and v_case is not null, coalesce(v_err, ''));
  begin v_case := app.support_open_case(v.b, 'data_rights', 'drill: my data'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('S6 a data-rights request still opens', v_err is null and v_case is not null, coalesce(v_err, ''));
  perform chk('S7 the appeal path does not depend on release state',
              (select p.prosrc !~ '(release_state|jurisdiction_release|registration_open|jurisdiction_interaction)'
                 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                where n.nspname = 'app' and p.proname = 'restriction_appeal'));
  begin
    select * into r from app.schedule_checkin(v.a, v.plan, v.at + interval '3 hours', 30, 'Ada',
      'Sam', 'sms', '+14165550123', 'en-CA', true, false);
    v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('S8 a CHECK-IN can still be set on the confirmed date while suspended', v_err is null and r.checkin_id is not null,
              coalesce(v_err, ''));
  select * into e from app.date_plan_access(v.b, v.conv_ab);
  perform chk('S9 the date read path still answers (the plan stays visible)', e.permitted, e.reason);
end $$;

-- ====================================================================== H. history and evidence preserved
do $$
declare v record;
begin
  select * into v from ids;
  perform chk('H1 conversation history reads for BOTH participants',
              (select count(*) from app.list_messages(v.a, v.conv_ax)) = 2
              and (select count(*) from app.list_messages(v.x, v.conv_ax)) = 2);
  perform chk('H2 the connection is still listed for both (read-only, not gone)',
              exists (select 1 from app.list_connections(v.x) where counterparty_id = v.a)
              and exists (select 1 from app.list_connections(v.a) where counterparty_id = v.x));
  perform chk('H3 nothing deleted: messages, conversations, connections and date plans all still present',
              (select count(*) from app.messages where conversation_id in (v.conv_ax, v.conv_ab)) = v.msgs
              and (select count(*) from app.conversations where id in (v.conv_ax, v.conv_ab)) = v.convs
              and (select count(*) from app.connections where id in (v.conn_ax, v.conn_ab)) = v.conns
              and (select count(*) from app.date_plans where id = v.plan) = v.plans);
  perform chk('H4 the evidence filed before suspension is intact (reports only grow)',
              (select count(*) from app.user_reports where subject_id in (v.a, v.x) or reporter_id in (v.a, v.x)) >= v.reports
              and exists (select 1 from app.user_reports where reporter_id = v.x and subject_id = v.a));
end $$;

-- ====================================================================== O. reopening
do $$
declare v record; v_err text; e record; v_p uuid;
begin
  select * into v from ids;
  begin perform policy.set_release_state('CA-ON', v.orig, 'TEST-480 drill', null); v_err := null;
  exception when restrict_violation then v_err := 'refused'; end;
  perform chk('O1 reopening WITHOUT a stated reason is refused', v_err = 'refused', coalesce(v_err, 'reopened'));
  perform chk('O2 … and the jurisdiction is still closed', (select state from policy.jurisdiction_release where jurisdiction_code = 'CA-ON') = 'suspended');

  perform policy.set_release_state('CA-ON', v.orig, 'TEST-480 drill', 'TEST-480: synthetic legal reopening');
  perform chk('O3 reopened with a reason: interaction permitted again for the jurisdiction''s people',
              app.jurisdiction_interaction_permitted(v.a) and not app.restricted_for(v.a, 'connection.basic_messaging'));
  select * into e from app.conversation_send_eligibility(v.x, v.conv_ax);
  perform chk('O4 the connection can message again', e.permitted, e.reason);
  perform chk('O5 discovery restored', app.pair_discoverable(v.x, v.b));
  v_p := gen_random_uuid(); insert into auth.users (id) values (v_p);
  begin perform app.provision_user(v_p, 'CA-ON'); v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('O6 registration restored', v_err is null, coalesce(v_err, ''));
  perform chk('O7 the ended call is NOT restored', (select state from app.calls where id = v.call) = 'ended');
  perform chk('O8 the abandoned game is NOT restored', (select status from app.game_sessions where id = v.sess) = 'abandoned');
  perform chk('O9 the withdrawn invitation is NOT restored', (select status from app.game_invitations where id = v.inv) = 'withdrawn');
  perform chk('O10 the confirmed date and the history are still there',
              exists (select 1 from app.date_plans where id = v.plan and confirmed_at is not null)
              and (select count(*) from app.list_messages(v.x, v.conv_ax)) = 2);
  perform chk('O11 the reopening is audited with its reason',
              exists (select 1 from audit.events where event_type = 'release_state.changed' and subject_id = 'CA-ON'
                         and after_state ->> 'state' = v.orig::text and reason = 'TEST-480: synthetic legal reopening'));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '480_jurisdiction_kill_switch: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '480_jurisdiction_kill_switch FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: suspending a jurisdiction refuses registration, hides its people, stops every interaction for both';
  raise notice 'participants, ends/abandons/withdraws in-flight items, keeps safety, support, appeals and data rights,';
  raise notice 'preserves history and evidence, and reopening restores capability only';
end $$;

rollback;
