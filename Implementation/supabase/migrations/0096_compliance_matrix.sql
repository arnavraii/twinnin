-- 0096 — M11-C C-E4: the per-jurisdiction compliance matrix (approved 2026-11-20).
--
-- One row per check across age eligibility, drinking age, crisis resources, language, retention and the ten release
-- gates. Each check is `pass`, `blocked` or `fixture_only`:
--   * blocked       — a legal value, source verification, retention period or required approval is ABSENT;
--   * fixture_only  — the value exists but rests on a DEV FIXTURE, never on authoritative data: it is NOT a pass;
--   * pass          — authoritative (or verified) data and a valid approval.
-- `policy.is_compliant` is true only when EVERY check passes. Nothing here creates, verifies or approves anything; it
-- reads the register. Rules that differ by jurisdiction are read from policy data (rule 7) — the French-name check is
-- the product's own rule (fr-CA ships everywhere, rule 9), not a jurisdiction claim.
begin;

create or replace function policy.compliance_matrix(p_jurisdiction text)
returns table (area text, check_name text, status text, detail text)
language plpgsql stable security definer set search_path = policy, privacy, app, pg_temp
as $$
#variable_conflict use_column
declare
  v_country text := split_part(p_jurisdiction, '-', 1);
  v_ver     policy.versions;
  v_fix     boolean;
  v_ac      policy.age_content;
  v_drink   policy.drinking_age;
  v_n       integer;
  v_total   integer;
  v_keys    text;
  g         record;
  v_state   text;
begin
  select v.* into v_ver from policy.versions v
   where v.jurisdiction_code = p_jurisdiction and v.published_at is not null
     and v.effective_from <= now() and (v.effective_to is null or v.effective_to > now())
   order by v.version desc limit 1;
  v_fix := v_ver.id is not null and v_ver.provenance = 'dev_fixture';

  -- policy
  area := 'policy'; check_name := 'version_in_force';
  status := case when v_ver.id is null then 'blocked' else 'pass' end;
  detail := case when v_ver.id is null then format('No policy version in force for %s', p_jurisdiction)
                 else format('version %s', v_ver.version) end;
  return next;
  check_name := 'authoritative';
  status := case when v_ver.id is null then 'blocked' when v_fix then 'fixture_only' else 'pass' end;
  detail := case when v_ver.id is null then 'No policy to evaluate'
                 when v_fix then 'The policy in force is a DEV FIXTURE, not legal data'
                 else format('authority: %s', v_ver.authority_ref) end;
  return next;

  -- age eligibility
  area := 'age_eligibility';
  select a.* into v_ac from policy.age_content a where a.version_id = v_ver.id;
  check_name := 'age_floor';
  status := case when v_ac.version_id is null then 'blocked'
                 when v_ac.age_floor < 18 then 'blocked'
                 when v_fix then 'fixture_only' else 'pass' end;
  detail := case when v_ac.version_id is null then 'No age floor configured'
                 when v_ac.age_floor < 18 then 'Below the product''s 18+ rule'
                 else format('age floor configured%s', case when v_fix then ' (fixture)' else '' end) end;
  return next;
  check_name := 'non_biometric_path';
  select count(*) into v_n from policy.av_methods m
   where m.version_id = v_ver.id and m.requirement in ('permitted', 'required')
     and m.method_class::text not like 'biometric%';
  status := case when v_n = 0 then 'blocked' when v_fix then 'fixture_only' else 'pass' end;
  detail := case when v_n = 0 then 'No permitted non-biometric method (M0 C4)' else format('%s non-biometric method(s)', v_n) end;
  return next;

  -- drinking age (its own provenance)
  area := 'drinking_age';
  select d.* into v_drink from policy.drinking_age d where d.jurisdiction_code = p_jurisdiction and d.valid_to is null;
  check_name := 'verified_statute';
  status := case when v_drink.id is null then 'blocked'
                 when v_drink.provenance::text <> 'verified' then 'fixture_only'
                 when v_drink.effective_date > current_date then 'blocked'
                 else 'pass' end;
  detail := case when v_drink.id is null then 'No drinking-age row'
                 when v_drink.provenance::text <> 'verified' then 'DEV FIXTURE — not verified against the statute'
                 when v_drink.effective_date > current_date then 'Verified value not yet effective'
                 else format('verified by %s', v_drink.checked_by) end;
  return next;

  -- crisis resources (current version of each, active, national + this jurisdiction)
  area := 'safety_resources';
  with cur as (select distinct on (s.resource_key) s.* from policy.safety_resources s order by s.resource_key, s.version desc)
  select count(*) filter (where c.resource_type = 'crisis'),
         count(*) filter (where c.status <> 'verified'),
         string_agg(c.resource_key, ', ') filter (where c.name_fr is null)
    into v_n, v_total, v_keys
    from cur c where c.state = 'active' and c.jurisdiction_code in (v_country, p_jurisdiction);
  check_name := 'crisis_line_present';
  status := case when v_n = 0 then 'blocked' else 'pass' end;
  detail := format('%s applicable crisis line(s)', v_n);
  return next;
  check_name := 'all_sources_verified';
  status := case when v_total > 0 then 'blocked' else 'pass' end;
  detail := case when v_total > 0 then format('%s applicable resource(s) are cited_unverified', v_total) else 'all verified' end;
  return next;
  check_name := 'french_names';
  status := case when v_keys is not null then 'blocked' else 'pass' end;
  detail := case when v_keys is not null then format('No French name: %s (fr-CA ships everywhere, rule 9)', v_keys)
                 else 'every applicable resource has a French name' end;
  return next;

  -- language
  area := 'language';
  check_name := 'required_locales_defined';
  select count(*) into v_n from policy.locales l where l.version_id = v_ver.id and l.required;
  status := case when v_n = 0 then 'blocked' when v_fix then 'fixture_only' else 'pass' end;
  detail := case when v_ver.id is null then 'No policy to define locales'
                 when v_n = 0 then 'No required locale defined in the policy'
                 else format('%s required locale(s)', v_n) end;
  return next;

  -- retention: every CR-054 category needs an established period
  area := 'retention';
  check_name := 'all_categories_have_period';
  select count(*) into v_total from privacy.data_categories;
  select count(*) into v_n from policy.retention r
   where r.version_id = v_ver.id and r.retention_period is not null;
  status := case when v_n < v_total then 'blocked' when v_fix then 'fixture_only' else 'pass' end;
  detail := format('%s of %s categories have an established period (C16)', v_n, v_total);
  return next;

  -- the ten release gates
  area := 'release_gates';
  for g in select r.gate_number, r.code from policy.release_gates r order by r.gate_number loop
    v_state := coalesce(policy.gate_state(p_jurisdiction, g.gate_number), 'not_passed');
    check_name := g.code;
    status := case when v_state = 'passed' then 'pass' else 'blocked' end;
    detail := v_state;
    return next;
  end loop;
end $$;

create or replace function policy.is_compliant(p_jurisdiction text)
returns boolean
language sql stable security definer set search_path = policy, pg_temp
as $$
  select not exists (select 1 from policy.compliance_matrix(p_jurisdiction) m where m.status <> 'pass')
$$;

revoke all on function policy.compliance_matrix(text) from public, anon, authenticated;
revoke all on function policy.is_compliant(text) from public, anon, authenticated;

commit;
