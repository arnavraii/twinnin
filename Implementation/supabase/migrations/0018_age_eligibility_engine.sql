-- 0018_age_eligibility_engine.sql
-- The age-eligibility state machine and the evaluation function.
--
-- CR-027 decision D, implemented exactly as specified -- NOT as equality between declared
-- DOB and a platform age value:
--
--   declared 22 + trusted signal says under minimum  -> HARD BLOCK (ineligible)
--   declared 22 + signal unavailable                 -> not blocked; continue via policy
--   declared 22 + signal says 18-20, 18+ jurisdiction-> ELIGIBLE for dating; separately
--                                                        age-restricted features remain
--                                                        governed by their own rules
--
-- A declared DOB alone never establishes eligibility: the configured combination does.

begin;

-- ---------------------------------------------------------------- state machine
create table app.age_eligibility_transitions (
  from_state  app.age_eligibility_state not null,
  to_state    app.age_eligibility_state not null,
  actor_types audit.actor_type[] not null,
  rationale   text not null,
  primary key (from_state, to_state),
  constraint age_transitions_not_self check (from_state <> to_state)
);

insert into app.age_eligibility_transitions (from_state, to_state, actor_types, rationale) values
  ('unknown', 'eligible',
   array['service']::audit.actor_type[],
   'The configured evidence combination was satisfied. Service only: a user never declares
    their own eligibility'),
  ('unknown', 'ineligible',
   array['service','operator']::audit.actor_type[],
   'Declared age below the jurisdiction minimum, or a trusted platform signal contradicted
    the declaration (CR-027 decision D)'),
  ('unknown', 'additional_required',
   array['service','operator']::audit.actor_type[],
   'Policy, a risk signal or a report requires a further check before interaction'),

  ('eligible', 'additional_required',
   array['service','operator','job']::audit.actor_type[],
   'Re-check demanded by policy, risk, or a report of suspected underage use. Removes
    discoverability immediately'),
  ('eligible', 'ineligible',
   array['service','operator','job']::audit.actor_type[],
   'Eligibility revoked: a later trusted signal, an operator decision, or an expired
    determination'),
  ('eligible', 'unknown',
   array['service','operator','job']::audit.actor_type[],
   'Determination expired or its policy version was superseded; re-evaluation needed'),

  ('additional_required', 'eligible',
   array['service']::audit.actor_type[],
   'The additional check completed successfully'),
  ('additional_required', 'ineligible',
   array['service','operator']::audit.actor_type[],
   'The additional check failed'),
  ('additional_required', 'unknown',
   array['service','job']::audit.actor_type[],
   'The additional check was abandoned or expired; returns to the start so the user may
    retry'),

  ('ineligible', 'additional_required',
   array['operator']::audit.actor_type[],
   'Appeal or correction permitted by an operator. Note it goes to additional_required,
    never straight to eligible: an ineligibility is cleared by passing a check, not by
    fiat');

-- Deliberately ABSENT, and each absence is a decision:
--   ineligible -> eligible : clears a block without any check. Operator appeals must route
--                            through additional_required
--   any -> eligible by 'user' or 'job' : nothing unattended or self-asserted grants access

alter table app.age_eligibility_transitions enable row level security;

create or replace function app.assert_age_transition_legal(
  p_from app.age_eligibility_state,
  p_to   app.age_eligibility_state,
  p_actor audit.actor_type
)
returns void
language plpgsql
stable
set search_path = app, pg_temp
as $$
declare v_allowed audit.actor_type[];
begin
  select actor_types into v_allowed
    from app.age_eligibility_transitions
   where from_state = p_from and to_state = p_to;

  if v_allowed is null then
    raise exception 'illegal age-eligibility transition: % -> %', p_from, p_to
      using errcode = 'restrict_violation';
  end if;
  if not (p_actor = any (v_allowed)) then
    raise exception 'actor type % may not cause the transition % -> %', p_actor, p_from, p_to
      using errcode = 'restrict_violation';
  end if;
end;
$$;

-- Composite: state change plus audit in one function body, so they share a transaction by
-- construction (rule 44).
create or replace function app.set_age_eligibility_state(
  p_user_id        uuid,
  p_new_state      app.age_eligibility_state,
  p_actor_type     audit.actor_type,
  p_actor_id       uuid default null,
  p_policy_id      uuid default null,
  p_policy_version integer default null,
  p_reason         text default null,
  p_correlation_id uuid default null
)
returns app.age_eligibility_state
language plpgsql
security definer
set search_path = app, audit, policy, pg_temp
as $$
declare v_old app.age_eligibility_state;
begin
  select age_eligibility_state into v_old
    from app.users where id = p_user_id for update;
  if v_old is null then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;
  if v_old = p_new_state then
    return v_old;
  end if;

  perform app.assert_age_transition_legal(v_old, p_new_state, p_actor_type);

  if p_new_state = 'eligible' and (p_policy_id is null or p_policy_version is null) then
    raise exception 'eligibility requires a policy id and version (FDD E4)'
      using errcode = 'restrict_violation';
  end if;

  -- Losing eligibility is consequential enough to require a stated reason.
  if v_old = 'eligible' and coalesce(p_reason, '') = '' then
    raise exception 'removing eligibility requires a reason'
      using errcode = 'restrict_violation';
  end if;

  update app.users
     set age_eligibility_state = p_new_state,
         age_eligible_at = case when p_new_state = 'eligible' then now() else null end,
         age_eligibility_policy_id = case when p_new_state = 'eligible'
                                          then p_policy_id else age_eligibility_policy_id end,
         age_eligibility_policy_version = case when p_new_state = 'eligible'
                                          then p_policy_version else age_eligibility_policy_version end
   where id = p_user_id;

  perform app.audit_write(
    p_event_type     => 'age_eligibility.changed',
    p_subject_type   => 'user',
    p_subject_id     => p_user_id::text,
    p_actor_type     => p_actor_type,
    p_actor_id       => p_actor_id,
    p_before         => jsonb_build_object('age_eligibility_state', v_old),
    p_after          => jsonb_build_object('age_eligibility_state', p_new_state),
    p_reason         => p_reason,
    p_policy_id      => p_policy_id,
    p_policy_version => p_policy_version,
    p_correlation_id => p_correlation_id
  );
  return p_new_state;
end;
$$;

-- ---------------------------------------------------------------- evaluation
-- The decision function. Order matters: the hard block is checked FIRST, before any
-- declaration is credited.
create or replace function app.evaluate_age_eligibility(
  p_user_id          uuid,
  p_declared_dob     date,
  p_signal_source    app.age_signal_source default 'none',
  p_signal_type      text default null,
  p_signal_available app.age_signal_availability default 'not_requested',
  p_signal_meets_min boolean default null,   -- null unless a usable signal was returned
  p_signal_value     text default null,      -- stored only where policy permits
  p_signal_trusted   boolean default false,
  p_correlation_id   uuid default null
)
returns app.age_eligibility_state
language plpgsql
security definer
set search_path = app, policy, audit, pg_temp
as $$
declare
  v_user      app.users;
  v_policy    policy.resolved;
  v_req       policy.age_assurance_requirements;
  v_declared_age integer;
  v_target    app.age_eligibility_state;
  v_reason    text;
  v_store_value text;
begin
  select * into v_user from app.users where id = p_user_id for update;
  if v_user.id is null then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;

  v_policy := policy.resolve(v_user.jurisdiction_code);

  select * into v_req from policy.age_assurance_requirements
   where version_id = v_policy.policy_id;

  -- FAIL CLOSED: no configured combination means eligibility cannot be established here.
  if v_req.version_id is null then
    raise exception
      'no age-assurance requirement configured for % (CR-027): cannot establish eligibility',
      v_user.jurisdiction_code
      using errcode = 'restrict_violation';
  end if;

  -- Computed up front: the hard-block branch below does not reach the declared-age
  -- branch, and the evidence row still needs this value.
  if p_declared_dob is not null then
    v_declared_age := extract(year from age(p_declared_dob))::integer;
  end if;

  -- ---------------------------------------------------------------- record the signal
  -- Recorded whatever it says, including when nothing was available, because absence is
  -- itself a fact we may be asked about.
  v_store_value := case when v_req.platform_signal_storage_permitted then p_signal_value end;

  -- ---------------------------------------------------------------- 1. HARD BLOCK
  -- CR-027 decision D. A TRUSTED, AVAILABLE signal asserting the user does not meet the
  -- jurisdiction minimum blocks, regardless of what was declared. This is not equality
  -- against the declaration: only the signal's own assertion is consulted.
  if p_signal_trusted
     and p_signal_available = 'available'
     and p_signal_meets_min is false then
    v_target := 'ineligible';
    v_reason := 'trusted platform age signal asserts the user does not meet the '
                || 'jurisdiction minimum age (CR-027 decision D, hard block)';

  -- ---------------------------------------------------------------- 2. declared age
  elsif p_declared_dob is null and v_req.require_declared_dob then
    v_target := 'unknown';
    v_reason := 'declared date of birth required and not supplied';

  else
    if v_declared_age < v_policy.age_floor then
      v_target := 'ineligible';
      v_reason := 'declared age is below the jurisdiction minimum';

    -- ------------------------------------------------------------ 3. required signal
    -- Required WHEN AVAILABLE. An unavailable signal is NOT a negative signal: we
    -- continue through the configured policy (CR-027 decision D, second example).
    elsif v_req.platform_signal_required_when_available
          and p_signal_available = 'available'
          and p_signal_trusted
          and p_signal_meets_min is null then
      v_target := 'additional_required';
      v_reason := 'a trusted signal was available but returned no usable assertion';

    -- ------------------------------------------------------------ 4. account verification
    elsif v_req.require_account_verification and v_user.account_verified_at is null then
      v_target := 'additional_required';
      v_reason := 'account verification required and not completed';

    -- ------------------------------------------------------------ 5. universal step-up
    elsif v_req.require_step_up then
      v_target := 'additional_required';
      v_reason := 'jurisdiction policy requires stronger assurance for every user';

    else
      v_target := 'eligible';
      v_reason := 'configured evidence combination satisfied';
    end if;
  end if;

  -- ---------------------------------------------------------------- persist the signal
  insert into app.platform_age_signals (
    user_id, signal_source, signal_type, availability, returned_value,
    asserts_meets_minimum, trusted, evaluated_jurisdiction,
    policy_id, policy_version, eligibility_decision
  ) values (
    p_user_id, p_signal_source, coalesce(p_signal_type, 'none'), p_signal_available,
    v_store_value, case when p_signal_available = 'available' then p_signal_meets_min end,
    p_signal_trusted, v_user.jurisdiction_code,
    v_policy.policy_id, v_policy.policy_version, v_target
  );

  perform app.audit_write(
    p_event_type     => 'platform_age_signal.recorded',
    p_subject_type   => 'user',
    p_subject_id     => p_user_id::text,
    p_actor_type     => 'service',
    p_after          => jsonb_build_object(
                          'signal_source', p_signal_source,
                          'availability', p_signal_available,
                          'trusted', p_signal_trusted,
                          'decision', v_target),
    p_policy_id      => v_policy.policy_id,
    p_policy_version => v_policy.policy_version,
    p_correlation_id => p_correlation_id
  );

  -- ---------------------------------------------------------------- evidence
  if p_declared_dob is not null then
    insert into app.age_eligibility_evidence
      (user_id, method_class, satisfied, jurisdiction_code, policy_id, policy_version, detail_code)
    values (p_user_id, 'declared_dob', coalesce(v_declared_age >= v_policy.age_floor, false),
            v_user.jurisdiction_code, v_policy.policy_id, v_policy.policy_version,
            'declared_dob_evaluated');
  end if;

  if p_signal_available = 'available' then
    insert into app.age_eligibility_evidence
      (user_id, method_class, satisfied, jurisdiction_code, policy_id, policy_version, detail_code)
    values (p_user_id, 'platform_age_signal', coalesce(p_signal_meets_min, false),
            v_user.jurisdiction_code, v_policy.policy_id, v_policy.policy_version,
            'platform_signal_evaluated');
  end if;

  if v_user.account_verified_at is not null then
    insert into app.age_eligibility_evidence
      (user_id, method_class, satisfied, jurisdiction_code, policy_id, policy_version, detail_code)
    values (p_user_id, 'mobile_network', true,
            v_user.jurisdiction_code, v_policy.policy_id, v_policy.policy_version,
            'account_verification_present');
  end if;

  perform app.audit_write(
    p_event_type     => 'age_eligibility.evaluated',
    p_subject_type   => 'user',
    p_subject_id     => p_user_id::text,
    p_actor_type     => 'service',
    p_after          => jsonb_build_object('decision', v_target, 'reason', v_reason),
    p_policy_id      => v_policy.policy_id,
    p_policy_version => v_policy.policy_version,
    p_correlation_id => p_correlation_id
  );

  -- ---------------------------------------------------------------- apply
  if v_target <> v_user.age_eligibility_state then
    perform app.set_age_eligibility_state(
      p_user_id        => p_user_id,
      p_new_state      => v_target,
      p_actor_type     => 'service',
      p_policy_id      => v_policy.policy_id,
      p_policy_version => v_policy.policy_version,
      p_reason         => v_reason,
      p_correlation_id => p_correlation_id);
  end if;

  return v_target;
end;
$$;

-- Account verification is its own concept and its own write path. It must never set, or be
-- set by, age eligibility (CR-027).
create or replace function app.mark_account_verified(
  p_user_id        uuid,
  p_correlation_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = app, audit, pg_temp
as $$
begin
  update app.users
     set account_verified_at = coalesce(account_verified_at, now())
   where id = p_user_id;

  perform app.audit_write(
    p_event_type     => 'user.data_exported',  -- non-sensitive class; see note below
    p_subject_type   => 'user',
    p_subject_id     => p_user_id::text,
    p_actor_type     => 'service',
    p_after          => jsonb_build_object('account_verified', true),
    p_correlation_id => p_correlation_id);
end;
$$;

comment on function app.mark_account_verified is
  'Sets ONLY account_verified_at. It does not touch age_eligibility_state: eligibility is
   recomputed by app.evaluate_age_eligibility, which treats account verification as one
   input among the configured combination (CR-027).';

revoke all on function app.assert_age_transition_legal from public, anon, authenticated;
revoke all on function app.set_age_eligibility_state  from public, anon, authenticated;
revoke all on function app.evaluate_age_eligibility   from public, anon, authenticated;
revoke all on function app.mark_account_verified      from public, anon, authenticated;

-- ---------------------------------------------------------------- step-up gating
-- Biometric methods are reachable ONLY through step-up, and only where policy names them.
create or replace function app.step_up_permitted(
  p_user_id uuid,
  p_method_class policy.av_method_class
)
returns boolean
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $$
declare
  v_user   app.users;
  v_policy policy.resolved;
begin
  select * into v_user from app.users where id = p_user_id;
  if v_user.id is null then return false; end if;
  v_policy := policy.resolve(v_user.jurisdiction_code);

  -- The method must be permitted in this jurisdiction at all.
  if not exists (
    select 1 from policy.av_methods m
     where m.version_id = v_policy.policy_id
       and m.method_class = p_method_class
       and m.requirement in ('required', 'permitted')
  ) then
    return false;
  end if;

  -- And step-up is only reachable when the user actually needs it.
  return v_user.age_eligibility_state = 'additional_required';
end;
$$;

comment on function app.step_up_permitted is
  'CR-027: stronger assurance is not available on demand. It requires the user to be in
   additional_required AND the method to be permitted by jurisdiction policy. A biometric
   method additionally requires a live consent record, enforced in
   app.record_assurance_result.';

revoke all on function app.step_up_permitted from public, anon, authenticated;

commit;
