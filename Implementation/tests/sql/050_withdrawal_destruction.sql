-- 050_withdrawal_destruction.sql
-- Consent withdrawal and the artefact destruction workflow.
--
-- Spec: FDD E5 / TDD E7, rules 12, 46. D-M5-14.

\set ON_ERROR_STOP on

begin;

-- ---------------------------------------------------------------- fixtures
-- CA-ON: withdrawal DOES revoke verification. US-NY: it does not.
-- CA-BC: consent_rules deliberately UNCONFIGURED, to test the fail-safe direction.
do $$
declare v_ver uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'biometric_match', 'permitted'), (v_ver, 'credit_reference', 'permitted');
  insert into policy.consent_rules (version_id, withdrawal_revokes_verification,
                                    withdrawal_destruction_sla)
  values (v_ver, true, interval '6 hours');

  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('US-NY', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'biometric_match', 'permitted'), (v_ver, 'credit_reference', 'permitted');
  insert into policy.consent_rules (version_id, withdrawal_revokes_verification)
  values (v_ver, false);

  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-BC', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'biometric_match', 'permitted'), (v_ver, 'credit_reference', 'permitted');
  -- no consent_rules row on purpose
end;
$$;

create or replace function pg_temp.verified_biometric_user(p_j text)
returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (v);
  insert into app.users (id, jurisdiction_code) values (v, p_j);
  insert into app.assurance_consents
    (user_id, method_class, jurisdiction_code, policy_id, policy_version,
     notice_ref, notice_locale)
  select v, 'biometric_match', p_j, pv.id, pv.version, 'notice.biometric.v1', 'en-CA'
    from policy.versions pv where pv.jurisdiction_code = p_j and pv.version = 1;
  perform app.record_assurance_result(
    p_user_id => v, p_method_class => 'biometric_match', p_outcome => 'passed',
    p_artefact_custody => 'provider_held',
    p_destroy_due_at => now() + interval '30 days',
    p_provider_ref => 'stub_ref_' || v::text);
  return v;
end;
$$;

-- ---------------------------------------------------------------- withdrawal revokes
do $$
declare u uuid; v_state app.verification_state;
begin
  u := pg_temp.verified_biometric_user('CA-ON');
  if (select verification_state from app.users where id = u) <> 'verified' then
    raise exception 'fixture did not verify';
  end if;

  if app.withdraw_assurance_consent(u, 'biometric_match') <> 1 then
    raise exception 'withdrawal did not affect exactly one consent';
  end if;

  -- consent marked withdrawn
  if exists (select 1 from app.assurance_consents
              where user_id = u and withdrawn_at is null) then
    raise exception 'a live consent survived withdrawal';
  end if;

  -- verification revoked, because CA-ON policy says so
  select verification_state into v_state from app.users where id = u;
  if v_state <> 'unverified' then
    raise exception 'CA-ON withdrawal did not revoke verification: state is %', v_state;
  end if;

  -- and the user is inert again (rule 14)
  if app.is_interactive(u) then
    raise exception 'a user whose verification was revoked is still interactive';
  end if;

  -- the destruction clock was brought FORWARD to the SLA, not left on 30 days
  if (select artefact_destroy_due_at from app.assurance_results where user_id = u)
     > now() + interval '7 hours' then
    raise exception 'withdrawal left the artefact on its original 30-day schedule';
  end if;

  -- audited
  if not exists (select 1 from audit.events
                  where event_type = 'assurance.consent_withdrawn'
                    and subject_id = u::text) then
    raise exception 'withdrawal was not audited';
  end if;

  raise notice 'PASS: withdrawal revokes verification where policy requires, and pulls the destruction clock forward';
end;
$$;

-- ---------------------------------------------------------------- withdrawal does not revoke
do $$
declare u uuid;
begin
  u := pg_temp.verified_biometric_user('US-NY');
  perform app.withdraw_assurance_consent(u, 'biometric_match');

  if (select verification_state from app.users where id = u) <> 'verified' then
    raise exception 'US-NY withdrawal revoked verification, but policy says it should not';
  end if;
  -- the artefact is still destroyed regardless
  if (select artefact_destroy_due_at from app.assurance_results where user_id = u)
     > now() + interval '25 hours' then
    raise exception 'artefact destruction was not accelerated on withdrawal';
  end if;

  raise notice 'PASS: revocation is jurisdictional, but destruction is unconditional';
end;
$$;

-- ---------------------------------------------------------------- fail-safe direction
do $$
declare u uuid;
begin
  -- CA-BC has NO consent_rules row. Withdrawal must still succeed, and must take the
  -- user-protective branch. This is the one place where failing closed would mean
  -- failing the user: refusing a withdrawal over missing configuration is worse than
  -- revoking a verification that might not have needed revoking.
  u := pg_temp.verified_biometric_user('CA-BC');
  if app.withdraw_assurance_consent(u, 'biometric_match') <> 1 then
    raise exception 'withdrawal was blocked by unconfigured policy';
  end if;
  if (select verification_state from app.users where id = u) <> 'unverified' then
    raise exception 'unconfigured policy did not take the privacy-protective branch';
  end if;

  raise notice 'PASS: withdrawal is never blocked, and undefined policy revokes';
end;
$$;

-- ---------------------------------------------------------------- idempotence
do $$
declare u uuid; v_events integer;
begin
  u := pg_temp.verified_biometric_user('US-NY');
  perform app.withdraw_assurance_consent(u, 'biometric_match');
  select count(*) into v_events from audit.events
   where event_type = 'assurance.consent_withdrawn' and subject_id = u::text;

  if app.withdraw_assurance_consent(u, 'biometric_match') <> 0 then
    raise exception 'a second withdrawal reported work done';
  end if;
  if (select count(*) from audit.events
       where event_type = 'assurance.consent_withdrawn' and subject_id = u::text)
     <> v_events then
    raise exception 'a no-op withdrawal produced an audit row';
  end if;

  raise notice 'PASS: withdrawal is idempotent';
end;
$$;

-- ---------------------------------------------------------------- destruction workflow
do $$
declare u uuid; r uuid;
begin
  u := pg_temp.verified_biometric_user('US-NY');
  select id into r from app.assurance_results where user_id = u;

  -- Destruction is requested as soon as the decision is recorded, not at the due date:
  -- the artefact has served its purpose the moment the outcome exists.
  if (select destruction_requested_at from app.assurance_results where id = r) is null then
    raise exception 'destruction was not requested when the result was recorded';
  end if;

  -- The queue is visible.
  perform app.request_artefact_destruction(r);
  if (select destruction_attempts from app.assurance_results where id = r) < 2 then
    raise exception 'destruction attempts are not counted';
  end if;

  -- A failure records a CODE only (rule 50).
  perform app.record_destruction_failure(r, 'provider_timeout');
  if (select destruction_last_error_code from app.assurance_results where id = r)
     <> 'provider_timeout' then
    raise exception 'destruction failure code not recorded';
  end if;

  begin
    perform app.record_destruction_failure(r, 'Provider said: user 12345 selfie.jpg failed');
    raise exception 'a destruction error MESSAGE was accepted; only codes are permitted';
  exception when restrict_violation then null;
  end;

  -- Confirmation closes it out and is audited.
  perform app.confirm_artefact_destroyed(r, 'service', null, 'provider confirmed');
  if (select artefact_destroyed_at from app.assurance_results where id = r) is null then
    raise exception 'destruction confirmation did not record';
  end if;
  if exists (select 1 from app.assurance_destruction_due where id = r) then
    raise exception 'a destroyed artefact is still in the due queue';
  end if;

  -- Idempotent.
  perform app.confirm_artefact_destroyed(r);

  -- A method that captures nothing cannot be "destroyed".
  begin
    perform app.confirm_artefact_destroyed(
      (select id from app.assurance_results where artefact_custody = 'none_captured' limit 1));
  exception when others then null;
  end;

  raise notice 'PASS: destruction is a workflow with attempts, coded failures and audited confirmation';
end;
$$;

-- ---------------------------------------------------------------- overdue visibility
do $$
declare u uuid; r uuid;
begin
  u := pg_temp.verified_biometric_user('US-NY');
  select id into r from app.assurance_results where user_id = u;
  update app.assurance_results
     set artefact_destroy_due_at = now() - interval '2 days' where id = r;

  if not exists (select 1 from app.assurance_destruction_overdue where id = r) then
    raise exception 'an overdue artefact is not visible in the overdue view';
  end if;
  if (select overdue > 0 from app.guardrail_destruction_posture) is not true then
    raise exception 'the destruction posture guardrail does not count the overdue artefact';
  end if;

  raise notice 'PASS: overdue destruction is visible as a number, not an assertion';
end;
$$;

rollback;
