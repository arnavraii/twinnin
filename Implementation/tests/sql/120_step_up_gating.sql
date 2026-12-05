-- 120_step_up_gating.sql
-- CR-027: biometric methods remain fully supported but are NOT part of standard MVP
-- onboarding, and cannot be reached on demand.
--
-- The assertion that matters most: standard onboarding can establish eligibility WITHOUT
-- any biometric method, in every configured jurisdiction.

\set ON_ERROR_STOP on

begin;

do $$
declare v uuid;
begin
  -- CA-ON: standard MVP configuration. Biometric permitted in policy but not required.
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v, 18, 19, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v, 'declared_dob', 'required'),
         (v, 'credit_reference', 'permitted'),
         (v, 'biometric_match', 'permitted');
  insert into policy.age_assurance_requirements
    (version_id, require_declared_dob, require_account_verification,
     platform_signal_required_when_available, require_step_up)
  values (v, true, true, false, false);
  insert into policy.consent_rules (version_id, withdrawal_revokes_verification)
  values (v, true);

  -- US-IL: biometric PROHIBITED (BIPA). Standard onboarding must still work.
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('US-IL', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v, 18, 21, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v, 'declared_dob', 'required'),
         (v, 'biometric_match', 'prohibited'),
         (v, 'biometric_estimation', 'prohibited');
  insert into policy.age_assurance_requirements
    (version_id, require_declared_dob, require_account_verification,
     platform_signal_required_when_available, require_step_up)
  values (v, true, true, false, false);
end;
$$;

create or replace function pg_temp.mk(p_j text)
returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (v);
  insert into app.users (id, jurisdiction_code) values (v, p_j);
  perform app.mark_account_verified(v);
  return v;
end;
$$;

-- ---------------------------------------------------------------- the core assertion
do $$
declare u uuid; j text;
begin
  -- In EVERY configured jurisdiction, a user must be able to become eligible with no
  -- biometric method whatsoever. This is the point of CR-027.
  for j in select jurisdiction_code from policy.age_assurance_requirements r
             join policy.versions v on v.id = r.version_id
  loop
    u := pg_temp.mk(j);
    if app.evaluate_age_eligibility(
         p_user_id => u,
         p_declared_dob => (current_date - interval '28 years')::date,
         p_signal_available => 'unavailable') <> 'eligible' then
      raise exception 'standard onboarding could not establish eligibility in % without a biometric', j;
    end if;

    -- And no biometric evidence or consent was created along the way.
    if exists (select 1 from app.age_eligibility_evidence
                where user_id = u
                  and method_class in ('biometric_match','biometric_estimation')) then
      raise exception 'standard onboarding recorded biometric evidence in %', j;
    end if;
    if exists (select 1 from app.assurance_consents where user_id = u) then
      raise exception 'standard onboarding created a consent record in %', j;
    end if;
    if exists (select 1 from app.assurance_results where user_id = u) then
      raise exception 'standard onboarding created an assurance result in %', j;
    end if;
  end loop;

  raise notice 'PASS: standard onboarding establishes eligibility with NO biometric, in every jurisdiction';
end;
$$;

-- ---------------------------------------------------------------- step-up not on demand
do $$
declare u uuid;
begin
  u := pg_temp.mk('CA-ON');
  perform app.evaluate_age_eligibility(u, (current_date - interval '28 years')::date,
                                       p_signal_available => 'unavailable');

  -- An eligible user cannot invoke step-up: it is not a self-service upgrade.
  if app.step_up_permitted(u, 'biometric_match') then
    raise exception 'an already-eligible user could invoke biometric step-up on demand';
  end if;
  if app.step_up_permitted(u, 'credit_reference') then
    raise exception 'an already-eligible user could invoke step-up on demand';
  end if;

  -- Move them to additional_required, as a report or risk signal would.
  perform app.set_age_eligibility_state(
    p_user_id => u, p_new_state => 'additional_required', p_actor_type => 'operator',
    p_reason => 'report of suspected underage use');

  if not app.step_up_permitted(u, 'biometric_match') then
    raise exception 'step-up is unavailable to a user who needs it';
  end if;
  if app.is_interactive(u) then
    raise exception 'a user in additional_required is still interactive';
  end if;

  raise notice 'PASS: step-up requires additional_required; a report removes discoverability at once';
end;
$$;

-- ---------------------------------------------------------------- prohibited stays prohibited
do $$
declare u uuid;
begin
  u := pg_temp.mk('US-IL');
  perform app.set_age_eligibility_state(
    p_user_id => u, p_new_state => 'additional_required', p_actor_type => 'operator',
    p_reason => 'risk signal');

  -- Illinois prohibits biometric methods, so even a user who needs step-up cannot be
  -- offered one there (BIPA).
  if app.step_up_permitted(u, 'biometric_match') then
    raise exception 'a biometric method was permitted in Illinois, where policy prohibits it';
  end if;

  raise notice 'PASS: a jurisdiction-prohibited biometric method stays unreachable even for step-up';
end;
$$;

-- ---------------------------------------------------------------- consent still required
do $$
declare u uuid; v_failed boolean := false;
begin
  u := pg_temp.mk('CA-ON');
  perform app.set_age_eligibility_state(
    p_user_id => u, p_new_state => 'additional_required', p_actor_type => 'operator',
    p_reason => 'risk signal');

  -- Even inside step-up, a biometric result requires a live prior consent (rule 12).
  begin
    perform app.record_assurance_result(
      p_user_id => u, p_method_class => 'biometric_match', p_outcome => 'passed',
      p_artefact_custody => 'provider_held',
      p_destroy_due_at => now() + interval '1 day');
  exception when others then v_failed := true;
  end;
  if not v_failed then
    raise exception 'a biometric step-up result was recorded without prior consent';
  end if;

  raise notice 'PASS: step-up biometrics still require a live consent record first';
end;
$$;

-- ---------------------------------------------------------------- infrastructure preserved
do $$
declare v_missing text;
begin
  -- CR-027 preserves the assurance architecture. Assert it is all still here.
  select string_agg(x, ', ') into v_missing from unnest(array[
    'verification_transitions','assurance_consents','assurance_results',
    'assurance_attempts','age_eligibility_evidence','platform_age_signals'
  ]) x
  where x not in (select table_name from information_schema.tables
                   where table_schema = 'app');
  if v_missing is not null then
    raise exception 'assurance infrastructure was removed: %', v_missing;
  end if;

  select string_agg(x, ', ') into v_missing from unnest(array[
    'set_verification_state','record_assurance_result','confirm_artefact_destroyed',
    'withdraw_assurance_consent','consume_assurance_attempt','open_assurance_attempt',
    'request_artefact_destruction','expire_assurance_attempts'
  ]) x
  where x not in (select p.proname from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                   where n.nspname = 'app');
  if v_missing is not null then
    raise exception 'assurance functions were removed: %', v_missing;
  end if;

  raise notice 'PASS: the full assurance architecture is preserved, not dismantled';
end;
$$;

rollback;
