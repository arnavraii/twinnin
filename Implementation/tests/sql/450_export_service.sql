-- 450_export_service.sql — M11-B phase 4 (approved 2026-11-19).
--
-- ONE transaction, ROLLED BACK; two synthetic people (A, B) built here with SHARED history: messages both
-- ways, likes both ways, reports both ways, a block, Keep Talking decisions, a call with a known E2EE key,
-- and a trusted contact. Approvals needed by positive controls are made inside the transaction only.
--
--   A. SHIPPED STATE: export_requests / export_execution / export_delivery OFF; lifetimes NULL;
--      data_rights.request_export held by no role. D-5: request_deletion may go to safety_lead ONLY.
--   B. COVERAGE: every personal table has an export rule; every rule names a real table and real columns.
--   C. REQUESTS: refused while off; refused without the permission; own data_rights case only; verification on
--      that case; idempotent; the self-service core refuses someone else's account.
--   D. SEPARATION: a permitted safety lead can REQUEST a deletion but nothing executes (execution has its own
--      switch and rules); no client role can call any execution function.
--   E. REDACTION / CROSS-USER ISOLATION: A's export holds A's own rows only — never B's messages, answers,
--      likes, reports or blocks about A, never B's id, never the call key or room, never the third party's
--      details; and B's export never holds A's.
--   F. BUILD LIFECYCLE: refused while off or with no lifetime; a failed or unstored build is `failed`, never
--      `ready`; a retry keeps attempts; completing again is a no-op.
--   G. DELIVERY: refused while off, without a link lifetime, or without the permission; ONE link per export;
--      an expired export cannot be delivered; expiry marks it and returns its object for removal.
--
-- Rules 44, 50, 56, 58, 66, 74, 78; CR-047.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare
  v_ver uuid; v_vv integer; v_a uuid; v_b uuid; v_conv uuid; v_conn uuid; v_sess uuid; v_op uuid; v_op2 uuid;
  v_case uuid; v_case_b uuid; v_verif uuid; v_verif_b uuid; v_req uuid; v_req2 uuid; v_reqb uuid; v_doc jsonb; v_docb jsonb;
  v_err text; v_missing text; v_badcol text; v_link record; v_n integer; v_del uuid; v_res jsonb;
begin
  begin v_ver := (policy.resolve('CA-ON')).policy_id; exception when others then v_ver := null; end;
  if v_ver is null then v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint); end if;
  v_vv := (select version from policy.versions where id = v_ver);

  -- A. shipped state
  perform chk('A1 export requests, execution and delivery are OFF as shipped',
              (select count(*) from privacy.execution_switches
                where name in ('export_requests', 'export_execution', 'export_delivery') and not enabled) = 3);
  perform chk('A2 the object and link lifetimes are undefined (D-4)',
              (select object_ttl is null and link_ttl is null from privacy.export_settings));
  perform chk('A3 no role holds data_rights.request_export or data_rights.issue_export_link (D-6: ungranted)',
              not exists (select 1 from policy.operator_permissions
                           where permission in ('data_rights.request_export', 'data_rights.issue_export_link')));
  begin insert into policy.operator_permissions (role, permission) values ('support_agent', 'data_rights.request_deletion');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('A4 D-5: request_deletion cannot be granted to any role but safety_lead', v_err like '%only be granted to safety_lead%',
              coalesce(v_err, 'granted'));

  -- B. coverage
  select string_agg(i.table_name, ', ') into v_missing from privacy.table_inventory i
   where i.personal and not exists (select 1 from privacy.export_rules r where r.table_name = i.table_name);
  perform chk('B1 every personal table has an export rule', v_missing is null, coalesce(v_missing, ''));
  select string_agg(r.table_name || '.' || c, ', ') into v_badcol
    from privacy.export_rules r, unnest(coalesce(r.columns, '{}')) c
   where not exists (select 1 from information_schema.columns k
                      where k.table_schema || '.' || k.table_name = r.table_name and k.column_name = c);
  perform chk('B2 every exported column exists', v_badcol is null, coalesce(v_badcol, ''));
  perform chk('B3 no secret column is ever exported',
              not exists (select 1 from privacy.export_rules r, unnest(coalesce(r.columns, '{}')) c
                           where c in ('e2ee_key', 'room_name', 'token', 'token_hash', 'provider_ref', 'returned_value',
                                       'internal_rationale', 'internal_note', 'evidence_ref', 'storage_path',
                                       'contact_address', 'address', 'contact_name', 'operator_id', 'applied_by')));

  -- fixtures: A and B, connected, with shared history in both directions
  v_a := gen_random_uuid(); v_b := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  select x, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, v_vv, '1995-05-05', 'America/Toronto' from unnest(array[v_a, v_b]) x;
  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id) values (v_conv, v_a), (v_conv, v_b);
  insert into app.connections (user_a, user_b, conversation_id) values (least(v_a, v_b), greatest(v_a, v_b), v_conv)
    returning id into v_conn;
  insert into app.messages (conversation_id, sender_id, body, client_token) values
    (v_conv, v_a, 'ALPHA-MESSAGE-FROM-A', gen_random_uuid()), (v_conv, v_b, 'BRAVO-MESSAGE-FROM-B', gen_random_uuid());
  insert into app.discovery_decisions (actor_id, subject_id, decision, policy_a_id, policy_a_version, policy_b_id,
                                       policy_b_version, effective_ceiling) values
    (v_a, v_b, 'like', v_ver, v_vv, v_ver, v_vv, 'icebreaker'), (v_b, v_a, 'pass', v_ver, v_vv, v_ver, v_vv, 'icebreaker');
  insert into app.game_sessions (game_type, user_lo, user_hi, reachable_ceiling, policy_a_id, policy_a_version,
                                 policy_b_id, policy_b_version)
  values ('would_you_rather', least(v_a, v_b), greatest(v_a, v_b), 'icebreaker', v_ver, v_vv, v_ver, v_vv)
  returning id into v_sess;
  insert into app.keep_talking_decisions (session_id, user_id, keep) values (v_sess, v_a, true), (v_sess, v_b, false);
  insert into app.user_reports (reporter_id, subject_id, reason, narrative) values
    (v_a, v_b, 'other', 'ALPHA-REPORT-NARRATIVE'), (v_b, v_a, 'harassment', 'BRAVO-REPORT-ABOUT-A');
  insert into app.user_blocks (blocker_id, blocked_id) values (v_b, v_a);
  insert into app.calls (connection_id, conversation_id, initiator_id, recipient_id, medium, room_name, ring_expires_at, e2ee_key)
  values (v_conn, v_conv, v_a, v_b, 'video', 'ROOM-SECRET-NAME', now() + interval '1 minute', 'E2EE-SECRET-KEY');
  insert into app.trusted_contacts (owner_id, locale, sender_name, expires_at, contact_name, channel, address)
  values (v_a, 'en-CA', 'Ada', now() + interval '1 day', 'THIRD-PARTY-NAME', 'email', 'third-party@example.invalid');
  insert into app.support_cases (user_id, category) values (v_a, 'data_rights') returning id into v_case;
  insert into app.support_cases (user_id, category) values (v_b, 'data_rights') returning id into v_case_b;
  insert into app.operators (auth_subject, issuer, display_name, role) values (gen_random_uuid(), 'test', 'Lead', 'safety_lead')
    returning id into v_op;
  insert into app.operators (auth_subject, issuer, display_name, role) values (gen_random_uuid(), 'test', 'Agent', 'support_agent')
    returning id into v_op2;

  -- C. requests
  begin perform privacy.operator_request_data_export(v_op, v_case, gen_random_uuid()); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('C1 an export request is refused while switched off', v_err = 'export_requests_disabled', coalesce(v_err, 'accepted'));
  update privacy.execution_switches set enabled = true, decision_ref = 'TEST-450' where name = 'export_requests';
  begin perform privacy.record_identity_verification(v_op, v_case, 'document check', 'ref'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('C2 ...and refused without the permission (server-side)', v_err = 'operator_forbidden', coalesce(v_err, 'accepted'));
  insert into policy.operator_permissions (role, permission) values ('safety_lead', 'data_rights.request_export');
  v_verif := privacy.record_identity_verification(v_op, v_case, 'document check', 'ref');
  v_verif_b := privacy.record_identity_verification(v_op, v_case_b, 'document check', 'ref-b');
  begin perform privacy.operator_request_data_export(v_op, v_case, v_verif_b); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('C3 a verification recorded on ANOTHER case is refused', v_err = 'export_request_unverified', coalesce(v_err, 'accepted'));
  begin perform privacy.operator_request_data_export(v_op2, v_case, v_verif); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('C4 an operator without the permission cannot request', v_err = 'operator_forbidden', coalesce(v_err, 'accepted'));
  v_req := privacy.operator_request_data_export(v_op, v_case, v_verif);
  v_req2 := privacy.operator_request_data_export(v_op, v_case, v_verif);
  perform chk('C5 a retry returns the same open request, audited once', v_req = v_req2
              and (select count(*) from audit.events where event_type = 'user.data_export_requested'
                     and after_state ->> 'request_id' = v_req::text) = 1);
  begin perform privacy.create_export_request(v_a, 'self_service', null, 'user', v_b, null); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('C6 the self-service core refuses someone else''s account', v_err = 'export_request_not_own_account',
              coalesce(v_err, 'accepted'));
  v_reqb := privacy.operator_request_data_export(v_op, v_case_b, v_verif_b);

  -- D. separation: requesting is not executing
  update privacy.execution_switches set enabled = true, decision_ref = 'TEST-450' where name = 'operator_deletion_requests';
  insert into policy.operator_permissions (role, permission) values ('safety_lead', 'data_rights.request_deletion');
  v_del := privacy.operator_request_account_deletion(v_op, v_case, v_verif);
  v_res := privacy.execute_account_deletion(v_del);
  perform chk('D1 a permitted safety lead can REQUEST a deletion, but nothing executes',
              not (v_res ->> 'executed')::boolean and v_res::text like '%execution_disabled%'
              and exists (select 1 from app.users where id = v_a));
  perform chk('D2 no client role can call any execution or build function',
              not has_function_privilege('authenticated', 'privacy.execute_account_deletion(uuid)', 'execute')
              and not has_function_privilege('authenticated', 'privacy.run_retention(text, text, boolean)', 'execute')
              and not has_function_privilege('authenticated', 'privacy.build_export_document(uuid)', 'execute')
              and not has_function_privilege('anon', 'privacy.issue_export_link(uuid, uuid)', 'execute'));

  -- F (part 1). build refused while off, then with no lifetime
  begin perform * from privacy.claim_export_build(5); v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('F1 a build is refused while execution is off', v_err = 'export_execution_disabled', coalesce(v_err, 'claimed'));
  update privacy.execution_switches set enabled = true, decision_ref = 'TEST-450' where name = 'export_execution';
  begin perform * from privacy.claim_export_build(5); v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('F2 ...and refused while the object lifetime is undefined', v_err = 'export_object_ttl_undefined',
              coalesce(v_err, 'claimed'));
  update privacy.export_settings set object_ttl = interval '7 days', link_ttl = interval '15 minutes', decision_ref = 'TEST-450';
  perform count(*) from privacy.claim_export_build(5);

  -- E. redaction and isolation
  v_doc := privacy.build_export_document(v_req);
  v_docb := privacy.build_export_document(v_reqb);
  perform chk('E1 positive control: A''s own message is in A''s export', v_doc::text like '%ALPHA-MESSAGE-FROM-A%');
  perform chk('E2 B''s message is NOT in A''s export', v_doc::text not like '%BRAVO-MESSAGE-FROM-B%');
  perform chk('E3 B''s report ABOUT A is NOT in A''s export; A''s own report is',
              v_doc::text not like '%BRAVO-REPORT-ABOUT-A%' and v_doc::text like '%ALPHA-REPORT-NARRATIVE%');
  perform chk('E4 only A''s own like/pass is exported — never B''s decision about A',
              jsonb_array_length(v_doc -> 'data' -> 'app.discovery_decisions') = 1
              and (v_doc -> 'data' -> 'app.discovery_decisions' -> 0 ->> 'decision') = 'like');
  perform chk('E5 only A''s own Keep Talking decision (rule 78)',
              jsonb_array_length(v_doc -> 'data' -> 'app.keep_talking_decisions') = 1
              and (v_doc -> 'data' -> 'app.keep_talking_decisions' -> 0 ->> 'keep')::boolean);
  perform chk('E6 B''s block of A is NOT in A''s export', jsonb_array_length(v_doc -> 'data' -> 'app.user_blocks') = 0);
  perform chk('E7 B''s id appears nowhere in A''s export', position(v_b::text in v_doc::text) = 0);
  perform chk('E8 never the call key or room name', v_doc::text not like '%E2EE-SECRET-KEY%'
              and v_doc::text not like '%ROOM-SECRET-NAME%');
  perform chk('E9 never the third party''s details', v_doc::text not like '%THIRD-PARTY-NAME%'
              and v_doc::text not like '%third-party@example.invalid%');
  perform chk('E10 isolation both ways: B''s export never holds A''s message, report or id',
              v_docb::text not like '%ALPHA-MESSAGE-FROM-A%' and v_docb::text not like '%ALPHA-REPORT-NARRATIVE%'
              and position(v_a::text in v_docb::text) = 0 and v_docb::text like '%BRAVO-MESSAGE-FROM-B%');
  perform chk('E11 excluded tables are named with their reason, not silently dropped',
              (v_doc -> 'not_included') ? 'app.report_reviews' and (v_doc -> 'not_included') ? 'audit.events');

  -- F (part 2). build outcomes
  perform chk('F3 a build reported OK but with no stored object is FAILED, never ready',
              privacy.complete_export_build(v_reqb, true, null) = 'failed');
  perform privacy.complete_export_build(v_req, false, null, null, null, 'upload_failed');
  perform chk('F4 a failed build is FAILED with its error kept',
              (select state = 'failed' and last_error_code = 'upload_failed' and attempts = 1
                 from privacy.export_requests where id = v_req));
  perform chk('F5 a retry claims it again, attempts kept',
              (select attempt from privacy.claim_export_build(5) c where c.request_id = v_req) = 2);
  -- Two statements, not one expression: Postgres does not promise to call the function before reading
  -- the row in the same expression (the first version of this check read the row first).
  v_err := privacy.complete_export_build(v_req, true, v_req || '.json', 'sha', 1234)::text;
  perform chk('F6 a stored build is READY with an expiry', v_err = 'ready'
              and (select expires_at > now() from privacy.export_requests where id = v_req));
  perform chk('F7 completing again changes nothing', privacy.complete_export_build(v_req, false, null) = 'ready');

  -- G. delivery
  begin perform * from privacy.issue_export_link(v_op, v_req); v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('G1 delivery is refused while switched off', v_err = 'export_delivery_disabled', coalesce(v_err, 'issued'));
  update privacy.execution_switches set enabled = true, decision_ref = 'TEST-450' where name = 'export_delivery';
  begin perform * from privacy.issue_export_link(v_op2, v_req); v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('G2 an operator without the permission cannot issue a link', v_err = 'operator_forbidden', coalesce(v_err, 'issued'));
  -- D-6 (0094; rule 58 — why this test changed): delivery is its OWN permission. The safety lead here holds
  -- request_export only, so issuing must be refused until issue_export_link is granted too.
  begin perform * from privacy.issue_export_link(v_op, v_req); v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('G2b D-6: holding request_export alone does NOT allow issuing a link', v_err = 'operator_forbidden',
              coalesce(v_err, 'issued'));
  begin insert into policy.operator_permissions (role, permission) values ('support_agent', 'data_rights.issue_export_link');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('G2c D-6: issue_export_link cannot be granted to any role but safety_lead',
              v_err like '%only be granted to safety_lead%', coalesce(v_err, 'granted'));
  insert into policy.operator_permissions (role, permission) values ('safety_lead', 'data_rights.issue_export_link');
  -- Ownership re-checked at issue: a verification that no longer belongs to the export's case refuses.
  update privacy.identity_verifications set case_id = v_case_b where id = v_verif;
  begin perform * from privacy.issue_export_link(v_op, v_req); v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('G2d ownership is re-checked at issue: a verification moved off the export''s case refuses',
              v_err = 'export_ownership_unverified', coalesce(v_err, 'issued'));
  update privacy.identity_verifications set case_id = v_case where id = v_verif;
  select * into v_link from privacy.issue_export_link(v_op, v_req);
  perform chk('G3 positive control: one link, with the approved lifetime',
              v_link.object_path = v_req || '.json' and v_link.link_ttl_seconds = 900
              and (select state from privacy.export_requests where id = v_req) = 'delivered');
  begin perform * from privacy.issue_export_link(v_op, v_req); v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('G4 a second link for the same export is refused (one-time)', v_err = 'export_already_delivered',
              coalesce(v_err, 'issued'));

  -- an expired export
  perform count(*) from privacy.claim_export_build(5);
  perform privacy.complete_export_build(v_reqb, true, v_reqb || '.json', 'sha', 10);
  update privacy.export_requests set expires_at = now() - interval '1 minute' where id = v_reqb;
  begin perform * from privacy.issue_export_link(v_op, v_reqb); v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('G5 an expired export cannot be delivered', v_err = 'export_expired', coalesce(v_err, 'issued'));
  update privacy.export_requests set state = 'ready', expires_at = now() - interval '1 minute' where id = v_reqb;
  select count(*) into v_n from privacy.expire_exports() e where e.request_id = v_reqb and e.object_path = v_reqb || '.json';
  perform chk('G6 expiry marks past exports and returns their objects for removal',
              v_n = 1 and (select state from privacy.export_requests where id = v_reqb) = 'expired');
  perform chk('G7 delivery is audited as user.data_exported',
              exists (select 1 from audit.events where event_type = 'user.data_exported' and subject_id = v_a::text));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '450_export_service: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '450_export_service FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: export ships disabled three ways; lifetimes undefined; D-5 designation enforced';
  raise notice 'PASS: every personal table has a rule; no secret column can leave; requests verified and idempotent';
  raise notice 'PASS: own rows only — no counterpart data, ids, secrets or third-party details; isolation both ways';
  raise notice 'PASS: failed builds never ready; one link per export; expired exports undeliverable; requesting is not executing';
end $$;

rollback;
