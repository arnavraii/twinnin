-- 020_domain_invariants.sql
-- Audit atomicity, policy resolution, the stricter-of-two pair rule, release gating,
-- and location minimization behaviour.
--
-- Run with: psql -v ON_ERROR_STOP=1 -f tests/sql/020_domain_invariants.sql

\set ON_ERROR_STOP on

begin;

-- ---------------------------------------------------------------- fixtures
-- Synthetic only. No real users, no production personal data (dev provisioning terms).
create temporary table t_ids (label text primary key, id uuid);

do $$
declare
  v_qc_v uuid; v_tx_v uuid; v_on_v uuid;
begin
  -- Two policy versions with DIFFERENT ceilings so the stricter-of rule is observable.
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-QC', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_qc_v;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v_qc_v, 18, 18, 'chemistry');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_qc_v, 'credit_reference', 'permitted'), (v_qc_v, 'biometric_match', 'permitted');
  insert into policy.locales (version_id, locale, required)
  values (v_qc_v, 'fr-CA', true), (v_qc_v, 'en-CA', false);
  insert into policy.retention (version_id, data_category, retention_class, retention_period, legal_basis)
  values (v_qc_v, 'abandoned_unverified_account', 'short', interval '30 days', 'test fixture');

  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('US-TX', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_tx_v;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v_tx_v, 18, 21, 'romantic');   -- stricter ceiling, and drinking age 21
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_tx_v, 'document', 'permitted');

  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_on_v;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v_on_v, 18, 19, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_on_v, 'credit_reference', 'permitted');
end;
$$;

-- ---------------------------------------------------------------- policy resolution
do $$
declare
  r policy.resolved;
begin
  r := policy.resolve('CA-QC');
  if r.content_ceiling <> 'chemistry' then
    raise exception 'CA-QC ceiling resolved as %, expected chemistry', r.content_ceiling;
  end if;
  if r.policy_version is null then
    raise exception 'resolver did not return a policy version (FDD E4)';
  end if;
  if r.drinking_age <> 18 then
    raise exception 'CA-QC drinking age resolved as %', r.drinking_age;
  end if;
  raise notice 'PASS: resolver returns values and a policy version';
end;
$$;

-- Fails CLOSED: an unresolvable jurisdiction is never permissive.
do $$
declare v_failed boolean := false;
begin
  begin
    perform policy.resolve('US-WY');   -- no published version in this fixture
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'resolver returned a value for a jurisdiction with no policy in force';
  end if;
  raise notice 'PASS: resolver fails closed';
end;
$$;

-- ---------------------------------------------------------------- stricter of two
do $$
declare
  v_ceiling app.intensity_level;
  v_a_ver integer; v_b_ver integer;
begin
  -- QC(chemistry) x TX(romantic) -> romantic, the stricter (rule 11)
  select effective_ceiling, policy_a_version, policy_b_version
    into v_ceiling, v_a_ver, v_b_ver
    from policy.pair_ceiling('CA-QC', 'US-TX', 'spicy');

  if v_ceiling <> 'romantic' then
    raise exception 'pair ceiling was %, expected romantic (stricter of chemistry/romantic)', v_ceiling;
  end if;
  if v_a_ver is null or v_b_ver is null then
    raise exception 'pair_ceiling must return BOTH policy versions (FDD E4)';
  end if;

  -- Order must not matter.
  select effective_ceiling into v_ceiling from policy.pair_ceiling('US-TX', 'CA-QC', 'spicy');
  if v_ceiling <> 'romantic' then
    raise exception 'pair ceiling is not symmetric: got %', v_ceiling;
  end if;

  -- A mutually accepted level LOWER than both ceilings wins.
  select effective_ceiling into v_ceiling
    from policy.pair_ceiling('CA-QC', 'CA-ON', 'icebreaker');
  if v_ceiling <> 'icebreaker' then
    raise exception 'mutually accepted level ignored: got %', v_ceiling;
  end if;

  -- And it can never RAISE the ceiling above the stricter jurisdiction.
  select effective_ceiling into v_ceiling
    from policy.pair_ceiling('CA-QC', 'US-TX', 'chemistry');
  if v_ceiling <> 'romantic' then
    raise exception 'accepted level raised the ceiling above the stricter jurisdiction: %', v_ceiling;
  end if;

  raise notice 'PASS: per-pair ceiling takes the stricter of the two, symmetrically';
end;
$$;

-- ---------------------------------------------------------------- release gating
do $$
declare v_failed boolean := false;
begin
  begin
    perform policy.set_release_state('CA-ON', 'public', 'Test Approver', 'test');
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'a jurisdiction reached public without ten passed gates';
  end if;

  -- A named approver is mandatory even for a lesser state.
  v_failed := false;
  begin
    perform policy.set_release_state('CA-ON', 'internal', '', 'test');
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'release state changed without a named approver';
  end if;

  -- A legitimate promotion works and is audited.
  perform policy.set_release_state('CA-ON', 'internal', 'Test Approver', 'test promotion');
  if not exists (
    select 1 from audit.events
     where event_type = 'release_state.changed' and subject_id = 'CA-ON'
  ) then
    raise exception 'release-state change was not audited';
  end if;

  raise notice 'PASS: release gating requires ten gates and a named approver, and is audited';
end;
$$;

-- ---------------------------------------------------------------- audit atomicity
-- Induce an audit failure and assert the state change rolled back with it (FDD E3).
do $$
declare
  v_user uuid := gen_random_uuid();
  v_state app.verification_state;
  v_failed boolean := false;
begin
  insert into auth.users (id) values (v_user);
  insert into app.users (id, jurisdiction_code, verification_state)
  values (v_user, 'CA-QC', 'unverified');

  -- Break the audit write path, then attempt a verification state change.
  -- A trigger rather than a check constraint: a constraint would have to validate against
  -- rows already in the ledger, which fails for the wrong reason.
  create or replace function audit.tmp_fail() returns trigger language plpgsql as $f$
  begin
    raise exception 'induced audit failure';
  end;
  $f$;
  create trigger tmp_force_audit_failure
    before insert on audit.events
    for each row execute function audit.tmp_fail();

  begin
    perform app.set_verification_state(
      p_user_id => v_user, p_new_state => 'pending', p_actor_type => 'service');
  exception when others then
    v_failed := true;
  end;

  drop trigger tmp_force_audit_failure on audit.events;

  if not v_failed then
    raise exception 'the state change succeeded despite the audit write failing';
  end if;

  select verification_state into v_state from app.users where id = v_user;
  if v_state <> 'unverified' then
    raise exception
      'audit failure did not roll back the state change: state is % (FDD E3)', v_state;
  end if;

  raise notice 'PASS: an audit write failure aborts the state change';
end;
$$;

-- Verification to 'verified' must name its policy version (FDD E4).
do $$
declare
  v_user uuid := gen_random_uuid();
  v_failed boolean := false;
begin
  insert into auth.users (id) values (v_user);
  insert into app.users (id, jurisdiction_code) values (v_user, 'CA-QC');

  begin
    perform app.set_verification_state(
      p_user_id => v_user, p_new_state => 'verified', p_actor_type => 'service');
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'a user became verified without naming a policy version';
  end if;
  raise notice 'PASS: verification requires a policy id and version';
end;
$$;

-- ---------------------------------------------------------------- location banding
do $$
declare
  v_a uuid := gen_random_uuid();
  v_b uuid := gen_random_uuid();
  v_band text;
begin
  insert into auth.users (id) values (v_a), (v_b);
  insert into app.users (id, jurisdiction_code) values (v_a, 'CA-ON'), (v_b, 'CA-ON');

  -- Two coordinates about 1 km apart in Toronto.
  perform app.set_user_location(v_a, 43.6532, -79.3832);
  perform app.set_user_location(v_b, 43.6600, -79.3840);

  v_band := app.distance_band_between(v_a, v_b);
  if v_band is null then
    raise exception 'no band returned for two known locations';
  end if;
  if v_band <> 'distance.under_5km' then
    raise exception 'expected distance.under_5km for ~1km apart, got %', v_band;
  end if;

  -- A band KEY, never a figure (rule 43).
  if v_band ~ '[0-9]+\.[0-9]+' then
    raise exception 'band leaked a precise distance: %', v_band;
  end if;

  -- Unknown is unknown, never guessed.
  if app.distance_band_between(v_a, gen_random_uuid()) is not null then
    raise exception 'a band was returned for a user with no location';
  end if;

  -- No precise coordinate was retained (FDD E2): only cell indices exist.
  if exists (
    select 1 from information_schema.columns
     where table_schema = 'app' and table_name = 'user_location_cells'
       and column_name in ('lat', 'lon', 'latitude', 'longitude', 'coordinate', 'geog', 'geom')
  ) then
    raise exception 'app.user_location_cells holds a precise coordinate column';
  end if;

  -- Exactly one row per user: the previous value is replaced, not versioned (D-M5-08).
  perform app.set_user_location(v_a, 45.5019, -73.5674);  -- moved to Montreal
  if (select count(*) from app.user_location_cells where user_id = v_a) <> 1 then
    raise exception 'location history accumulated: more than one row for a user (D-M5-08)';
  end if;

  raise notice 'PASS: location serves banded keys, retains no coordinate, keeps no history';
end;
$$;

-- ---------------------------------------------------------------- retention job
do $$
declare v_failed boolean := false;
begin
  -- US-TX has no established retention period in this fixture: the job must REFUSE
  -- rather than assume a default (rule 14).
  begin
    perform app.delete_abandoned_unverified('US-TX');
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'the retention job ran without an established retention period';
  end if;

  -- CA-QC has one, so it runs.
  perform app.delete_abandoned_unverified('CA-QC');
  raise notice 'PASS: retention job is policy-driven and refuses to assume a period';
end;
$$;

rollback;
