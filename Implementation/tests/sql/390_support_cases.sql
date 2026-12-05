-- 390_support_cases.sql — M10-D. Support cases, privacy-safe diagnostics, safety escalation.
--
-- WHAT THIS SUITE DEFENDS:
--
--   A. HELP IS NEVER GATED: a person who is NOT interactive (no age decision yet) opens a case
--      exactly like one who is; `account.support` is a protected capability no entitlement can
--      take. Abuse limits hold. A safety case is urgent from the start.
--   B. A CASE IS THE PERSON'S OWN: someone else's case is indistinguishable from none; the
--      person never sees an internal note or an operator's name.
--   C. OPERATOR PERMISSIONS: support agents and safety leads handle cases; moderators and
--      product leads cannot read them; only a safety lead acts on an escalated case.
--   D. THE LIFECYCLE IS A STATE MACHINE: listed edges only; escalation needs a reason; a
--      resolution is required to resolve; the person's reply reopens.
--   E. DIAGNOSTICS ARE STATES AND COUNTS: a fixed key set, no birth date, email, token,
--      location or counterparty; reading them is audited with the case as purpose.
--   F. NOTHING FROM A CASE REACHES THE AUDIT LEDGER AS TEXT; not client surface.
--
-- Rules 6, 44, 50, 55 (state machine shape), 57, 63, 64; M1 AC-13; CR-047 row 14.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_a uuid; v_b uuid; v_inert uuid; v_agent uuid; v_lead uuid; v_mod uuid; v_prod uuid;
        i integer;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 990, now() - interval '1 day', now() - interval '1 day', 'support-test')
  returning id into v_ver;
  v_a := gen_random_uuid(); v_b := gen_random_uuid(); v_inert := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b), (v_inert);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version,
                         declared_birth_date, timezone)
  values (v_a, 'CA-QC', 'fr-CA', 'eligible', now(), v_ver, 990, '1993-07-14', 'America/Toronto'),
         (v_b, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 990, '1994-02-02', 'America/Toronto');
  -- NOT interactive: no age decision yet (rule 63).
  insert into app.users (id, jurisdiction_code, locale, declared_birth_date, timezone)
  values (v_inert, 'CA-ON', 'en-CA', '1992-03-03', 'America/Toronto');

  for i in 1 .. 4 loop insert into auth.users (id) values (gen_random_uuid()); end loop;
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Agent Smith', 'support_agent' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_agent;
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Lead', 'safety_lead' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_lead;
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Mod', 'moderator' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_mod;
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Prod', 'product_lead' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_prod;

  create temporary table ids(a uuid, b uuid, inert uuid, agent uuid, lead uuid, md uuid, prod uuid,
                             c1 uuid, c_safe uuid, c_inert uuid) on commit drop;
  insert into ids (a, b, inert, agent, lead, md, prod) values (v_a, v_b, v_inert, v_agent, v_lead, v_mod, v_prod);
end $$;

-- ====================================================================== A. never gated
do $$
declare v record; v_err text; v_c uuid; i integer;
begin
  select * into v from ids;
  v_c := app.support_open_case(v.a, 'account_access', 'Je ne peux plus me connecter. SECRET-BODY-1');
  update ids set c1 = v_c;
  perform chk('A1 POSITIVE CONTROL — a person opens a case', v_c is not null);
  perform chk('A2 a person who is NOT interactive opens a case the same way (help is never gated)',
              not app.is_interactive(v.inert)
              and (select app.support_open_case(v.inert, 'technical', 'App will not load')) is not null);
  update ids set c_inert = (select id from app.support_cases where user_id = v.inert);
  v_c := app.support_open_case(v.b, 'safety', 'Someone I met is threatening me. SECRET-BODY-2');
  update ids set c_safe = v_c;
  perform chk('A3 a SAFETY case is urgent from the moment it opens',
              (select urgent from app.support_cases where id = v_c));
  perform chk('A4 account.support is a PROTECTED capability',
              (select never_gated from policy.capabilities where key = 'account.support')
              and (select allowed from app.capability_allowed(v.inert, 'account.support')));
  begin
    insert into policy.entitlements (key, description) values ('test_ent', 'x');
    insert into policy.entitlement_capabilities values ('test_ent', 'account.support');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('A5 no entitlement can ever gate help', v_err = 'refused', v_err);

  begin
    perform app.support_open_case(v.a, 'other', '   ');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('A6 an empty request is refused', v_err = 'body_invalid', v_err);
  perform app.support_open_case(v.a, 'other', 'two');
  perform app.support_open_case(v.a, 'other', 'three');
  begin
    perform app.support_open_case(v.a, 'other', 'four');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('A7 the open-case limit holds (3, policy row)', v_err = 'too_many_open_cases', v_err);
end $$;

-- ====================================================================== B. ownership
do $$
declare v record; v_err text;
begin
  select * into v from ids;
  begin
    perform * from app.support_my_case(v.b, v.c1);
    v_err := 'none';
  exception when no_data_found then v_err := 'not_found';
  end;
  perform chk('B1 someone else''s case is indistinguishable from no case', v_err = 'not_found', v_err);
  perform chk('B2 POSITIVE CONTROL — the owner reads their own thread',
              (select count(*) from app.support_my_case(v.a, v.c1)) = 1);
  perform chk('B3 my_cases lists only the person''s own cases',
              (select count(*) from app.support_my_cases(v.a)) = 3
              and not exists (select 1 from app.support_my_cases(v.a) where case_id = v.c_safe));
end $$;

-- ====================================================================== C. permissions
do $$
declare v record; v_err text;
begin
  select * into v from ids;
  foreach v_err in array array['md', 'prod'] loop
    begin
      perform * from app.support_queue(case v_err when 'md' then v.md else v.prod end);
      perform chk('C1 cannot read support: ' || v_err, false, 'served');
    exception when insufficient_privilege then
      perform chk('C1 cannot read support: ' || v_err, true);
    end;
  end loop;
  perform chk('C2 POSITIVE CONTROL — a support agent reads the queue, urgent first',
              (select case_id from app.support_queue(v.agent) limit 1) = v.c_safe);
  perform chk('C3 the queue carries NO message body',
              not exists (select 1 from information_schema.routines r
                           join information_schema.parameters p on p.specific_name = r.specific_name
                          where r.routine_schema = 'app' and r.routine_name = 'support_queue'
                            and p.parameter_mode = 'OUT' and p.parameter_name in ('body', 'message', 'messages')));
  perform chk('C4 an overdue first response is computed from the policy target, not a constant',
              (select first_response_due from app.support_queue(v.agent) q where q.case_id = v.c_safe)
              = (select created_at + interval '4 hours' from app.support_cases where id = v.c_safe));
end $$;

-- ====================================================================== D. lifecycle
do $$
declare v record; v_err text;
begin
  select * into v from ids;
  perform app.support_take(v.agent, v.c1);
  perform app.support_operator_message(v.agent, v.c1, 'Pouvez-vous confirmer votre appareil ?', false, true);
  perform app.support_operator_message(v.agent, v.c1, 'internal: likely password reset loop', true);
  perform chk('D1 a reply that asks for something moves the case to waiting_on_user, first response stamped',
              (select status = 'waiting_on_user' and first_response_at is not null from app.support_cases where id = v.c1));
  perform chk('D2 the person sees the reply as FROM SUPPORT, never an internal note, never a name',
              (select count(*) from app.support_my_case(v.a, v.c1)) = 2
              and not exists (select 1 from app.support_my_case(v.a, v.c1) m where m.body like 'internal:%')
              and (select status from app.support_my_case(v.a, v.c1) limit 1) = 'needs_reply');
  perform app.support_user_reply(v.a, v.c1, 'Android, merci');
  perform chk('D3 the person''s reply reopens it', (select status from app.support_cases where id = v.c1) = 'open');

  begin
    perform app.support_resolve(v.agent, v.c1, null);
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('D4 resolving needs a resolution', v_err = 'resolution_required', v_err);
  perform app.support_resolve(v.agent, v.c1, 'fixed');
  begin
    perform app.support_operator_message(v.agent, v.c1, 'more', false, false);
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('D5 no reply on a resolved case (a person''s reply reopens it first)', v_err = 'case_resolved', v_err);
  perform app.support_user_reply(v.a, v.c1, 'Encore un souci');
  perform chk('D6 a reply to a resolved case reopens it, and the resolution is cleared',
              (select status = 'open' and resolution is null from app.support_cases where id = v.c1));

  -- The first draft accepted "no error" here: a same-status move was a silent no-op, which
  -- would also have audited a de-escalation that never happened. Same-status moves are now
  -- refused like any unlisted edge, and both are asserted.
  begin
    perform app.support_deescalate(v.lead, v.c1, 'x');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := split_part(sqlerrm, ':', 1);
  end;
  perform chk('D7 de-escalating a case that is not escalated is refused', v_err = 'support_transition', v_err);
  perform app.support_resolve(v.agent, v.c_inert, 'answered');
  begin
    perform app.support_escalate(v.agent, v.c_inert, 'x');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := split_part(sqlerrm, ':', 1);
  end;
  perform chk('D7b an edge not in the table is refused (resolved -> escalated)', v_err = 'support_transition', v_err);
  perform chk('D7c and neither refusal left an audit row',
              not exists (select 1 from audit.events where event_type in ('support.case_deescalated', 'support.case_escalated')
                            and subject_id in (v.c1::text, v.c_inert::text)));

  begin
    perform app.support_escalate(v.agent, v.c_safe, '');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('D8 escalation needs a reason', v_err = 'reason_required', v_err);
  perform app.support_escalate(v.agent, v.c_safe, 'threat of harm described');
  begin
    perform app.support_operator_message(v.agent, v.c_safe, 'hello', false, false);
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('D9 an AGENT cannot act on an escalated case', v_err = 'refused', v_err);
  perform app.support_operator_message(v.lead, v.c_safe,
    'If you are in danger now, contact emergency services. Here are resources for Ontario.', false, false);
  perform app.support_resolve(v.lead, v.c_safe, 'routed_to_safety_resources');
  perform chk('D10 POSITIVE CONTROL — a safety lead replies to and resolves the escalated case',
              (select status from app.support_cases where id = v.c_safe) = 'resolved');
  perform chk('D11 the escalation is AUDITED with its reason, as the operator',
              exists (select 1 from audit.events where event_type = 'support.case_escalated'
                        and subject_id = v.c_safe::text and actor_type = 'operator'
                        and reason = 'threat of harm described'));
end $$;

-- ====================================================================== E. diagnostics
do $$
declare v record; v_err text; d jsonb;
begin
  select * into v from ids;
  begin
    perform app.support_diagnostics(v.md, v.c1);
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('E1 a moderator cannot read diagnostics', v_err = 'refused', v_err);
  d := app.support_diagnostics(v.agent, v.c1);
  perform chk('E2 POSITIVE CONTROL — the agent gets the fixed key set and nothing else',
              (select array_agg(k order by k) from jsonb_object_keys(d) k)
              = array['account_created_on', 'active_connections', 'age_eligibility', 'deletion_requested',
                      'discoverable', 'entitlements', 'has_location', 'interactive', 'jurisdiction_code',
                      'last_active_on', 'locale', 'notifications', 'open_support_cases', 'profile', 'timezone'],
              (select string_agg(k, ',') from jsonb_object_keys(d) k));
  perform chk('E3 no birth date, age, email, token or coordinate anywhere in it',
              d::text !~ '1993-07-14'
              and d::text !~* '(birth|"age"|email|token|latitude|longitude|cell)');
  perform chk('E4 the eligibility STATE is there (why can''t I …?) — not the evidence',
              d ->> 'age_eligibility' = 'eligible' and (d ->> 'interactive')::boolean);
  perform chk('E5 reading diagnostics is AUDITED with the case as purpose',
              exists (select 1 from audit.events where event_type = 'support.diagnostics_viewed'
                        and subject_id = v.c1::text and reason = 'support case ' || v.c1::text));
  perform app.support_case(v.agent, v.c1);
  perform chk('E7 the case shows the requester''s OWN jurisdiction''s safety resources (policy data)',
              (select count(*) from app.support_case_resources(v.agent, v.c_safe)) > 0
              and (select bool_and(status = 'cited_unverified') from app.support_case_resources(v.agent, v.c_safe)));
  perform chk('E6 reading a case is audited',
              exists (select 1 from audit.events where event_type = 'support.case_viewed' and subject_id = v.c1::text));
end $$;

-- ====================================================================== G. CR-048 support.reply
do $$
declare v record; v_c uuid; n0 integer; n integer; r app.notifications;
begin
  select * into v from ids;
  v_c := app.support_open_case(v.b, 'technical', 'Push never arrives SECRET-BODY-3');
  select count(*) into n0 from app.notifications where recipient_id = v.b and class = 'support.reply';
  perform app.support_operator_message(v.agent, v_c, 'internal: check FCM', true);
  perform app.support_escalate(v.agent, v_c, 'test');
  perform app.support_deescalate(v.lead, v_c, 'test');
  select count(*) into n from app.notifications where recipient_id = v.b and class = 'support.reply';
  perform chk('G1 a note, an escalation and a de-escalation notify NOTHING', n = n0, n0 || '->' || n);
  perform app.support_operator_message(v.lead, v_c, 'Fixed on our side SECRET-BODY-4', false, false);
  select * into r from app.notifications where recipient_id = v.b and class = 'support.reply'
   order by created_at desc limit 1;
  perform chk('G2 POSITIVE CONTROL — a reply enqueues ONE support.reply for the requester',
              (select count(*) from app.notifications where recipient_id = v.b and class = 'support.reply') = n0 + 1);
  perform chk('G3 it names no actor, conversation or connection — the payload is the class alone',
              r.actor_id is null and r.conversation_id is null and r.connection_id is null);
  perform chk('G4 the templates carry no case text, category, status or placeholder',
              not exists (select 1 from app.notification_templates
                           where class = 'support.reply'
                             and (title || coalesce(body, '')) ~* '(\{|escalat|safety|categor|SECRET)'));
  perform chk('G5 the notification row holds no body text anywhere',
              to_jsonb(r)::text !~ 'SECRET-BODY');
end $$;

-- ====================================================================== F. ledger and surface
do $$
begin
  perform chk('F1 no audit row carries any case text',
              not exists (select 1 from audit.events
                           where coalesce(after_state::text, '') ~ 'SECRET-BODY|internal:|Android'
                              or coalesce(before_state::text, '') ~ 'SECRET-BODY|internal:|Android'
                              or coalesce(reason, '') ~ 'SECRET-BODY|internal:|Android'));
  perform chk('F2 no client role reads cases or messages',
              not has_table_privilege('authenticated', 'app.support_cases', 'select')
              and not has_table_privilege('authenticated', 'app.support_messages', 'select'));
  perform chk('F3 no client role calls a support function directly',
              not has_function_privilege('authenticated', 'app.support_open_case(uuid, app.support_category, text)', 'execute')
              and not has_function_privilege('authenticated', 'app.support_queue(uuid, boolean)', 'execute')
              and not has_function_privilege('authenticated', 'app.support_diagnostics(uuid, uuid)', 'execute')
              and not has_function_privilege('anon', 'app.support_my_case(uuid, uuid)', 'execute'));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '390_support_cases: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '390_support_cases FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: help is never gated — inert accounts open cases; no entitlement can take it';
  raise notice 'PASS: a case is the person''s own; no internal note or operator name reaches them';
  raise notice 'PASS: support agents and safety leads only; escalated cases are safety-lead only';
  raise notice 'PASS: the lifecycle is a state machine with reasons and resolutions';
  raise notice 'PASS: diagnostics are a fixed set of states and counts, audited with purpose';
  raise notice 'PASS: no case text in the ledger; not client surface';
end $$;

rollback;
