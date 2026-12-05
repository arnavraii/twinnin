-- 100_age_eligibility.sql
-- CR-027: age eligibility replaces mandatory biometric assurance as the interaction gate.
--
-- Decision D's three worked examples are asserted literally, because they are the cases
-- the decision was written to disambiguate.

\set ON_ERROR_STOP on

begin;

-- ---------------------------------------------------------------- fixtures
-- CA-ON: declared DOB + account verification, platform signal consulted when available,
--        signal value NOT stored (the default, per Google Play's API terms).
-- US-TX: same, but signal value storage permitted, to prove the flag works.
-- CA-BC: NO requirement row, to prove fail-closed.
do $$
declare v uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v, 18, 19, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v, 'declared_dob', 'required'),
         (v, 'platform_age_signal', 'permitted'),
         (v, 'credit_reference', 'permitted'),
         (v, 'biometric_match', 'permitted');
  insert into policy.age_assurance_requirements
    (version_id, require_declared_dob, require_account_verification,
     platform_signal_required_when_available, platform_signal_storage_permitted)
  values (v, true, true, true, false);

  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('US-TX', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v, 18, 21, 'romantic');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v, 'declared_dob', 'required'), (v, 'platform_age_signal', 'permitted');
  insert into policy.age_assurance_requirements
    (version_id, require_declared_dob, require_account_verification,
     platform_signal_required_when_available, platform_signal_storage_permitted)
  values (v, true, false, true, true);

  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-BC', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v, 18, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v, 'declared_dob', 'required');
  -- no age_assurance_requirements row, on purpose
end;
$$;

create or replace function pg_temp.mk(p_j text, p_verify boolean default true)
returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (v);
  insert into app.users (id, jurisdiction_code) values (v, p_j);
  if p_verify then perform app.mark_account_verified(v); end if;
  return v;
end;
$$;

-- ---------------------------------------------------------------- decision D, example 1
do $$
declare u uuid; r app.age_eligibility_state;
begin
  -- Declared 22 + trusted signal says UNDER the minimum -> HARD BLOCK.
  u := pg_temp.mk('CA-ON');
  r := app.evaluate_age_eligibility(
         p_user_id => u,
         p_declared_dob => (current_date - interval '22 years')::date,
         p_signal_source => 'apple_declared_age_range',
         p_signal_type => 'declared_age_range',
         p_signal_available => 'available',
         p_signal_meets_min => false,
         p_signal_trusted => true);

  if r <> 'ineligible' then
    raise exception 'declared 22 + trusted under-minimum signal gave %, expected ineligible', r;
  end if;
  if app.is_interactive(u) then
    raise exception 'a hard-blocked user is interactive';
  end if;

  raise notice 'PASS: decision D example 1 - declared 22 + trusted sub-minimum signal = hard block';
end;
$$;

-- ---------------------------------------------------------------- decision D, example 2
do $$
declare u uuid; r app.age_eligibility_state;
begin
  -- Declared 22 + signal UNAVAILABLE -> NOT automatically blocked; continue via policy.
  u := pg_temp.mk('CA-ON');
  r := app.evaluate_age_eligibility(
         p_user_id => u,
         p_declared_dob => (current_date - interval '22 years')::date,
         p_signal_source => 'none',
         p_signal_available => 'unavailable');

  if r <> 'eligible' then
    raise exception 'declared 22 + unavailable signal gave %, expected eligible', r;
  end if;
  if not app.is_interactive(u) then
    raise exception 'an eligible user is not interactive';
  end if;

  -- Absence of a signal must be recorded as a fact, not silently dropped.
  if not exists (
    select 1 from app.platform_age_signals
     where user_id = u and availability = 'unavailable') then
    raise exception 'an unavailable signal was not recorded';
  end if;

  raise notice 'PASS: decision D example 2 - unavailable signal is not a negative signal';
end;
$$;

-- ---------------------------------------------------------------- decision D, example 3
do $$
declare u uuid; r app.age_eligibility_state;
begin
  -- Declared 22 + signal says 18-20 in an 18+ jurisdiction -> ELIGIBLE for dating.
  -- Age-restricted features (e.g. the drinking-age gate) remain governed separately.
  u := pg_temp.mk('CA-ON');
  r := app.evaluate_age_eligibility(
         p_user_id => u,
         p_declared_dob => (current_date - interval '22 years')::date,
         p_signal_source => 'google_play_age_signals',
         p_signal_type => 'age_range',
         p_signal_available => 'available',
         p_signal_meets_min => true,
         p_signal_value => '18-20',
         p_signal_trusted => true);

  if r <> 'eligible' then
    raise exception 'declared 22 + signal 18-20 in an 18+ jurisdiction gave %, expected eligible', r;
  end if;

  -- The declaration and the signal DISAGREE (22 vs 18-20) and that is deliberately NOT a
  -- block: decision D forbids implementing this as simple equality.
  if not app.is_interactive(u) then
    raise exception 'a mismatch between declared age and signal band wrongly blocked the user';
  end if;

  -- CA-ON does not permit storing the returned value, so it must be absent.
  if exists (select 1 from app.platform_age_signals
              where user_id = u and returned_value is not null) then
    raise exception 'the returned age band was stored where policy forbids it';
  end if;

  -- The drinking age remains a separate rule, unaffected by eligibility.
  if (select drinking_age from policy.resolve('CA-ON')) <> 19 then
    raise exception 'the drinking-age rule was altered by an eligibility decision';
  end if;

  raise notice 'PASS: decision D example 3 - band 18-20 is eligible for dating; separate rules unaffected';
end;
$$;

-- ---------------------------------------------------------------- storage permission
do $$
declare u uuid;
begin
  -- US-TX permits storing the returned value, so it must be present there.
  u := pg_temp.mk('US-TX', false);
  perform app.evaluate_age_eligibility(
    p_user_id => u,
    p_declared_dob => (current_date - interval '30 years')::date,
    p_signal_source => 'google_play_age_signals',
    p_signal_type => 'age_range',
    p_signal_available => 'available',
    p_signal_meets_min => true,
    p_signal_value => '18plus',
    p_signal_trusted => true);

  if not exists (select 1 from app.platform_age_signals
                  where user_id = u and returned_value = '18plus') then
    raise exception 'the returned value was not stored where policy permits it';
  end if;

  raise notice 'PASS: returned age value is stored only where policy permits';
end;
$$;

-- ---------------------------------------------------------------- under-age declaration
do $$
declare u uuid; r app.age_eligibility_state;
begin
  u := pg_temp.mk('CA-ON');
  r := app.evaluate_age_eligibility(
         p_user_id => u,
         p_declared_dob => (current_date - interval '15 years')::date,
         p_signal_available => 'not_requested');
  if r <> 'ineligible' then
    raise exception 'a declared 15-year-old was not made ineligible: %', r;
  end if;
  if app.is_interactive(u) then
    raise exception 'a declared minor is interactive';
  end if;
  raise notice 'PASS: a declared age below the jurisdiction minimum is refused';
end;
$$;

-- ---------------------------------------------------------------- account verification
do $$
declare u uuid; r app.age_eligibility_state;
begin
  -- CA-ON requires account verification, so without it eligibility is withheld.
  u := pg_temp.mk('CA-ON', false);
  r := app.evaluate_age_eligibility(
         p_user_id => u,
         p_declared_dob => (current_date - interval '25 years')::date,
         p_signal_available => 'unavailable');
  if r <> 'additional_required' then
    raise exception 'missing account verification gave %, expected additional_required', r;
  end if;
  if app.is_interactive(u) then
    raise exception 'an additional_required user is interactive';
  end if;

  -- Completing it, then re-evaluating, grants eligibility.
  perform app.mark_account_verified(u);
  r := app.evaluate_age_eligibility(
         p_user_id => u,
         p_declared_dob => (current_date - interval '25 years')::date,
         p_signal_available => 'unavailable');
  if r <> 'eligible' then
    raise exception 'after account verification, got %, expected eligible', r;
  end if;

  raise notice 'PASS: account verification is a required input, and re-evaluation grants eligibility';
end;
$$;

-- ---------------------------------------------------------------- fail closed
do $$
declare u uuid; v_failed boolean := false;
begin
  u := pg_temp.mk('CA-BC');
  begin
    perform app.evaluate_age_eligibility(
      p_user_id => u,
      p_declared_dob => (current_date - interval '30 years')::date);
  exception when others then v_failed := true;
  end;
  if not v_failed then
    raise exception 'eligibility was established with no configured requirement (must fail closed)';
  end if;
  if app.is_interactive(u) then
    raise exception 'a user in an unconfigured jurisdiction is interactive';
  end if;
  raise notice 'PASS: no configured combination means no eligibility - fail closed';
end;
$$;

-- ---------------------------------------------------------------- policy version recorded
do $$
declare u uuid;
begin
  u := pg_temp.mk('CA-ON');
  perform app.evaluate_age_eligibility(
    p_user_id => u,
    p_declared_dob => (current_date - interval '40 years')::date,
    p_signal_available => 'unavailable');

  if (select age_eligibility_policy_version from app.users where id = u) is null then
    raise exception 'an eligibility decision did not record its policy version (FDD E4)';
  end if;
  if not exists (select 1 from app.age_eligibility_evidence
                  where user_id = u and method_class = 'declared_dob') then
    raise exception 'no evidence row was written for the declared DOB';
  end if;
  if not exists (select 1 from audit.events
                  where subject_id = u::text and event_type = 'age_eligibility.evaluated') then
    raise exception 'the evaluation was not audited';
  end if;

  raise notice 'PASS: eligibility records its policy version, its evidence and its audit trail';
end;
$$;

-- ---------------------------------------------------------------- evidence append-only
do $$
declare u uuid; v_blocked boolean := false;
begin
  u := pg_temp.mk('CA-ON');
  perform app.evaluate_age_eligibility(u, (current_date - interval '33 years')::date,
                                       p_signal_available => 'unavailable');
  begin
    update app.age_eligibility_evidence set satisfied = false where user_id = u;
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'eligibility evidence was mutable';
  end if;
  raise notice 'PASS: eligibility evidence is append-only';
end;
$$;

rollback;
