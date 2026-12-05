-- 0041_eligibility_records_declared_dob.sql
--
-- The eligibility engine keeps the date it was given.
--
-- CR-042. Forward-only (rule 53): 0018 is not edited. This replaces
-- `app.evaluate_age_eligibility` with the same body plus one call, so the
-- claimed date reaches `app.users.declared_birth_date` (0040) inside the
-- transaction that recorded the decision.
--
-- The body below is 0018's text, copied mechanically rather than retyped, with
-- the single added `perform` marked in place. Nothing else about the engine's
-- behaviour changes: the same policy resolution, the same hard block on a
-- trusted negative platform signal, the same evidence rows, the same audit.

begin;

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

  -- CR-042. THE CLAIMED DATE IS KEPT, in this transaction, beside the decision
  -- it produced. Before this it was discarded: the evidence row recorded only
  -- that a declared date had been evaluated, so `app.profiles.birth_date` had
  -- no source and `profile-upsert` stored 1900-01-01 — which put every new
  -- account outside every permitted age range and hid it from every feed.
  --
  -- It establishes nothing about age. The gate is still
  -- `app.users.age_eligibility_state`, decided above (rules 63, 64).
  perform app.record_declared_birth_date(p_user_id, p_declared_dob);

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

commit;
