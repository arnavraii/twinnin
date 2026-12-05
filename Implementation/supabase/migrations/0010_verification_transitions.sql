-- 0010_verification_transitions.sql
-- Verification state TRANSITIONS, not just states.
--
-- Gap found while writing the API authorization tests: app.set_verification_state()
-- accepted any transition, including rejected -> verified and verified -> pending. The
-- state column was authoritative but the state MACHINE was not, which is exactly the
-- class of defect rule 42 exists to prevent — "RLS can say who may write a row, not
-- whether a transition is legal".
--
-- Fixed forward, per the M5 continuation instruction. Spec: FDD E1 / TDD E1.

begin;

create table app.verification_transitions (
  from_state   app.verification_state not null,
  to_state     app.verification_state not null,
  -- who may cause it. A user may abandon; only the service may verify.
  actor_types  audit.actor_type[] not null,
  rationale    text not null,
  primary key (from_state, to_state),
  constraint transitions_not_self check (from_state <> to_state)
);

comment on table app.verification_transitions is
  'The legal state machine. A transition absent from this table is rejected, so the
   default for anything unanticipated is refusal rather than permission.';

insert into app.verification_transitions (from_state, to_state, actor_types, rationale) values
  ('unverified', 'pending',
   array['service','user']::audit.actor_type[],
   'An assurance attempt has started'),

  ('pending', 'verified',
   array['service']::audit.actor_type[],
   'Assurance passed. Service only: a user never verifies themselves'),

  ('pending', 'rejected',
   array['service']::audit.actor_type[],
   'Assurance failed'),

  ('pending', 'unverified',
   array['service','user']::audit.actor_type[],
   'Attempt abandoned, inconclusive or expired. Returns to the start so the user may retry'),

  ('rejected', 'pending',
   array['service','operator']::audit.actor_type[],
   'A new attempt after a failure, or an operator-permitted retry. Note it goes to
    PENDING, never straight to verified: a rejection is cleared by passing, not by fiat'),

  ('verified', 'unverified',
   array['service','operator']::audit.actor_type[],
   'Verification revoked — consent withdrawal where policy requires it, or an operator
    action. Re-verification is required'),

  ('verified', 'rejected',
   array['operator']::audit.actor_type[],
   'Verification overturned on review, e.g. detected fraud. Operator only, reason required');

-- Deliberately ABSENT, and each absence is a decision:
--   unverified -> verified   : skips assurance entirely
--   unverified -> rejected   : rejects someone who never attempted
--   rejected   -> verified   : clears a rejection without passing a check
--   verified   -> pending    : would leave a verified user mid-attempt; revoke first

create or replace function app.assert_transition_legal(
  p_from       app.verification_state,
  p_to         app.verification_state,
  p_actor_type audit.actor_type
)
returns void
language plpgsql
stable
set search_path = app, pg_temp
as $$
declare
  v_allowed audit.actor_type[];
begin
  select actor_types into v_allowed
    from app.verification_transitions
   where from_state = p_from and to_state = p_to;

  if v_allowed is null then
    raise exception 'illegal verification transition: % -> %', p_from, p_to
      using errcode = 'restrict_violation';
  end if;

  if not (p_actor_type = any (v_allowed)) then
    raise exception
      'actor type % may not cause the transition % -> %', p_actor_type, p_from, p_to
      using errcode = 'restrict_violation';
  end if;
end;
$$;

-- Replace the setter so the machine is enforced at the only write path.
create or replace function app.set_verification_state(
  p_user_id         uuid,
  p_new_state       app.verification_state,
  p_actor_type      audit.actor_type,
  p_actor_id        uuid default null,
  p_policy_id       uuid default null,
  p_policy_version  integer default null,
  p_reason          text default null,
  p_correlation_id  uuid default null
)
returns app.verification_state
language plpgsql
security definer
set search_path = app, audit, policy, pg_temp
as $$
declare
  v_old app.verification_state;
begin
  select verification_state into v_old
    from app.users where id = p_user_id for update;

  if v_old is null then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;

  if v_old = p_new_state then
    return v_old;  -- idempotent, and no audit noise
  end if;

  -- NEW: the transition must be legal, and this actor must be allowed to cause it.
  perform app.assert_transition_legal(v_old, p_new_state, p_actor_type);

  -- A verified state must name the policy it was decided under (FDD E4).
  if p_new_state = 'verified' and (p_policy_id is null or p_policy_version is null) then
    raise exception 'verification to verified requires a policy id and version'
      using errcode = 'restrict_violation';
  end if;

  -- Overturning a verification is consequential enough to require a stated reason.
  if v_old = 'verified' and coalesce(p_reason, '') = '' then
    raise exception 'revoking or overturning a verification requires a reason'
      using errcode = 'restrict_violation';
  end if;

  update app.users
     set verification_state = p_new_state,
         verified_at = case when p_new_state = 'verified' then now() else null end,
         verification_policy_id = case when p_new_state = 'verified'
                                       then p_policy_id else verification_policy_id end,
         verification_policy_version = case when p_new_state = 'verified'
                                       then p_policy_version else verification_policy_version end
   where id = p_user_id;

  perform app.audit_write(
    p_event_type     => 'verification_state.changed',
    p_subject_type   => 'user',
    p_subject_id     => p_user_id::text,
    p_actor_type     => p_actor_type,
    p_actor_id       => p_actor_id,
    p_before         => jsonb_build_object('verification_state', v_old),
    p_after          => jsonb_build_object('verification_state', p_new_state),
    p_reason         => p_reason,
    p_policy_id      => p_policy_id,
    p_policy_version => p_policy_version,
    p_correlation_id => p_correlation_id
  );

  return p_new_state;
end;
$$;

revoke all on function app.set_verification_state from public, anon, authenticated;
revoke all on function app.assert_transition_legal from public, anon, authenticated;

alter table app.verification_transitions enable row level security;
-- No policies: the state machine is not client-readable. Knowing the machine is harmless,
-- but nothing in the client needs it, and the default is refusal.

commit;
