-- 040_state_machine_authorization.sql
-- API authorization and state-transition tests.
--
-- These exist because of a gap this test file found: app.set_verification_state() used to
-- accept ANY transition, including rejected -> verified. The state column was
-- authoritative while the state MACHINE was not. Fixed forward in migration 0010.

\set ON_ERROR_STOP on

begin;

-- ---------------------------------------------------------------- fixtures
-- NOTE ON VERSION NUMBERING: this suite originally hardcoded `version 1`, which failed
-- when run against a database that already held a CA-ON policy version - discovered by
-- tests/ci/rollback_recovery.sh running it on a RESTORED database that already carried a
-- seeded version. That was a defect in the TEST, not the implementation: a suite must not
-- assume it is the only thing that has ever seeded policy. It now derives the next version
-- number and remembers what it created.
create temporary table t_pol (id uuid, version integer);

do $$
declare v_ver uuid; v_num integer;
begin
  select coalesce(max(version) + 1, 1) into v_num
    from policy.versions where jurisdiction_code = 'CA-ON';

  -- Supersede any version already in force BEFORE inserting: versions_one_in_force is a
  -- partial unique index, so two in-force versions cannot coexist even transiently.
  update policy.versions
     set effective_to = now() - interval '12 hours'
   where jurisdiction_code = 'CA-ON' and effective_to is null;

  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', v_num, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v_ver, 18, 19, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted'), (v_ver, 'biometric_match', 'permitted');

  insert into t_pol (id, version) values (v_ver, v_num);
end;
$$;

create or replace function pg_temp.new_user(p_state app.verification_state default 'unverified')
returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (v);
  insert into app.users (id, jurisdiction_code, verification_state, verified_at,
                         verification_policy_id, verification_policy_version)
  select v, 'CA-ON', p_state,
         case when p_state = 'verified' then now() end,
         case when p_state = 'verified' then pv.id end,
         case when p_state = 'verified' then pv.version end
    from t_pol pv;
  return v;
end;
$$;

create or replace function pg_temp.transition_fails(
  p_user uuid, p_to app.verification_state, p_actor audit.actor_type,
  p_reason text default 'test'
) returns boolean language plpgsql as $$
begin
  perform app.set_verification_state(
    p_user_id => p_user, p_new_state => p_to, p_actor_type => p_actor,
    p_reason => p_reason,
    p_policy_id => (select id from t_pol),
    p_policy_version => (select version from t_pol));
  return false;
exception when others then
  return true;
end;
$$;

-- ---------------------------------------------------------------- illegal transitions
do $$
declare u uuid;
begin
  -- Skipping assurance entirely.
  u := pg_temp.new_user('unverified');
  if not pg_temp.transition_fails(u, 'verified', 'service') then
    raise exception 'unverified -> verified was permitted: assurance can be skipped';
  end if;

  -- Rejecting someone who never attempted.
  u := pg_temp.new_user('unverified');
  if not pg_temp.transition_fails(u, 'rejected', 'service') then
    raise exception 'unverified -> rejected was permitted';
  end if;

  -- Clearing a rejection without passing a check.
  u := pg_temp.new_user('rejected');
  if not pg_temp.transition_fails(u, 'verified', 'service') then
    raise exception 'rejected -> verified was permitted: a rejection was cleared by fiat';
  end if;

  -- Leaving a verified user mid-attempt.
  u := pg_temp.new_user('verified');
  if not pg_temp.transition_fails(u, 'pending', 'service') then
    raise exception 'verified -> pending was permitted';
  end if;

  raise notice 'PASS: the four illegal transitions are all refused';
end;
$$;

-- ---------------------------------------------------------------- actor authorization
do $$
declare u uuid;
begin
  -- A USER may not verify themselves, even along a legal edge.
  u := pg_temp.new_user('pending');
  if not pg_temp.transition_fails(u, 'verified', 'user') then
    raise exception 'a user verified themselves (pending -> verified as actor_type user)';
  end if;

  -- A user may not fail themselves either.
  u := pg_temp.new_user('pending');
  if not pg_temp.transition_fails(u, 'rejected', 'user') then
    raise exception 'a user rejected themselves';
  end if;

  -- Overturning a verification is operator-only.
  u := pg_temp.new_user('verified');
  if not pg_temp.transition_fails(u, 'rejected', 'service') then
    raise exception 'the service overturned a verification; that is operator-only';
  end if;

  -- But a user MAY abandon their own attempt.
  u := pg_temp.new_user('pending');
  if pg_temp.transition_fails(u, 'unverified', 'user', 'abandoned by user') then
    raise exception 'a user could not abandon their own attempt';
  end if;

  raise notice 'PASS: actor type is enforced per edge, not merely per state';
end;
$$;

-- ---------------------------------------------------------------- legal path
do $$
declare u uuid; v_state app.verification_state;
begin
  u := pg_temp.new_user('unverified');
  perform app.set_verification_state(u, 'pending', 'service');
  perform app.set_verification_state(u, 'verified', 'service', null,
    (select id from t_pol), (select version from t_pol),
    'assurance passed');

  select verification_state into v_state from app.users where id = u;
  if v_state <> 'verified' then
    raise exception 'the legal path unverified -> pending -> verified did not complete';
  end if;
  -- CHANGED BY CR-027. This previously asserted that a `verified` user IS interactive.
  -- That encoded the OLD gate. Interaction is now gated on AGE ELIGIBILITY, so completing
  -- the assurance-attempt machine must NOT by itself make a user interactive -- and
  -- asserting that is strictly stronger than what this line used to check.
  if app.is_interactive(u) then
    raise exception
      'completing the assurance-attempt machine made the user interactive; the gate is age eligibility (CR-027)';
  end if;

  -- Idempotent, and no audit noise.
  perform app.set_verification_state(u, 'verified', 'service', null,
    (select id from t_pol), (select version from t_pol));
  if (select count(*) from audit.events
       where subject_id = u::text and event_type = 'verification_state.changed') <> 2 then
    raise exception 'a no-op transition produced an audit row';
  end if;

  raise notice 'PASS: the legal path completes and no-op transitions are silent';
end;
$$;

-- ---------------------------------------------------------------- reason requirement
do $$
declare u uuid;
begin
  u := pg_temp.new_user('verified');
  -- Revoking a verification without a stated reason must fail.
  begin
    perform app.set_verification_state(
      p_user_id => u, p_new_state => 'unverified', p_actor_type => 'operator');
    raise exception 'a verification was revoked without a reason';
  exception
    when restrict_violation then null;
  end;

  -- With a reason it succeeds and the reason is in the ledger.
  perform app.set_verification_state(
    p_user_id => u, p_new_state => 'unverified', p_actor_type => 'operator',
    p_reason => 'identity dispute, ticket 1234');

  if not exists (
    select 1 from audit.events
     where subject_id = u::text
       and event_type = 'verification_state.changed'
       and reason = 'identity dispute, ticket 1234'
  ) then
    raise exception 'the revocation reason was not recorded in the ledger';
  end if;

  raise notice 'PASS: revoking a verification requires a reason, and it is audited';
end;
$$;

-- ---------------------------------------------------------------- operator accountability
do $$
begin
  -- An operator-initiated sensitive audit event without a reason is refused outright.
  begin
    perform app.audit_write(
      p_event_type   => 'policy.row_changed',
      p_subject_type => 'test',
      p_subject_id   => 'x',
      p_actor_type   => 'operator');
    raise exception 'an operator sensitive event was accepted with no reason';
  exception when restrict_violation then null;
  end;

  -- A non-sensitive event does not require one.
  perform app.audit_write(
    p_event_type   => 'user.data_exported',
    p_subject_type => 'test',
    p_subject_id   => 'y',
    p_actor_type   => 'service');

  raise notice 'PASS: operator-initiated sensitive events require a reason';
end;
$$;

-- ---------------------------------------------------------------- date plan confirmation
do $$
declare
  a uuid; b uuid; v_conv uuid; v_conn uuid; v_plan uuid; o1 uuid; o2 uuid; v_sel uuid;
begin
  a := pg_temp.new_user('verified');
  b := pg_temp.new_user('verified');

  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id)
  values (v_conv, a), (v_conv, b);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(a,b), greatest(a,b), v_conv) returning id into v_conn;
  insert into app.date_plans (connection_id, conversation_id, created_by)
  values (v_conn, v_conv, a) returning id into v_plan;
  insert into app.date_plan_options
    (plan_id, proposed_by, sort_order, venue_name, venue_jurisdiction_code, date_type)
  values (v_plan, a, 1, 'Venue One', 'CA-ON', 'coffee') returning id into o1;
  insert into app.date_plan_options
    (plan_id, proposed_by, sort_order, venue_name, venue_jurisdiction_code, date_type)
  values (v_plan, b, 2, 'Venue Two', 'CA-ON', 'drinks') returning id into o2;

  -- One vote is not agreement.
  insert into app.date_plan_option_votes (option_id, user_id) values (o1, a);
  if app.try_confirm_date_plan(v_plan) is not null then
    raise exception 'a plan confirmed on a single vote (rule 17)';
  end if;

  -- Votes for DIFFERENT options are not agreement either.
  insert into app.date_plan_option_votes (option_id, user_id) values (o2, b);
  if app.try_confirm_date_plan(v_plan) is not null then
    raise exception 'a plan confirmed on votes for different options';
  end if;

  -- Both on the same option confirms.
  insert into app.date_plan_option_votes (option_id, user_id) values (o1, b);
  v_sel := app.try_confirm_date_plan(v_plan);
  if v_sel is distinct from o1 then
    raise exception 'the plan did not confirm on mutual agreement';
  end if;

  -- Idempotent.
  if app.try_confirm_date_plan(v_plan) is distinct from o1 then
    raise exception 'confirmation is not idempotent';
  end if;

  -- The scope is immutable (rule 16).
  begin
    update app.conversations set scope = 'temporary_match' where id = v_conv;
    raise exception 'a conversation scope was mutated';
  exception when restrict_violation then null;
  end;

  raise notice 'PASS: a plan confirms only on mutual agreement; conversation scope is immutable';
end;
$$;

rollback;
