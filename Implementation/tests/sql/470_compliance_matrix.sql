-- 470_compliance_matrix.sql — M11-C C-E4 (approved 2026-11-20).
--
-- ONE transaction, ROLLED BACK. The positive control builds a SYNTHETIC authoritative Ontario inside it — a
-- synthetic authority reference, synthetic appointments, synthetic evidence — which never persists and is never a
-- real approval. Ontario first, Québec second: candidates only.
--
--   A. AS SHIPPED, FAIL CLOSED: neither province is compliant. Ontario's policy is `fixture_only`, never a pass;
--      Québec's missing policy, the unverified crisis resources, the missing 9-8-8 French name, the incomplete
--      retention periods and the ten unpassed gates are each BLOCKED.
--   B. POSITIVE CONTROL: with authoritative policy, verified resources and drinking age, every retention period,
--      required locales and ten valid gates — all synthetic and transaction-scoped — Ontario is compliant.
--   C. REGRESSIONS: an EXPIRED, a REVOKED and a SUPERSEDED approval each make it non-compliant again; so do a missing
--      retention period and a resource whose verification is superseded by an unverified version.
--
-- Rules 7, 9, 45, 52, 58, 62, 74; M0 C4, C10, C16.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

create or replace function pg_temp.st(p_j text, p_area text, p_check text) returns text language sql as $$
  select m.status from policy.compliance_matrix(p_j) m where m.area = p_area and m.check_name = p_check
$$;

do $$
declare
  v_fix uuid; v_auth uuid; v_ap uuid; v_vr uuid; v_dv uuid; g integer; v_err text; r record; v_bad text;
begin
  if not exists (select 1 from policy.versions where jurisdiction_code = 'CA-ON') then
    perform fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  end if;

  -- A. as shipped
  perform chk('A1 as shipped neither candidate is compliant', not policy.is_compliant('CA-ON') and not policy.is_compliant('CA-QC'));
  perform chk('A2 Ontario''s policy is FIXTURE_ONLY — never a pass', pg_temp.st('CA-ON', 'policy', 'authoritative') = 'fixture_only');
  perform chk('A3 no check rests on a fixture and passes',
              not exists (select 1 from policy.compliance_matrix('CA-ON') m
                           where m.area in ('age_eligibility', 'language', 'retention') and m.status = 'pass'));
  perform chk('A4 Québec''s missing policy is BLOCKING (policy, age floor, non-biometric path, language)',
              pg_temp.st('CA-QC', 'policy', 'version_in_force') = 'blocked'
              and pg_temp.st('CA-QC', 'age_eligibility', 'age_floor') = 'blocked'
              and pg_temp.st('CA-QC', 'age_eligibility', 'non_biometric_path') = 'blocked'
              and pg_temp.st('CA-QC', 'language', 'required_locales_defined') = 'blocked');
  perform chk('A5 the missing 9-8-8 French name is BLOCKING', pg_temp.st('CA-ON', 'safety_resources', 'french_names') = 'blocked'
              and pg_temp.st('CA-QC', 'safety_resources', 'french_names') = 'blocked');
  perform chk('A6 unverified crisis resources are BLOCKING', pg_temp.st('CA-ON', 'safety_resources', 'all_sources_verified') = 'blocked');
  perform chk('A7 incomplete retention is BLOCKING', pg_temp.st('CA-ON', 'retention', 'all_categories_have_period') = 'blocked');
  perform chk('A8 fixture drinking ages are never a pass', pg_temp.st('CA-ON', 'drinking_age', 'verified_statute') = 'fixture_only'
              and pg_temp.st('CA-QC', 'drinking_age', 'verified_statute') = 'fixture_only');
  perform chk('A9 all ten gates are BLOCKING for both',
              (select count(*) from policy.compliance_matrix('CA-ON') where area = 'release_gates' and status = 'blocked') = 10
              and (select count(*) from policy.compliance_matrix('CA-QC') where area = 'release_gates' and status = 'blocked') = 10);

  -- B. synthetic, transaction-scoped positive control for CA-ON
  update policy.versions set effective_to = now() where jurisdiction_code = 'CA-ON' and effective_to is null;
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by, provenance, authority_ref)
  values ('CA-ON', (select max(version) + 1 from policy.versions where jurisdiction_code = 'CA-ON'), now(), now(),
          'TEST-470', 'authoritative', 'TEST-470 SYNTHETIC — not a legal source')
  returning id into v_auth;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling) values (v_auth, 18, 19, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement) values (v_auth, 'declared_dob', 'permitted');
  insert into policy.locales (version_id, locale, required) values (v_auth, 'en-CA', true), (v_auth, 'fr-CA', true);
  insert into policy.retention (version_id, data_category, retention_class, retention_period, legal_basis)
  select v_auth, c.name, 'test', interval '1 year', 'TEST-470 SYNTHETIC' from privacy.data_categories c;
  insert into policy.named_approvers (name, responsibility, gate_numbers, appointed_by, decision_ref)
       values ('Synthetic Approver', 'release_gate', array[1,2,3,4,5,6,7,8,9,10]::smallint[], 'TEST-470', 'TEST-470')
       returning id into v_ap;
  insert into policy.named_approvers (name, responsibility, appointed_by, decision_ref)
       values ('Synthetic Verifier', 'safety_resource_verification', 'TEST-470', 'TEST-470') returning id into v_vr;
  insert into policy.named_approvers (name, responsibility, appointed_by, decision_ref)
       values ('Synthetic Statute Reviewer', 'drinking_age_verification', 'TEST-470', 'TEST-470') returning id into v_dv;
  for r in select distinct on (s.resource_key) s.resource_key, s.name_fr from policy.safety_resources s
            where s.jurisdiction_code in ('CA', 'CA-ON') order by s.resource_key, s.version desc loop
    perform policy.verify_safety_resource(r.resource_key, v_vr, 'https://example.invalid/test-470', current_date,
                                          current_date, current_date + 180, 'TEST-470',
                                          coalesce(r.name_fr, 'TEST-470 SYNTHETIC FRENCH NAME'));
  end loop;
  perform policy.verify_drinking_age('CA-ON', v_dv, 19::smallint, 'TEST-470 SYNTHETIC statute', now(), current_date, 'TEST-470');
  for g in 1..10 loop
    perform policy.record_gate_pass('CA-ON', g::smallint, v_ap, 'TEST-470 synthetic evidence', now() + interval '1 year', 'TEST-470');
  end loop;
  select string_agg(m.area || '/' || m.check_name || '=' || m.status, ', ') into v_bad
    from policy.compliance_matrix('CA-ON') m where m.status <> 'pass';
  perform chk('B1 positive control: synthetic authoritative data + ten valid gates -> COMPLIANT', policy.is_compliant('CA-ON'),
              coalesce(v_bad, ''));
  perform chk('B2 Québec is still not compliant (no policy)', not policy.is_compliant('CA-QC'));

  -- C. regressions
  update policy.named_approvers set revoked_at = now() where id = v_ap;
  perform chk('C1 a REVOKED approver makes it non-compliant', not policy.is_compliant('CA-ON'));
  update policy.named_approvers set revoked_at = null where id = v_ap;
  perform chk('C1b ...and compliant again once restored (the regression is the revocation, nothing else)', policy.is_compliant('CA-ON'));

  perform set_config('twinnin.gate_write', 'on', true);   -- emulate an EXPIRED approval (test-only)
  update policy.jurisdiction_gate_status set passed_at = now() - interval '2 years', valid_until = now() - interval '1 day'
   where jurisdiction_code = 'CA-ON' and gate_number = 3;
  perform set_config('twinnin.gate_write', 'off', true);
  perform chk('C2 an EXPIRED approval makes it non-compliant', not policy.is_compliant('CA-ON')
              and pg_temp.st('CA-ON', 'release_gates', 'privacy_assessment') = 'blocked');
  perform policy.record_gate_pass('CA-ON', 3::smallint, v_ap, 'TEST-470 synthetic evidence', now() + interval '1 year', 'TEST-470');

  insert into policy.versions (jurisdiction_code, version, effective_from, effective_to, published_at, published_by, provenance, authority_ref)
  values ('CA-ON', (select max(version) + 1 from policy.versions where jurisdiction_code = 'CA-ON'), now() + interval '1 day',
          now() + interval '2 days', now() + interval '1 second', 'TEST-470', 'authoritative', 'TEST-470 SYNTHETIC');
  perform chk('C3 a SUPERSEDED approval (newer policy published after it) makes it non-compliant', not policy.is_compliant('CA-ON'));
  delete from policy.versions where published_by = 'TEST-470' and effective_from > now();
  perform chk('C3b ...and compliant again without the newer version', policy.is_compliant('CA-ON'));

  update policy.retention set retention_period = null where version_id = v_auth and data_category = 'messages';
  perform chk('C4 one missing retention period makes it non-compliant', not policy.is_compliant('CA-ON')
              and pg_temp.st('CA-ON', 'retention', 'all_categories_have_period') = 'blocked');
  update policy.retention set retention_period = interval '1 year' where version_id = v_auth and data_category = 'messages';

  insert into policy.safety_resources
    (resource_key, version, jurisdiction_code, resource_type, name_en, name_fr, phone, sms, url, languages,
     source_url, source_checked_on, status, effective_from, review_due, state)
  select resource_key, version + 1, jurisdiction_code, resource_type, name_en, name_fr, phone, sms, url, languages,
         source_url, source_checked_on, 'cited_unverified', effective_from, review_due, state
    from policy.safety_resources where resource_key = 'ca-988' order by version desc limit 1;
  perform chk('C5 a verification SUPERSEDED by an unverified version makes it non-compliant', not policy.is_compliant('CA-ON')
              and pg_temp.st('CA-ON', 'safety_resources', 'all_sources_verified') = 'blocked');
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '470_compliance_matrix: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '470_compliance_matrix FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: as shipped both candidates fail closed; fixtures are never a pass; QC policy, 9-8-8, retention, gates block';
  raise notice 'PASS: synthetic transaction-scoped positive control is compliant; expired, revoked and superseded approvals are not';
end $$;

rollback;
