-- 460_jurisdiction_readiness.sql — M11-C engineering (C-E1, C-E2, C-E3), approved 2026-11-20.
--
-- ONE transaction, ROLLED BACK. Approvers appointed and approvals recorded here exist only inside it; nothing is
-- passed, released or verified for real. Ontario (CA-ON) and Québec (CA-QC) are CANDIDATES.
--
--   A. READINESS (C-E1): ten gates each, none passed as shipped; the fixture, missing-policy, Law 25, crisis-resource,
--      9-8-8 French-name, drinking-age and retention facts are reported from live data; no approver exists.
--   B. GATE INTEGRITY (C-E2): a pass cannot be forged by a direct write, nor recorded by an unknown, revoked or
--      unauthorized approver, nor without evidence or a future validity; a pass goes STALE when it expires, its approver
--      is revoked, or a newer policy version is published; `public` needs ten VALID gates — positive control included.
--      Provenance: an authoritative version needs an authority reference.
--   C. VERIFICATION (C-E3): a crisis resource or drinking age is verified only by a named, authorized reviewer from an
--      authoritative source with dates — as a NEW version/row, the fixture kept — and refused otherwise.
--
-- Rules 7, 44, 45, 58, 62, 74; M0 C10.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

create or replace function pg_temp.deps(p_j text, p_g smallint) returns text language sql as $$
  select coalesce(array_to_string(r.dependencies, ' | '), '') from policy.jurisdiction_readiness(p_j) r where r.gate_number = p_g
$$;

do $$
declare
  v_err text; v_ap uuid; v_ap2 uuid; v_ap_all uuid; v_vr uuid; v_dv uuid; v_n integer; v_new integer; g smallint;
  v_old_drink uuid;
begin
  -- a CA-ON fixture policy where none exists (clean CI database); hosted DEV already has one
  if not exists (select 1 from policy.versions where jurisdiction_code = 'CA-ON') then
    perform fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  end if;
  if exists (select 1 from policy.versions where jurisdiction_code = 'CA-QC') then
    raise exception 'this suite assumes CA-QC has no policy version (it is a finding, not a fixture)';
  end if;

  -- A. readiness
  perform chk('A1 ten gates each for CA-ON and CA-QC',
              (select count(*) from policy.jurisdiction_readiness('CA-ON')) = 10
              and (select count(*) from policy.jurisdiction_readiness('CA-QC')) = 10);
  perform chk('A2 as shipped, no gate is passed for either',
              not exists (select 1 from policy.jurisdiction_readiness('CA-ON') where state <> 'not_passed')
              and not exists (select 1 from policy.jurisdiction_readiness('CA-QC') where state <> 'not_passed'));
  perform chk('A3 CA-ON''s policy is reported as a DEV FIXTURE', pg_temp.deps('CA-ON', 2::smallint) like '%DEV FIXTURE%');
  perform chk('A4 CA-QC reports NO policy in force', pg_temp.deps('CA-QC', 2::smallint) like '%No policy version in force for CA-QC%');
  perform chk('A5 the Law 25 PIA is a CA-QC dependency, and not an Ontario one (data, not code)',
              pg_temp.deps('CA-QC', 3::smallint) like '%Law 25%' and pg_temp.deps('CA-ON', 3::smallint) not like '%Law 25%');
  perform chk('A6 crisis resources: unverified, none province-specific, the 9-8-8 French name missing',
              pg_temp.deps('CA-ON', 7::smallint) like '%cited_unverified%'
              and pg_temp.deps('CA-ON', 7::smallint) like '%No CA-ON-specific crisis resource%'
              and pg_temp.deps('CA-QC', 7::smallint) like '%9-8-8%');
  perform chk('A7 drinking age reported as a DEV FIXTURE', pg_temp.deps('CA-ON', 1::smallint) like '%Drinking age for CA-ON is a DEV FIXTURE%');
  -- The report states the LIVE count (a clean CI fixture seeds two rows; hosted DEV has none): it must match.
  select count(*) into v_n from policy.retention rt
   where rt.version_id = (select v.id from policy.versions v where v.jurisdiction_code = 'CA-ON' and v.published_at is not null
                            and v.effective_from <= now() and (v.effective_to is null or v.effective_to > now())
                          order by v.version desc limit 1)
     and rt.retention_period is not null;
  perform chk('A8 retention: the report states the live count of the 28 categories with a period',
              pg_temp.deps('CA-ON', 4::smallint) like '%' || v_n || ' of 28 retention categories%');
  perform chk('A9 no named approver or verifier exists as shipped', not exists (select 1 from policy.named_approvers));

  -- B. gate integrity
  begin update policy.jurisdiction_gate_status set passed_at = now(), approver = 'Forged', evidence_ref = 'x',
          valid_until = now() + interval '1 year', approver_id = gen_random_uuid()
         where jurisdiction_code = 'CA-ON' and gate_number = 1;
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('B1 a pass cannot be FORGED by a direct write', v_err like '%only through policy.record_gate_pass%', coalesce(v_err, 'written'));
  begin perform policy.record_gate_pass('CA-ON', 1::smallint, gen_random_uuid(), 'evidence', now() + interval '1 year', 'D');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('B2 an unknown approver is refused', v_err = 'gate_approver_not_authorized', coalesce(v_err, 'recorded'));

  insert into policy.named_approvers (name, responsibility, gate_numbers, appointed_by, decision_ref)
       values ('Test Approver', 'release_gate', array[1]::smallint[], 'TEST-460', 'TEST-460') returning id into v_ap;
  insert into policy.named_approvers (name, responsibility, appointed_by, decision_ref)
       values ('Test Verifier', 'safety_resource_verification', 'TEST-460', 'TEST-460') returning id into v_vr;
  begin perform policy.record_gate_pass('CA-ON', 2::smallint, v_ap, 'evidence', now() + interval '1 year', 'D');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('B3 an approver not authorized for THIS gate is refused', v_err = 'gate_approver_not_authorized', coalesce(v_err, 'recorded'));
  begin perform policy.record_gate_pass('CA-ON', 1::smallint, v_vr, 'evidence', now() + interval '1 year', 'D');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('B4 a person appointed for something else cannot approve a gate', v_err = 'gate_approver_not_authorized', coalesce(v_err, 'recorded'));
  begin perform policy.record_gate_pass('CA-ON', 1::smallint, v_ap, ' ', now() + interval '1 year', 'D');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('B5 a pass without evidence is refused', v_err = 'gate_evidence_required', coalesce(v_err, 'recorded'));
  begin perform policy.record_gate_pass('CA-ON', 1::smallint, v_ap, 'evidence', now() - interval '1 day', 'D');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('B6 a pass that is already expired is refused', v_err = 'gate_validity_required', coalesce(v_err, 'recorded'));

  perform policy.record_gate_pass('CA-ON', 1::smallint, v_ap, 'counsel memo TEST', now() + interval '1 year', 'TEST-460');
  perform chk('B7 positive control: a named, authorized approver with evidence records a pass',
              policy.gate_state('CA-ON', 1::smallint) = 'passed'
              and (select approver from policy.jurisdiction_gate_status where jurisdiction_code = 'CA-ON' and gate_number = 1) = 'Test Approver'
              and exists (select 1 from audit.events where event_type = 'release_gate.passed' and subject_id = 'CA-ON'));
  update policy.named_approvers set revoked_at = now() where id = v_ap;
  perform chk('B8 STALE when the approver is revoked', policy.gate_state('CA-ON', 1::smallint) = 'stale');
  update policy.named_approvers set revoked_at = null where id = v_ap;

  perform set_config('twinnin.gate_write', 'on', true);   -- emulate an OLD pass (test-only)
  update policy.jurisdiction_gate_status set passed_at = now() - interval '2 years', valid_until = now() - interval '1 year'
   where jurisdiction_code = 'CA-ON' and gate_number = 1;
  perform set_config('twinnin.gate_write', 'off', true);
  perform chk('B9 STALE when it has expired', policy.gate_state('CA-ON', 1::smallint) = 'stale');

  perform policy.record_gate_pass('CA-ON', 1::smallint, v_ap, 'counsel memo TEST', now() + interval '1 year', 'TEST-460');
  -- Bounded (effective_to), because only one open-ended version may be in force per jurisdiction.
  insert into policy.versions (jurisdiction_code, version, effective_from, effective_to, published_at, published_by)
       values ('CA-ON', (select max(version) + 1 from policy.versions where jurisdiction_code = 'CA-ON'),
               now() + interval '1 day', now() + interval '2 days', now() + interval '1 second', 'TEST-460');
  perform chk('B10 STALE when a newer policy version is published after the pass', policy.gate_state('CA-ON', 1::smallint) = 'stale');
  delete from policy.versions where published_by = 'TEST-460';

  begin perform policy.set_release_state('CA-ON', 'public', 'TEST'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('B11 public is refused without ten VALID gates', v_err like '%VALID readiness gates%', coalesce(v_err, 'released'));
  insert into policy.named_approvers (name, responsibility, gate_numbers, appointed_by, decision_ref)
       values ('Test All-Gates', 'release_gate', array[1,2,3,4,5,6,7,8,9,10]::smallint[], 'TEST-460', 'TEST-460')
       returning id into v_ap_all;
  for g in 1..10 loop
    perform policy.record_gate_pass('CA-ON', g::smallint, v_ap_all, 'evidence TEST', now() + interval '1 year', 'TEST-460');
  end loop;
  perform chk('B12 positive control: ten valid gates allow public (inside the rolled-back test only)',
              policy.set_release_state('CA-ON', 'public', 'TEST') = 'public');
  perform policy.set_release_state('CA-ON', 'dev', 'TEST');
  update policy.named_approvers set revoked_at = now() where id = v_ap_all;
  begin perform policy.set_release_state('CA-ON', 'public', 'TEST'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('B13 ...and once their approver is revoked, public is refused again', v_err like '%VALID readiness gates%',
              coalesce(v_err, 'released'));
  begin insert into policy.versions (jurisdiction_code, version, effective_from, published_by, provenance)
          values ('CA-QC', 1, now(), 'TEST', 'authoritative'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('B14 an AUTHORITATIVE policy version needs an authority reference', v_err like '%versions_authoritative_has_ref%',
              coalesce(v_err, 'inserted'));
  perform chk('B15 every existing policy version is a DEV FIXTURE', not exists (select 1 from policy.versions where provenance <> 'dev_fixture'));

  -- C. verification workflows
  begin perform policy.verify_safety_resource('ca-988', gen_random_uuid(), 'https://988.ca/fr', current_date, current_date,
                                              current_date + 180, 'D');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('C1 no verifier, no verification', v_err = 'verifier_not_authorized', coalesce(v_err, 'verified'));
  begin perform policy.verify_safety_resource('ca-988', v_ap, 'https://988.ca/fr', current_date, current_date, current_date + 180, 'D');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('C2 a gate approver cannot verify a crisis resource', v_err = 'verifier_not_authorized', coalesce(v_err, 'verified'));
  begin perform policy.verify_safety_resource('ca-988', v_vr, 'http://988.ca/fr', current_date, current_date, current_date + 180, 'D');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('C3 a non-https source is refused', v_err = 'verification_source_required', coalesce(v_err, 'verified'));
  begin perform policy.verify_safety_resource('ca-988', v_vr, 'https://988.ca/fr', current_date + 1, current_date, current_date + 180, 'D');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('C4 a source checked in the future is refused', v_err = 'verification_check_date_invalid', coalesce(v_err, 'verified'));
  select count(*) into v_n from policy.safety_resources where resource_key = 'ca-988';
  v_new := policy.verify_safety_resource('ca-988', v_vr, 'https://988.ca/fr', current_date, current_date, current_date + 180,
                                         'TEST-460', 'TEST FRENCH NAME');
  perform chk('C5 positive control: a NEW verified version by the named reviewer; the earlier version is kept',
              (select status = 'verified' and verified_by = 'Test Verifier' and name_fr = 'TEST FRENCH NAME'
                 from policy.safety_resources where resource_key = 'ca-988' and version = v_new)
              and (select count(*) from policy.safety_resources where resource_key = 'ca-988') = v_n + 1);

  begin perform policy.verify_drinking_age('CA-ON', v_vr, 19::smallint, 'statute', now(), current_date, 'D');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('C6 a crisis-resource verifier cannot verify a drinking age', v_err = 'verifier_not_authorized', coalesce(v_err, 'verified'));
  insert into policy.named_approvers (name, responsibility, appointed_by, decision_ref)
       values ('Test Statute Reviewer', 'drinking_age_verification', 'TEST-460', 'TEST-460') returning id into v_dv;
  begin perform policy.verify_drinking_age('CA-ON', v_dv, 19::smallint, ' ', now(), current_date, 'D');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('C7 no authoritative source, no verification', v_err = 'verification_incomplete', coalesce(v_err, 'verified'));
  select id into v_old_drink from policy.drinking_age where jurisdiction_code = 'CA-ON' and valid_to is null;
  perform policy.verify_drinking_age('CA-ON', v_dv, 19::smallint, 'TEST statute reference', now(), current_date, 'TEST-460');
  perform chk('C8 positive control: the fixture row is CLOSED (kept), a verified row is live',
              (select valid_to is not null from policy.drinking_age where id = v_old_drink)
              and (select provenance::text = 'verified' and checked_by = 'Test Statute Reviewer'
                     from policy.drinking_age where jurisdiction_code = 'CA-ON' and valid_to is null)
              and not exists (select 1 from policy.drinking_age_verified() where jurisdiction_code = 'CA-ON'));
  perform chk('C9 verifications are audited',
              (select count(*) from audit.events where event_type = 'policy.row_changed'
                 and subject_type in ('safety_resource', 'drinking_age')) >= 2);
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '460_jurisdiction_readiness: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '460_jurisdiction_readiness FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: readiness reports all ten gates and the live open facts for CA-ON and CA-QC; nothing passed';
  raise notice 'PASS: a gate cannot be missing, forged, unauthorized or stale and still count; public needs ten valid gates';
  raise notice 'PASS: verification only by a named, authorized reviewer from an authoritative source, as a new version';
end $$;

rollback;
