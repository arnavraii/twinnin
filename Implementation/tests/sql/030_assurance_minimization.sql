-- 030_assurance_minimization.sql
-- The artefact-exclusion guarantee (FDD E5 / TDD E7, D-M5-14) and consent ordering
-- (rule 12), expressed as tests so they cannot erode quietly.
--
-- Run with: psql -v ON_ERROR_STOP=1 -f tests/sql/030_assurance_minimization.sql

\set ON_ERROR_STOP on

begin;

-- ---------------------------------------------------------------- no artefact columns
-- The primary application database is RESULT-ONLY. This scans the WHOLE database for a
-- column that looks like artefact storage, not just the assurance tables — the failure
-- mode is somebody adding `selfie_url` to profiles, not to assurance_results.
do $$
declare
  v_bad text;
begin
  select string_agg(format('%s.%s.%s (%s)',
                           table_schema, table_name, column_name, data_type), '; ')
    into v_bad
    from information_schema.columns
   where table_schema in ('app', 'policy', 'audit', 'public')
     and (
       column_name ~* '(biometric|template|selfie|liveness|face_|faceprint|fingerprint)'
       or column_name ~* '(document_image|id_image|passport|licence_image|license_image)'
       or column_name ~* '(id_number|sin_number|ssn)'
       -- a bytea column anywhere in these schemas is suspicious by default
       or (data_type = 'bytea')
     );

  if v_bad is not null then
    raise exception
      'artefact-shaped columns found; the application database is result-only (FDD E5): %',
      v_bad;
  end if;

  raise notice 'PASS: no artefact-shaped columns anywhere in app/policy/audit/public';
end;
$$;

-- The result table must carry custody and a destruction due date for anything captured.
do $$
begin
  if not exists (
    select 1 from information_schema.columns
     where table_schema = 'app' and table_name = 'assurance_results'
       and column_name = 'artefact_custody'
  ) then
    raise exception 'assurance_results must record artefact custody (D-M5-14)';
  end if;

  if not exists (
    select 1 from information_schema.columns
     where table_schema = 'app' and table_name = 'assurance_results'
       and column_name = 'artefact_destroyed_at'
  ) then
    raise exception 'assurance_results must be able to evidence destruction (FDD E5)';
  end if;

  raise notice 'PASS: custody and destruction are recorded';
end;
$$;

-- ---------------------------------------------------------------- fixtures
do $$
declare v_ver uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v_ver, 18, 19, 'flirty');
  -- A non-biometric path plus a biometric one (M0 C4).
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted'),
         (v_ver, 'biometric_match', 'permitted');

  -- Illinois: biometric PROHIBITED, non-biometric only (BIPA).
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('US-IL', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v_ver, 18, 21, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'biometric_match', 'prohibited'),
         (v_ver, 'biometric_estimation', 'prohibited'),
         (v_ver, 'credit_reference', 'permitted');
end;
$$;

-- ---------------------------------------------------------------- C4: non-biometric path
do $$
declare
  v_ver uuid;
  v_failed boolean := false;
begin
  select v.id into v_ver from policy.versions v
   where v.jurisdiction_code = 'US-IL' and v.version = 1;

  -- Illinois must still pass: credit_reference is permitted.
  perform policy.assert_non_biometric_path(v_ver);

  -- A version with ONLY biometric methods must fail (M0 C4, blocking).
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('US-NV', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'biometric_match', 'permitted');

  begin
    perform policy.assert_non_biometric_path(v_ver);
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'a jurisdiction with only biometric methods passed the C4 check';
  end if;

  raise notice 'PASS: every jurisdiction must permit a non-biometric path (M0 C4)';
end;
$$;

-- ---------------------------------------------------------------- consent before capture
do $$
declare
  v_user uuid := gen_random_uuid();
  v_failed boolean := false;
  v_result uuid;
begin
  insert into auth.users (id) values (v_user);
  insert into app.users (id, jurisdiction_code) values (v_user, 'CA-ON');

  -- A biometric result with NO prior consent must be refused (rule 12).
  begin
    v_result := app.record_assurance_result(
      p_user_id => v_user,
      p_method_class => 'biometric_match',
      p_outcome => 'passed',
      p_artefact_custody => 'provider_held',
      p_destroy_due_at => now() + interval '1 day');
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'a biometric result was recorded without prior consent (rule 12)';
  end if;

  -- With consent recorded first, it succeeds and the user becomes verified.
  insert into app.assurance_consents
    (user_id, method_class, jurisdiction_code, policy_id, policy_version,
     notice_ref, notice_locale)
  select v_user, 'biometric_match', 'CA-ON', v.id, v.version, 'notice.biometric.v1', 'en-CA'
    from policy.versions v where v.jurisdiction_code = 'CA-ON' and v.version = 1;

  v_result := app.record_assurance_result(
    p_user_id => v_user,
    p_method_class => 'biometric_match',
    p_outcome => 'passed',
    p_artefact_custody => 'provider_held',
    p_destroy_due_at => now() + interval '1 day');

  if (select verification_state from app.users where id = v_user) <> 'verified' then
    raise exception 'a passed assurance result did not verify the user';
  end if;

  -- The verification decision names its policy version (FDD E4).
  if (select verification_policy_version from app.users where id = v_user) is null then
    raise exception 'verification did not record its policy version';
  end if;

  raise notice 'PASS: consent precedes biometric capture, and verification names its policy';

  -- Destruction is confirmable and audited.
  perform app.confirm_artefact_destroyed(v_result, 'service', null, 'test destruction');
  if (select artefact_destroyed_at from app.assurance_results where id = v_result) is null then
    raise exception 'destruction was not recorded';
  end if;
  if not exists (
    select 1 from audit.events
     where event_type = 'assurance.artefact_destroyed' and subject_id = v_result::text
  ) then
    raise exception 'destruction was not audited (FDD E5)';
  end if;

  raise notice 'PASS: artefact destruction is confirmable and audited';
end;
$$;

-- A method the jurisdiction prohibits is refused (jurisdiction-as-data, rule 7).
do $$
declare
  v_user uuid := gen_random_uuid();
  v_failed boolean := false;
begin
  insert into auth.users (id) values (v_user);
  insert into app.users (id, jurisdiction_code) values (v_user, 'US-IL');

  insert into app.assurance_consents
    (user_id, method_class, jurisdiction_code, policy_id, policy_version,
     notice_ref, notice_locale)
  select v_user, 'biometric_match', 'US-IL', v.id, v.version, 'notice.biometric.v1', 'en-US'
    from policy.versions v where v.jurisdiction_code = 'US-IL' and v.version = 1;

  begin
    perform app.record_assurance_result(
      p_user_id => v_user,
      p_method_class => 'biometric_match',
      p_outcome => 'passed',
      p_artefact_custody => 'provider_held',
      p_destroy_due_at => now() + interval '1 day');
  exception when others then
    v_failed := true;
  end;

  if not v_failed then
    raise exception 'a biometric method prohibited in Illinois was accepted (BIPA)';
  end if;
  raise notice 'PASS: a jurisdiction-prohibited method is refused even with consent';
end;
$$;

-- ---------------------------------------------------------------- inert and invisible
do $$
declare v_user uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (v_user);
  insert into app.users (id, jurisdiction_code) values (v_user, 'CA-ON');

  -- CR-027: the gate is AGE ELIGIBILITY. A user with no eligibility determination is
  -- inert regardless of their assurance-attempt state.
  if app.is_interactive(v_user) then
    raise exception 'a user with unknown age eligibility is interactive (rule 14)';
  end if;

  perform app.set_verification_state(
    p_user_id => v_user, p_new_state => 'pending', p_actor_type => 'service');
  if app.is_interactive(v_user) then
    raise exception 'an assurance attempt in progress made the user interactive (rule 14)';
  end if;

  raise notice 'PASS: accounts without an eligibility determination are inert';
end;
$$;

rollback;
