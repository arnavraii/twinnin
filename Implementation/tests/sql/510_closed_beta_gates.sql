-- 510_closed_beta_gates.sql — CR-058 (M11-G decision 3, 2026-11-24): evidence-based `closed_beta` gates, DISTINCT from
-- public gates.
--
--   A. WHAT EACH STATE REQUIRES is data: public needs all ten public passes (unchanged); closed_beta needs all ten
--      BETA passes (conservative seed); dev, internal and suspended need none. The mandatory legal, age, privacy,
--      retention and safety gates are in the beta set. Nothing is passed on DEV.
--   B. REFUSAL: closed_beta is refused with no evidence; narrowing to suspended never needs gates.
--   C. DISTINCT: public passes do not open closed_beta, and beta passes do not open public — each with a positive
--      control proving the state CAN be entered once its own register holds ten valid passes.
--   D. INTEGRITY of the beta register: only through the record function, an authorized approver, evidence, validity,
--      decision; expiry and approver revocation make a pass stale; revocation needs a reason; audited with its scope.
--   E. GRANTS.
--
-- Positive controls use synthetic approvers inside this rolled-back transaction only (never promoted).
-- Rules 7, 44, 45, 58, 74; CR-055, CR-058.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

create or replace function pg_temp.try_state(p_j text, p_state app.release_state)
returns text language plpgsql as $$
begin
  perform policy.set_release_state(p_j, p_state, 'TEST-510', 'TEST-510 synthetic');
  return '';
exception when others then
  return sqlerrm;
end $$;

do $$
declare v_ap uuid; v_ap1 uuid; v_err text; g integer;
begin
  -- ================================================================ A. requirements as data
  perform pg_temp.chk('A1 public requires all ten, in the PUBLIC register (unchanged)',
    (select count(*) from policy.release_state_required_gates where release_state = 'public' and evidence_scope = 'public') = 10
    and (select count(*) from policy.release_state_required_gates where release_state = 'public') = 10);
  perform pg_temp.chk('A2 closed_beta requires all ten, in the BETA register (conservative seed)',
    (select count(*) from policy.release_state_required_gates where release_state = 'closed_beta' and evidence_scope = 'closed_beta') = 10
    and (select count(*) from policy.release_state_required_gates where release_state = 'closed_beta') = 10);
  perform pg_temp.chk('A3 the mandatory legal, age, privacy, retention and safety gates are in the beta set (decision 3)',
    (select count(*) from policy.release_state_required_gates r join policy.release_gates g using (gate_number)
      where r.release_state = 'closed_beta'
        and g.gate_number in (1, 2, 3, 4, 7)) = 5);
  perform pg_temp.chk('A4 dev, internal and suspended require no gates (narrowing is never blocked)',
    not exists (select 1 from policy.release_state_required_gates where release_state in ('dev', 'internal', 'suspended')));
  perform pg_temp.chk('A5 the beta register has one row per jurisdiction x gate, and nothing is passed on DEV',
    (select count(*) from policy.beta_gate_status)
      = (select count(*) from policy.jurisdictions) * (select count(*) from policy.release_gates)
    and not exists (select 1 from policy.beta_gate_status where passed_at is not null));

  -- ================================================================ B. refusal, and narrowing
  v_err := pg_temp.try_state('CA-ON', 'closed_beta');
  perform pg_temp.chk('B1 closed_beta with no evidence is REFUSED (the measured gap is closed)',
    v_err like '%0/10 VALID readiness gates for closed_beta%', v_err);
  perform pg_temp.chk('B2 ...and the state did not move', (select state from policy.jurisdiction_release where jurisdiction_code = 'CA-ON') = 'dev');
  v_err := pg_temp.try_state('CA-ON', 'internal');
  perform pg_temp.chk('B3 a state with no requirements (internal) is entered without gates', v_err = '', v_err);
  v_err := pg_temp.try_state('CA-ON', 'suspended');
  perform pg_temp.chk('B4 the kill switch (suspended) is reachable without gates', v_err = '', v_err);
  perform policy.set_release_state('CA-ON', 'dev', 'TEST-510', 'TEST-510: synthetic reopening');

  -- ================================================================ C. distinct registers, with positive controls
  insert into policy.named_approvers (name, responsibility, gate_numbers, appointed_by, decision_ref)
  values ('Test Approver 510', 'release_gate', array[1,2,3,4,5,6,7,8,9,10]::smallint[], 'TEST-510', 'TEST-510')
  returning id into v_ap;
  insert into policy.named_approvers (name, responsibility, gate_numbers, appointed_by, decision_ref)
  values ('Test Approver 510 gate 1', 'release_gate', array[1]::smallint[], 'TEST-510', 'TEST-510')
  returning id into v_ap1;

  -- CA-ON: ten BETA passes, no public passes.
  for g in 1..10 loop
    perform policy.record_beta_gate_pass('CA-ON', g::smallint, v_ap, 'TEST-510 evidence', now() + interval '1 year', 'TEST-510');
  end loop;
  v_err := pg_temp.try_state('CA-ON', 'public');
  perform pg_temp.chk('C1 ten BETA passes do not open public', v_err like '%0/10 VALID readiness gates for public%', v_err);
  v_err := pg_temp.try_state('CA-ON', 'closed_beta');
  perform pg_temp.chk('C2 POSITIVE CONTROL: ten valid beta passes open closed_beta', v_err = ''
    and (select state from policy.jurisdiction_release where jurisdiction_code = 'CA-ON') = 'closed_beta', v_err);
  perform pg_temp.chk('C3 ...and the move is audited with the requirement it met',
    exists (select 1 from audit.events where event_type = 'release_state.changed' and subject_id = 'CA-ON'
             and after_state ->> 'state' = 'closed_beta' and (after_state ->> 'required_met')::int = 10
             and (after_state ->> 'required_gates')::int = 10));
  -- RULE 58: C4 asserted CR-057's "a closed_beta jurisdiction requires an invitation". CR-061 (product owner,
  -- 2026-11-27) REMOVED server-side invitations: the closed beta is controlled by store distribution. C4 now asserts
  -- that the invitation decision no longer exists; the closed_beta gates themselves (C1-C3) are unchanged.
  perform pg_temp.chk('C4 CR-061: no invitation decision exists any more (store distribution controls the beta)',
    to_regprocedure('policy.invitation_required(text)') is null);
  perform policy.set_release_state('CA-ON', 'dev', 'TEST-510', 'TEST-510 back');

  -- CA-NS: ten PUBLIC passes, no beta passes.
  for g in 1..10 loop
    perform policy.record_gate_pass('CA-NS', g::smallint, v_ap, 'TEST-510 evidence', now() + interval '1 year', 'TEST-510');
  end loop;
  v_err := pg_temp.try_state('CA-NS', 'closed_beta');
  perform pg_temp.chk('C5 ten PUBLIC passes do not open closed_beta', v_err like '%0/10 VALID readiness gates for closed_beta%', v_err);
  v_err := pg_temp.try_state('CA-NS', 'public');
  perform pg_temp.chk('C6 POSITIVE CONTROL: ten valid public passes still open public (unchanged behaviour)', v_err = '', v_err);
  perform policy.set_release_state('CA-NS', 'dev', 'TEST-510', 'TEST-510 back');

  -- ================================================================ D. integrity of the beta register
  begin update policy.beta_gate_status set passed_at = now(), approver_id = v_ap, evidence_ref = 'x',
          valid_until = now() + interval '1 day', decision_ref = 'x' where jurisdiction_code = 'CA-QC' and gate_number = 1;
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D1 a beta pass cannot be written directly (the shared guard)',
    v_err like 'gate passes are recorded only through%', coalesce(v_err, 'written'));
  begin perform policy.record_beta_gate_pass('CA-QC', 2::smallint, v_ap1, 'e', now() + interval '1 year', 'd');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D2 an approver appointed for gate 1 cannot record gate 2', v_err = 'gate_approver_not_authorized', coalesce(v_err, 'recorded'));
  begin perform policy.record_beta_gate_pass('CA-QC', 1::smallint, v_ap1, ' ', now() + interval '1 year', 'd');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D3 evidence is required', v_err = 'gate_evidence_required', coalesce(v_err, 'recorded'));
  begin perform policy.record_beta_gate_pass('CA-QC', 1::smallint, v_ap1, 'e', now() - interval '1 day', 'd');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D4 a future validity is required', v_err = 'gate_validity_required', coalesce(v_err, 'recorded'));
  begin perform policy.record_beta_gate_pass('CA-QC', 1::smallint, v_ap1, 'e', now() + interval '1 year', ' ');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D5 a decision reference is required', v_err = 'gate_decision_required', coalesce(v_err, 'recorded'));

  perform policy.record_beta_gate_pass('CA-QC', 1::smallint, v_ap1, 'e', now() + interval '1 year', 'd');
  perform pg_temp.chk('D6 a recorded beta pass is valid, names the approver, and is audited with scope closed_beta',
    policy.beta_gate_state('CA-QC', 1::smallint) = 'passed'
    and (select approver from policy.beta_gate_status where jurisdiction_code = 'CA-QC' and gate_number = 1) = 'Test Approver 510 gate 1'
    and exists (select 1 from audit.events where event_type = 'release_gate.passed' and subject_id = 'CA-QC'
                 and after_state ->> 'scope' = 'closed_beta'));
  perform pg_temp.chk('D7 ...and it is not a public pass', policy.gate_state('CA-QC', 1::smallint) = 'not_passed');
  update policy.named_approvers set revoked_at = now() where id = v_ap1;
  perform pg_temp.chk('D8 revoking the approver makes the beta pass STALE', policy.beta_gate_state('CA-QC', 1::smallint) = 'stale');
  update policy.named_approvers set revoked_at = null where id = v_ap1;
  perform set_config('twinnin.gate_write', 'on', true);
  update policy.beta_gate_status set passed_at = now() - interval '2 years', valid_until = now() - interval '1 day'
   where jurisdiction_code = 'CA-QC' and gate_number = 1;
  perform set_config('twinnin.gate_write', 'off', true);
  perform pg_temp.chk('D9 an expired beta pass is STALE', policy.beta_gate_state('CA-QC', 1::smallint) = 'stale');
  begin perform policy.revoke_beta_gate_pass('CA-QC', 1::smallint, ' '); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D10 revoking a beta pass needs a reason', v_err = 'gate_revocation_reason_required', coalesce(v_err, 'revoked'));
  perform policy.revoke_beta_gate_pass('CA-QC', 1::smallint, 'TEST-510');
  perform pg_temp.chk('D11 ...and with one it clears the pass', policy.beta_gate_state('CA-QC', 1::smallint) = 'not_passed');

  -- An expired pass among ten stops the entry: CA-ON still holds ten beta passes from C; expire one.
  perform set_config('twinnin.gate_write', 'on', true);
  update policy.beta_gate_status set passed_at = now() - interval '2 years', valid_until = now() - interval '1 day'
   where jurisdiction_code = 'CA-ON' and gate_number = 7;
  perform set_config('twinnin.gate_write', 'off', true);
  v_err := pg_temp.try_state('CA-ON', 'closed_beta');
  perform pg_temp.chk('D12 one stale gate among ten refuses closed_beta (9/10)', v_err like '%9/10 VALID readiness gates for closed_beta%', v_err);

  -- ================================================================ E. grants and classification
  perform pg_temp.chk('E1 no client role can read the beta register or the requirements',
    not has_table_privilege('authenticated', 'policy.beta_gate_status', 'select')
    and not has_table_privilege('anon', 'policy.beta_gate_status', 'select')
    and not has_table_privilege('authenticated', 'policy.release_state_required_gates', 'select'));
  perform pg_temp.chk('E2 no client role can execute the new functions',
    not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'policy'
                   and p.proname in ('record_beta_gate_pass', 'revoke_beta_gate_pass', 'beta_gate_state', 'pass_state',
                                     'required_gate_status', 'set_release_state')
                   and (has_function_privilege('authenticated', p.oid, 'execute')
                        or has_function_privilege('anon', p.oid, 'execute'))));
  perform pg_temp.chk('E3 the beta register is classified as operator personal data and never exported',
    exists (select 1 from privacy.table_inventory where table_name = 'policy.beta_gate_status' and personal and subject = 'operator')
    and exists (select 1 from privacy.export_rules where table_name = 'policy.beta_gate_status' and mode = 'excluded'));
end $$;

-- ------------------------------------------------------------------ report (failures sort last, for the runner excerpt)
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '510_closed_beta_gates: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '510_closed_beta_gates FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: closed_beta needs its own valid evidence; public unchanged; narrowing never blocked';
end $$;

rollback;
