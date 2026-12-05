-- 110_concept_separation.sql
-- CR-027: the concepts must stay distinct, and age eligibility must never imply identity.
-- Also asserts decision C: no Photo Verified feature exists in MVP.

\set ON_ERROR_STOP on

begin;

do $$
declare v uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v, 18, 19, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v, 'declared_dob', 'required'), (v, 'credit_reference', 'permitted'),
         (v, 'biometric_match', 'permitted');
  insert into policy.age_assurance_requirements
    (version_id, require_declared_dob, require_account_verification,
     platform_signal_required_when_available)
  values (v, true, true, false);
end;
$$;

-- ---------------------------------------------------------------- decision C
do $$
declare v_bad text;
begin
  -- No Photo Verified feature in MVP: no column, no table, no function.
  select string_agg(format('%s.%s.%s', table_schema, table_name, column_name), ', ')
    into v_bad
    from information_schema.columns
   where table_schema in ('app','policy','audit','public')
     and column_name ~* 'photo_verif|selfie|face_match|pose_match';
  if v_bad is not null then
    raise exception 'CR-027 decision C excluded Photo Verified from MVP, but found: %', v_bad;
  end if;

  select string_agg(format('%s.%s', n.nspname, p.proname), ', ') into v_bad
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname in ('app','policy') and p.proname ~* 'photo_verif|selfie|face';
  if v_bad is not null then
    raise exception 'a photo-verification workflow exists in MVP: %', v_bad;
  end if;

  raise notice 'PASS: no Photo Verified feature, column or workflow exists (decision C)';
end;
$$;

-- ---------------------------------------------------------------- separation
do $$
declare u uuid;
begin
  insert into auth.users (id) values (gen_random_uuid()) returning id into u;
  insert into app.users (id, jurisdiction_code) values (u, 'CA-ON');

  -- Account verification alone must NOT confer eligibility.
  perform app.mark_account_verified(u);
  if (select age_eligibility_state from app.users where id = u) <> 'unknown' then
    raise exception 'account verification conferred age eligibility';
  end if;
  if app.is_interactive(u) then
    raise exception 'an account-verified but age-unknown user is interactive';
  end if;

  -- Eligibility must NOT confer account verification either. Prove with a fresh user.
  declare u2 uuid;
  begin
    insert into auth.users (id) values (gen_random_uuid()) returning id into u2;
    insert into app.users (id, jurisdiction_code) values (u2, 'CA-ON');
    perform app.set_age_eligibility_state(
      p_user_id => u2, p_new_state => 'eligible', p_actor_type => 'service',
      p_policy_id => (select id from policy.versions
                       where jurisdiction_code='CA-ON' and version=1),
      p_policy_version => 1, p_reason => 'test');
    if (select account_verified_at from app.users where id = u2) is not null then
      raise exception 'an eligibility decision set account_verified_at';
    end if;
  end;

  raise notice 'PASS: age eligibility and account verification are independent in both directions';
end;
$$;

-- ---------------------------------------------------------------- not identity
do $$
declare v_bad text;
begin
  -- Nothing may imply identity from an age decision. There is no identity column in MVP,
  -- and no function may claim to establish identity.
  select string_agg(format('%s.%s.%s', table_schema, table_name, column_name), ', ')
    into v_bad
    from information_schema.columns
   where table_schema in ('app','policy','public')
     and column_name ~* 'identity_verif|is_identified|real_name_verif';
  if v_bad is not null then
    raise exception
      'an identity-verification field exists in MVP; age eligibility must never imply identity: %',
      v_bad;
  end if;

  -- The gate function must read age eligibility and nothing else.
  if (select prosrc from pg_proc p join pg_namespace n on n.oid=p.pronamespace
       where n.nspname='app' and p.proname='is_interactive') not like '%age_eligibility_state%' then
    raise exception 'app.is_interactive does not gate on age_eligibility_state';
  end if;
  if (select prosrc from pg_proc p join pg_namespace n on n.oid=p.pronamespace
       where n.nspname='app' and p.proname='is_interactive') like '%verification_state%' then
    raise exception 'app.is_interactive still gates on the assurance-attempt state';
  end if;

  raise notice 'PASS: age eligibility does not imply identity, and the gate reads eligibility only';
end;
$$;

-- ---------------------------------------------------------------- the five states
do $$
declare v_missing text;
begin
  select string_agg(s, ', ') into v_missing
    from unnest(array['unknown','eligible','ineligible','additional_required']) s
   where s not in (
     select unnest(enum_range(null::app.age_eligibility_state))::text);
  if v_missing is not null then
    raise exception 'age_eligibility_state is missing: %', v_missing;
  end if;

  -- 'additional_required' is CR-027 concept 5 and must be reachable.
  if not exists (select 1 from app.age_eligibility_transitions
                  where to_state = 'additional_required') then
    raise exception 'additional_required is unreachable';
  end if;

  raise notice 'PASS: the eligibility states exist and additional_required is reachable';
end;
$$;

-- ---------------------------------------------------------------- eligibility machine
do $$
declare u uuid; v_failed boolean;
begin
  insert into auth.users (id) values (gen_random_uuid()) returning id into u;
  insert into app.users (id, jurisdiction_code) values (u, 'CA-ON');

  -- A user may never declare their own eligibility.
  v_failed := false;
  begin
    perform app.set_age_eligibility_state(
      p_user_id => u, p_new_state => 'eligible', p_actor_type => 'user',
      p_policy_id => (select id from policy.versions
                       where jurisdiction_code='CA-ON' and version=1),
      p_policy_version => 1, p_reason => 'self');
  exception when others then v_failed := true;
  end;
  if not v_failed then
    raise exception 'a user declared their own age eligibility';
  end if;

  -- An unattended job may never grant eligibility.
  v_failed := false;
  begin
    perform app.set_age_eligibility_state(
      p_user_id => u, p_new_state => 'eligible', p_actor_type => 'job',
      p_policy_id => (select id from policy.versions
                       where jurisdiction_code='CA-ON' and version=1),
      p_policy_version => 1, p_reason => 'job');
  exception when others then v_failed := true;
  end;
  if not v_failed then
    raise exception 'an unattended job granted age eligibility';
  end if;

  -- Invariant, asserted directly: nothing but the service may reach 'eligible'.
  if exists (
    select 1 from app.age_eligibility_transitions
     where to_state = 'eligible'
       and (('user'::audit.actor_type = any(actor_types))
         or ('job'::audit.actor_type = any(actor_types)))
  ) then
    raise exception 'a transition into eligible is permitted to a user or a job';
  end if;

  -- ineligible -> eligible must not exist at all.
  if exists (select 1 from app.age_eligibility_transitions
              where from_state = 'ineligible' and to_state = 'eligible') then
    raise exception 'ineligible -> eligible exists: a block could be cleared without a check';
  end if;

  raise notice 'PASS: only the service grants eligibility, and a block cannot be cleared by fiat';
end;
$$;

-- ---------------------------------------------------------------- signals never exposed
do $$
begin
  if exists (
    select 1 from information_schema.role_table_grants
     where table_schema = 'app' and table_name = 'platform_age_signals'
       and grantee in ('anon','authenticated')
  ) then
    raise exception 'platform_age_signals is client-readable; signals must never be exposed';
  end if;
  if exists (select 1 from pg_policies
              where schemaname='app' and tablename='platform_age_signals') then
    raise exception 'platform_age_signals has an RLS policy; it should have none';
  end if;
  raise notice 'PASS: platform age signals are never exposed to any client';
end;
$$;

rollback;
