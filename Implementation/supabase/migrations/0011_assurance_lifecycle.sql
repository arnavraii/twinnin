-- 0011_assurance_lifecycle.sql
-- Consent withdrawal, the destruction workflow, and the result recorder updated for the
-- verification state machine introduced in 0010.
--
-- Spec: FDD E5 / TDD E7, rules 12, 46. D-M5-14.
--
-- Forward-only: 0006's app.record_assurance_result is replaced here rather than edited,
-- because 0010 made unverified -> verified an illegal transition and 0006's version
-- attempted exactly that. The old behaviour was wrong: a result cannot arrive for an
-- attempt that never started.

begin;

-- ---------------------------------------------------------------- withdrawal policy
-- Does withdrawing biometric consent revoke an existing verification? That is a
-- jurisdictional question, so it is policy data (rule 7), not a code conditional.
create table policy.consent_rules (
  version_id uuid primary key references policy.versions(id) on delete cascade,
  withdrawal_revokes_verification boolean not null,
  -- how long after withdrawal the artefact must be gone
  withdrawal_destruction_sla interval not null default interval '24 hours',
  notes text
);

comment on table policy.consent_rules is
  'Whether consent withdrawal revokes an existing verification differs by regime: the
   verification RESULT is a derived, non-reversible fact, but some regimes treat continued
   reliance on it as continued processing. Configured per policy version.';

create trigger consent_rules_bump_token
  after insert or update or delete on policy.consent_rules
  for each statement execute function policy.bump_cache_token();

alter table policy.consent_rules enable row level security;

-- ---------------------------------------------------------------- withdrawal
create or replace function app.withdraw_assurance_consent(
  p_user_id        uuid,
  p_method_class   policy.av_method_class,
  p_actor_type     audit.actor_type default 'user',
  p_actor_id       uuid default null,
  p_correlation_id uuid default null
)
returns integer
language plpgsql
security definer
set search_path = app, policy, audit, pg_temp
as $$
declare
  v_user     app.users;
  v_policy   policy.resolved;
  v_revokes  boolean;
  v_sla      interval;
  v_count    integer := 0;
  v_consent  record;
begin
  select * into v_user from app.users where id = p_user_id for update;
  if v_user.id is null then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;

  -- WITHDRAWAL IS NEVER BLOCKED. If policy cannot be resolved we still withdraw and
  -- still destroy; we simply take the user-protective branch on revocation. This is the
  -- one place where failing closed would mean failing the user: refusing a withdrawal
  -- because configuration is missing would be the worse outcome.
  begin
    v_policy := policy.resolve(v_user.jurisdiction_code);
    select cr.withdrawal_revokes_verification, cr.withdrawal_destruction_sla
      into v_revokes, v_sla
      from policy.consent_rules cr
     where cr.version_id = v_policy.policy_id;
  exception when others then
    v_revokes := null;
    v_sla := null;
  end;

  -- Undefined policy => the privacy-protective choice, not the convenient one.
  v_revokes := coalesce(v_revokes, true);
  v_sla := coalesce(v_sla, interval '24 hours');

  for v_consent in
    select c.id from app.assurance_consents c
     where c.user_id = p_user_id
       and c.method_class = p_method_class
       and c.withdrawn_at is null
     for update
  loop
    update app.assurance_consents
       set withdrawn_at = now()
     where id = v_consent.id;

    perform app.audit_write(
      p_event_type     => 'assurance.consent_withdrawn',
      p_subject_type   => 'user',
      p_subject_id     => p_user_id::text,
      p_actor_type     => p_actor_type,
      p_actor_id       => coalesce(p_actor_id, p_user_id),
      p_before         => jsonb_build_object('method_class', p_method_class,
                                             'withdrawn_at', null),
      p_after          => jsonb_build_object('method_class', p_method_class,
                                             'withdrawn_at', now()),
      p_reason         => 'consent withdrawn by ' || p_actor_type,
      p_policy_id      => v_policy.policy_id,
      p_policy_version => v_policy.policy_version,
      p_correlation_id => p_correlation_id
    );
    v_count := v_count + 1;
  end loop;

  if v_count = 0 then
    return 0;  -- idempotent: nothing live to withdraw
  end if;

  -- Withdrawal brings every artefact for that method forward to the SLA, whatever its
  -- original schedule. A withdrawn consent cannot leave an artefact sitting on a
  -- 30-day clock.
  update app.assurance_results r
     set artefact_destroy_due_at = least(r.artefact_destroy_due_at, now() + v_sla)
   where r.user_id = p_user_id
     and r.method_class = p_method_class
     and r.artefact_destroyed_at is null
     and r.artefact_custody <> 'none_captured';

  -- Revoke verification where policy requires it (or where policy is undefined).
  if v_revokes and v_user.verification_state = 'verified' then
    perform app.set_verification_state(
      p_user_id        => p_user_id,
      p_new_state      => 'unverified',
      p_actor_type     => 'service',
      p_reason         => 'biometric consent withdrawn; verification revoked per policy',
      p_correlation_id => p_correlation_id
    );
  end if;

  return v_count;
end;
$$;

revoke all on function app.withdraw_assurance_consent from public, anon, authenticated;

-- ---------------------------------------------------------------- destruction workflow
-- Destruction is a workflow, not a flag: requested -> confirmed, with the provider in
-- between. An unconfirmed request is a compliance exposure, so it is visible.
alter table app.assurance_results
  add column destruction_requested_at timestamptz,
  add column destruction_attempts smallint not null default 0,
  add column destruction_last_error_code text;

comment on column app.assurance_results.destruction_last_error_code is
  'Error CODE only, never a provider message: a provider payload can echo back the
   artefact or a credential (rule 50).';

create or replace function app.request_artefact_destruction(
  p_result_id      uuid,
  p_correlation_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = app, audit, pg_temp
as $$
begin
  update app.assurance_results
     set destruction_requested_at = coalesce(destruction_requested_at, now()),
         destruction_attempts = destruction_attempts + 1
   where id = p_result_id
     and artefact_destroyed_at is null
     and artefact_custody <> 'none_captured';
end;
$$;

create or replace function app.record_destruction_failure(
  p_result_id  uuid,
  p_error_code text
)
returns void
language plpgsql
security definer
set search_path = app, pg_temp
as $$
begin
  if p_error_code ~ '[^a-z0-9_.-]' then
    raise exception 'destruction error must be a code, not a message (rule 50)'
      using errcode = 'restrict_violation';
  end if;
  update app.assurance_results
     set destruction_last_error_code = p_error_code
   where id = p_result_id;
end;
$$;

revoke all on function app.request_artefact_destruction from public, anon, authenticated;
revoke all on function app.record_destruction_failure from public, anon, authenticated;

-- The work queue: artefacts due for destruction, soonest first.
create or replace view app.assurance_destruction_due as
  select id, user_id, method_class, artefact_custody, provider_ref,
         artefact_destroy_due_at, destruction_requested_at, destruction_attempts,
         destruction_last_error_code
    from app.assurance_results
   where artefact_destroyed_at is null
     and artefact_custody <> 'none_captured'
     and artefact_destroy_due_at <= now() + interval '1 hour';

revoke all on app.assurance_destruction_due from anon, authenticated;

-- ---------------------------------------------------------------- result recorder
-- Replaces 0006's version. Two changes:
--   1. The user is moved through 'pending' when a result arrives for an attempt that was
--      never marked started, so the state machine from 0010 is respected.
--   2. A destruction request is raised immediately for artefact-producing methods, rather
--      than waiting for the due date — the shortest viable window, per FDD E5.
create or replace function app.record_assurance_result(
  p_user_id          uuid,
  p_method_class     policy.av_method_class,
  p_outcome          app.assurance_outcome,
  p_artefact_custody app.artefact_custody,
  p_provider_ref     text default null,
  p_destroy_due_at   timestamptz default null,
  p_correlation_id   uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = app, policy, audit, pg_temp
as $$
declare
  v_user     app.users;
  v_policy   policy.resolved;
  v_consent  uuid;
  v_result   uuid;
  v_target   app.verification_state;
begin
  select * into v_user from app.users where id = p_user_id for update;
  if v_user.id is null then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;

  v_policy := policy.resolve(v_user.jurisdiction_code);

  if not exists (
    select 1 from policy.av_methods m
     where m.version_id = v_policy.policy_id
       and m.method_class = p_method_class
       and m.requirement in ('required', 'permitted')
  ) then
    raise exception 'assurance method % is not permitted in %',
      p_method_class, v_user.jurisdiction_code
      using errcode = 'restrict_violation';
  end if;

  if p_method_class in ('biometric_estimation', 'biometric_match') then
    select c.id into v_consent
      from app.assurance_consents c
     where c.user_id = p_user_id
       and c.method_class = p_method_class
       and c.withdrawn_at is null
     order by c.granted_at desc
     limit 1;

    if v_consent is null then
      raise exception
        'no live consent for biometric method % (rule 12; BIPA/CUBI/Law 25)', p_method_class
        using errcode = 'restrict_violation';
    end if;
  end if;

  insert into app.assurance_results (
    user_id, method_class, outcome, jurisdiction_code,
    policy_id, policy_version, artefact_custody, provider_ref,
    artefact_destroy_due_at, consent_id
  ) values (
    p_user_id, p_method_class, p_outcome, v_user.jurisdiction_code,
    v_policy.policy_id, v_policy.policy_version, p_artefact_custody, p_provider_ref,
    p_destroy_due_at, v_consent
  )
  returning id into v_result;

  perform app.audit_write(
    p_event_type     => 'assurance.result_recorded',
    p_subject_type   => 'user',
    p_subject_id     => p_user_id::text,
    p_actor_type     => 'service',
    p_after          => jsonb_build_object(
                          'method_class', p_method_class,
                          'outcome', p_outcome,
                          'artefact_custody', p_artefact_custody),
    p_policy_id      => v_policy.policy_id,
    p_policy_version => v_policy.policy_version,
    p_correlation_id => p_correlation_id
  );

  -- Respect the state machine: a result implies an attempt, so pass through pending.
  if v_user.verification_state = 'unverified' then
    perform app.set_verification_state(
      p_user_id => p_user_id, p_new_state => 'pending', p_actor_type => 'service',
      p_reason => 'result received for an unstarted attempt',
      p_correlation_id => p_correlation_id);
  end if;

  v_target := case p_outcome
                when 'passed' then 'verified'::app.verification_state
                when 'failed' then 'rejected'::app.verification_state
                else 'unverified'::app.verification_state
              end;

  perform app.set_verification_state(
    p_user_id        => p_user_id,
    p_new_state      => v_target,
    p_actor_type     => 'service',
    p_policy_id      => v_policy.policy_id,
    p_policy_version => v_policy.policy_version,
    p_reason         => 'assurance outcome: ' || p_outcome,
    p_correlation_id => p_correlation_id
  );

  -- Ask for destruction now. The artefact has served its purpose the moment the decision
  -- is recorded; waiting until the due date keeps it alive for no reason.
  if p_artefact_custody <> 'none_captured' then
    perform app.request_artefact_destruction(v_result, p_correlation_id);
  end if;

  return v_result;
end;
$$;

revoke all on function app.record_assurance_result from public, anon, authenticated;

commit;
