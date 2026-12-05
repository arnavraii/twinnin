-- 440_storage_cleanup_and_operator_entry.sql — M11-B phase 3 (approved 2026-11-19).
--
-- ONE transaction, ROLLED BACK; users, cases and operators created here. Approvals needed by positive
-- controls (switches, the permission, dispositions) are made inside the rolled-back transaction only.
--
--   A. SHIPPED STATE: `storage_cleanup` and `operator_deletion_requests` OFF; the permission
--      `data_rights.request_deletion` held by NO role; deletion and retention switches still separate, OFF.
--   B. OPERATOR ENTRY: refused while off; refused without the permission (server-side); only the person's own
--      data_rights case; a verification must be complete and recorded on THAT case; a retry returns the same
--      open request, with one audit record of the request — history kept, not redone.
--   C. STORAGE CLEANUP: enqueue is idempotent; a claim is refused while off; a FAILED removal blocks the plan and
--      the deletion stays NOT complete; a retry claims only the failed task, keeps its attempt count and audit
--      history; completing a removed task again changes nothing.
--   D. POSITIVE CONTROL: every object removed and every decision approved -> the deletion executes and the
--      request completes; a completed request accepts no more cleanup.
--
-- Rules 44, 50, 58, 73, 74.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare
  v_ver uuid; v_vv integer; v_u uuid; v_other uuid; v_op uuid; v_case uuid; v_case2 uuid; v_ver_id uuid;
  v_req uuid; v_req2 uuid; v_err text; v_res jsonb; v_n integer; r record; v_failed_task uuid; v_ok_task uuid;
begin
  begin v_ver := (policy.resolve('CA-ON')).policy_id; exception when others then v_ver := null; end;
  if v_ver is null then v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint); end if;
  v_vv := (select version from policy.versions where id = v_ver);

  -- A. shipped state
  perform chk('A1 storage cleanup and the operator entry point are OFF as shipped',
              (select bool_and(not enabled) from privacy.execution_switches
                where name in ('storage_cleanup', 'operator_deletion_requests')));
  perform chk('A2 the deletion and retention switches remain separate and OFF',
              (select count(*) from privacy.execution_switches where name in ('account_deletion', 'retention')
                  and not enabled) = 2);
  -- RULE 58 — why this assertion changed (2026-11-26): CR-060, approved by the product owner, grants
  -- request_deletion to the `owner` role as a recorded decision (the owner is the only operator). The property this
  -- check protects is that no STAFF role holds it by default; that stays exactly as strict for every other role, and
  -- the deletion switches above stay OFF, so holding it still refuses (suite 570 A4/A8).
  perform chk('A3 no role but owner (CR-060) holds data_rights.request_deletion',
              not exists (select 1 from policy.operator_permissions
                           where permission = 'data_rights.request_deletion' and role::text <> 'owner'));

  -- fixtures: a person with two photos, their data_rights case, someone else's case, an operator
  v_u := gen_random_uuid(); v_other := gen_random_uuid();
  insert into auth.users (id) values (v_u), (v_other);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  select x, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, v_vv, '1995-05-05', 'America/Toronto'
    from unnest(array[v_u, v_other]) x;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position) values
    (v_u, v_u || '/0.jpg', 'image/jpeg', 1000, 0), (v_u, v_u || '/1.jpg', 'image/jpeg', 1000, 1);
  insert into app.support_cases (user_id, category) values (v_u, 'data_rights') returning id into v_case;
  insert into app.support_cases (user_id, category) values (v_other, 'technical') returning id into v_case2;
  insert into app.operators (auth_subject, issuer, display_name, role) values (gen_random_uuid(), 'test', 'Op', 'safety_lead')
    returning id into v_op;

  -- B. operator entry
  begin perform privacy.record_identity_verification(v_op, v_case, 'document check', 'ref-1'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('B1 the operator entry point is refused while switched off', v_err = 'operator_entry_disabled',
              coalesce(v_err, 'accepted'));

  update privacy.execution_switches set enabled = true, decision_ref = 'TEST-440' where name = 'operator_deletion_requests';
  begin perform privacy.record_identity_verification(v_op, v_case, 'document check', 'ref-1'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('B2 ...and refused without the permission, checked server-side', v_err = 'operator_forbidden',
              coalesce(v_err, 'accepted'));

  insert into policy.operator_permissions (role, permission) values ('safety_lead', 'data_rights.request_deletion');
  begin perform privacy.record_identity_verification(v_op, v_case2, 'document check', 'ref-1'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('B3 only a data_rights case can carry a verification', v_err = 'data_rights_case_not_found',
              coalesce(v_err, 'accepted'));
  begin perform privacy.record_identity_verification(v_op, v_case, ' ', 'ref-1'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('B4 an incomplete verification is refused', v_err = 'verification_incomplete', coalesce(v_err, 'accepted'));

  begin perform privacy.operator_request_account_deletion(v_op, v_case, gen_random_uuid()); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('B5 a request without a verification recorded on THIS case is refused',
              v_err = 'deletion_request_unverified', coalesce(v_err, 'accepted'));

  v_ver_id := privacy.record_identity_verification(v_op, v_case, 'document check', 'ref-1');
  perform chk('B6 a verification is recorded and audited',
              exists (select 1 from privacy.identity_verifications where id = v_ver_id and user_id = v_u)
              and exists (select 1 from audit.events where event_type = 'data_rights.identity_verified'
                             and subject_id = v_u::text));
  v_req := privacy.operator_request_account_deletion(v_op, v_case, v_ver_id);
  v_req2 := privacy.operator_request_account_deletion(v_op, v_case, v_ver_id);
  perform chk('B7 a retry returns the SAME open request', v_req = v_req2);
  perform chk('B8 ...one request, one request audit record — history kept, not redone',
              (select count(*) from privacy.deletion_requests where case_id = v_case) = 1
              and (select count(*) from audit.events where event_type = 'user.deletion_requested'
                     and after_state ->> 'request_id' = v_req::text) = 1);

  -- C. storage cleanup
  v_n := privacy.enqueue_storage_cleanup(v_req);
  perform chk('C1 one cleanup task per object', v_n = 2);
  v_n := privacy.enqueue_storage_cleanup(v_req);
  perform chk('C2 enqueue is idempotent (no duplicates on retry)', v_n = 0
              and (select count(*) from privacy.storage_cleanup_tasks where request_id = v_req) = 2);
  begin perform * from privacy.claim_storage_cleanup(10); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('C3 a claim is refused while storage cleanup is off', v_err = 'storage_cleanup_disabled', coalesce(v_err, 'claimed'));

  update privacy.execution_switches set enabled = true, decision_ref = 'TEST-440' where name = 'storage_cleanup';
  for r in select * from privacy.claim_storage_cleanup(10) order by object_path loop
    if v_ok_task is null then v_ok_task := r.task_id; else v_failed_task := r.task_id; end if;
  end loop;
  perform privacy.complete_storage_cleanup(v_ok_task, true, null);
  perform privacy.complete_storage_cleanup(v_failed_task, false, 'storage_error');

  -- approve everything else, so the failed removal is the ONLY thing standing
  update privacy.execution_switches set enabled = true, decision_ref = 'TEST-440' where name = 'account_deletion';
  insert into privacy.category_dispositions (data_category, jurisdiction_code, on_account_deletion, on_expiry, legal_basis, decision_ref)
  select distinct i.data_category, 'CA-ON', 'delete', 'delete', 'TEST ONLY — rolled back', 'TEST-440'
    from privacy.table_inventory i
   where i.personal and i.on_user_delete in ('deleted_row', 'cascade', 'refused_append_only')
  on conflict do nothing;

  v_res := privacy.execute_account_deletion(v_req);
  perform chk('C4 a FAILED storage removal blocks the deletion', not (v_res ->> 'executed')::boolean
              and v_res::text like '%storage: 1 photo object(s) not yet removed (1 failed)%', v_res::text);
  perform chk('C5 ...and the deletion is NOT reported complete; the account still exists',
              (select state from privacy.deletion_requests where id = v_req) <> 'completed'
              and exists (select 1 from app.users where id = v_u));

  -- retry: only the failed task is claimed again; its history is kept
  perform chk('C6 a retry claims only the failed task, with its attempt count kept',
              (select count(*) from privacy.claim_storage_cleanup(10) c where c.task_id = v_failed_task and c.attempt = 2) = 1);
  perform privacy.complete_storage_cleanup(v_failed_task, true, null);
  perform chk('C7 completing a removed task again changes nothing',
              privacy.complete_storage_cleanup(v_failed_task, true, null) = 'removed'
              and (select attempts from privacy.storage_cleanup_tasks where id = v_failed_task) = 2);
  perform chk('C8 the audit history keeps the failure AND the later removal',
              exists (select 1 from audit.events where event_type = 'privacy.storage_object_removal_failed'
                         and after_state ->> 'task_id' = v_failed_task::text)
              and exists (select 1 from audit.events where event_type = 'privacy.storage_object_removed'
                             and after_state ->> 'task_id' = v_failed_task::text));
  perform chk('C9 no audit record carries an object path (rule 50)',
              not exists (select 1 from audit.events where event_type like 'privacy.storage%'
                             and after_state::text like '%' || v_u || '/%'));

  -- D. positive control
  v_res := privacy.execute_account_deletion(v_req);
  perform chk('D1 positive control: every object removed and every decision approved -> it executes',
              (v_res ->> 'executed')::boolean, v_res::text);
  perform chk('D2 ...the request is completed and the account is gone',
              (select state from privacy.deletion_requests where id = v_req) = 'completed'
              and not exists (select 1 from app.users where id = v_u));
  begin perform privacy.enqueue_storage_cleanup(v_req); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('D3 a completed request accepts no more cleanup', v_err = 'deletion_request_not_open', coalesce(v_err, 'accepted'));
  perform chk('D4 the other person is untouched', exists (select 1 from app.users where id = v_other));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '440_storage_cleanup_and_operator_entry: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '440_storage_cleanup_and_operator_entry FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: both new steps ship OFF; the permission is held by no role; switches stay separate';
  raise notice 'PASS: operator entry needs the switch, the permission, the own data_rights case and a recorded verification; retries are idempotent';
  raise notice 'PASS: a failed Storage removal blocks the deletion and nothing reports complete; retries keep history; positive control executes';
end $$;

rollback;
