-- 0057_date_planning_domain.sql
-- M9-A. The write paths: create, propose, vote, acknowledge, confirm, cancel — and the
-- read projection the client renders from.
--
-- Spec: FDD 5.12 / A5 / B4, M1 DT-01..DT-13, DT-19. Rules 6, 16, 17, 33, 45, 78.
--
-- AUTHORIZATION IS THE SAME GATE CHAT AND CALLS USE: a persistent, open conversation, the
-- caller a participant, an ACTIVE connection, both participants interaction-eligible, and
-- the pair not blocked (rule 16). `app.conversation_send_eligibility` already answers
-- exactly that question and re-checks it LIVE on every call, so date planning asks it
-- rather than growing a second opinion that could drift from the first.

begin;

-- ---------------------------------------------------------------- shared precondition
create or replace function app.date_plan_eligibility(
  p_actor           uuid,
  p_conversation_id uuid
)
returns table (permitted boolean, reason text, counterparty_id uuid, connection_id uuid)
language sql
stable
security definer
set search_path = app, pg_temp
as $$
  select * from app.conversation_send_eligibility(p_actor, p_conversation_id);
$$;

comment on function app.date_plan_eligibility(uuid, uuid) is
  'Date planning requires a persistent conversation AND an active connection (rule 16).
   Delegates to the chat gate deliberately: one answer, re-checked live, rather than two
   that can disagree.';

revoke all on function app.date_plan_eligibility(uuid, uuid)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- create
create or replace function app.create_date_plan(
  p_actor           uuid,
  p_conversation_id uuid
)
returns table (plan_id uuid, created boolean)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_elig record;
  v_existing uuid;
  v_plan uuid;
begin
  select * into v_elig from app.date_plan_eligibility(p_actor, p_conversation_id);
  if not v_elig.permitted then
    raise exception 'date plan refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;

  -- ONE OPEN PLAN PER CONNECTION. Two live plans would make "the date" ambiguous on every
  -- surface, and a second one is almost always a tap that happened twice. Returning the
  -- existing plan with created = false keeps the call idempotent rather than erroring on a
  -- retry (the same shape `start_call` uses).
  select id into v_existing
    from app.date_plans
   where connection_id = v_elig.connection_id
     and cancelled_at is null
     and confirmed_at is null
   order by created_at desc
   limit 1;

  if v_existing is not null then
    return query select v_existing, false;
    return;
  end if;

  insert into app.date_plans (connection_id, conversation_id, created_by)
  values (v_elig.connection_id, p_conversation_id, p_actor)
  returning id into v_plan;

  return query select v_plan, true;
end;
$fn$;

revoke all on function app.create_date_plan(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- propose an option
create or replace function app.add_date_option(
  p_actor     uuid,
  p_plan_id   uuid,
  p_venue_id  uuid,
  p_date_type text,
  p_when      timestamptz,
  p_note      text default null
)
returns table (
  option_id        uuid,
  eligible         boolean,
  reason           text,
  minimum_age      smallint,
  requires_cross_border boolean
)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_plan  app.date_plans;
  v_elig  record;
  v_gate  record;
  v_other uuid;
  v_sort  smallint;
  v_id    uuid;
begin
  select * into v_plan from app.date_plans where id = p_plan_id for update;
  if v_plan.id is null then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;

  select * into v_elig from app.date_plan_eligibility(p_actor, v_plan.conversation_id);
  if not v_elig.permitted then
    raise exception 'date plan refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;

  if v_plan.cancelled_at is not null then
    raise exception 'the plan is cancelled' using errcode = 'invalid_parameter_value';
  end if;
  if v_plan.confirmed_at is not null then
    raise exception 'the plan is confirmed' using errcode = 'invalid_parameter_value';
  end if;
  if p_when is null or p_when <= now() then
    raise exception 'a date option must be in the future' using errcode = 'invalid_parameter_value';
  end if;

  v_other := v_elig.counterparty_id;

  -- GATED AT INSERT, and the answer is SNAPSHOT rather than recomputed for display, so the
  -- surface and the decision agree. It is re-evaluated at confirmation (D-M9-02).
  select * into v_gate
    from app.evaluate_date_option(p_venue_id, p_date_type, p_when, p_actor, v_other);

  if v_gate.reason in ('unknown_venue', 'unknown_date_type') then
    raise exception '%', v_gate.reason using errcode = 'invalid_parameter_value';
  end if;

  select coalesce(max(sort_order), 0) + 1 into v_sort
    from app.date_plan_options where plan_id = p_plan_id;

  -- ADDING AN OPTION NEVER INVALIDATES VOTES ON OTHERS (FDD B4). There is no delete and no
  -- update of a sibling here, deliberately: the only thing this does is insert.
  insert into app.date_plan_options (
    plan_id, proposed_by, sort_order, venue_id, venue_ref, venue_name,
    venue_jurisdiction_code, date_type, proposed_at, note,
    gate_policy_id, gate_minimum_age, gate_eligible, gate_reason, gated_at,
    requires_cross_border
  )
  select p_plan_id, p_actor, v_sort, v.id, v.id::text, v.name,
         v.jurisdiction_code, p_date_type, p_when, nullif(btrim(coalesce(p_note, '')), ''),
         v_gate.policy_id, v_gate.minimum_age, v_gate.eligible, v_gate.reason, now(),
         v_gate.cross_border
    from app.venues v
   where v.id = p_venue_id
  returning id into v_id;

  return query select v_id, v_gate.eligible, v_gate.reason, v_gate.minimum_age,
                      v_gate.cross_border;
end;
$fn$;

revoke all on function app.add_date_option(uuid, uuid, uuid, text, timestamptz, text)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- confirmation
--
-- REPLACES 0007's version. The vote arithmetic is unchanged; what is added is that a
-- confirmable option must ALSO be currently eligible and, where the notice applies, have
-- been acknowledged by BOTH participants.
create or replace function app.try_confirm_date_plan(p_plan_id uuid)
returns uuid
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_plan    app.date_plans;
  v_option  record;
  v_needed  integer;
  v_gate    record;
  v_a       uuid;
  v_b       uuid;
begin
  select * into v_plan from app.date_plans where id = p_plan_id for update;
  if v_plan.id is null then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;
  if v_plan.confirmed_at is not null then
    return v_plan.selected_option_id;  -- idempotent
  end if;
  if v_plan.cancelled_at is not null then
    return null;
  end if;

  select count(*) into v_needed
    from app.conversation_participants
   where conversation_id = v_plan.conversation_id;

  select p.user_id into v_a from app.conversation_participants p
   where p.conversation_id = v_plan.conversation_id order by p.user_id limit 1;
  select p.user_id into v_b from app.conversation_participants p
   where p.conversation_id = v_plan.conversation_id order by p.user_id desc limit 1;

  -- The first option every participant has voted for, by display order.
  for v_option in
    select o.id, o.sort_order, o.venue_id, o.date_type, o.proposed_at,
           o.requires_cross_border
      from app.date_plan_options o
      join app.date_plan_option_votes v on v.option_id = o.id
     where o.plan_id = p_plan_id
       and o.withdrawn_at is null
     group by o.id, o.sort_order, o.venue_id, o.date_type, o.proposed_at,
              o.requires_cross_border
    having count(distinct v.user_id) >= v_needed
     order by o.sort_order
  loop
    -- RE-EVALUATED HERE, not trusted from the snapshot (D-M9-02, rule 78). Confirmation is
    -- the moment the product asserts the plan is lawful, so it asks again — the policy may
    -- have changed, and so may a participant's age.
    select * into v_gate
      from app.evaluate_date_option(v_option.venue_id, v_option.date_type,
                                    v_option.proposed_at, v_a, v_b);

    if not v_gate.eligible then
      -- The snapshot is refreshed so the surface explains itself, and this option is
      -- skipped rather than confirming something ineligible.
      update app.date_plan_options
         set gate_eligible = false, gate_reason = v_gate.reason,
             gate_policy_id = v_gate.policy_id, gate_minimum_age = v_gate.minimum_age,
             gated_at = now()
       where id = v_option.id;
      continue;
    end if;

    -- BOTH acknowledgements, or no confirmation. One person cannot accept a travel notice
    -- on the other's behalf (FDD A5).
    if v_option.requires_cross_border and (
      select count(distinct a.user_id) from app.date_option_acknowledgements a
       where a.option_id = v_option.id and a.kind = 'cross_border'
    ) < v_needed then
      continue;
    end if;

    update app.date_plans
       set selected_option_id = v_option.id, confirmed_at = now()
     where id = p_plan_id;
    return v_option.id;
  end loop;

  return null;  -- not yet mutual, or not yet confirmable; no partial state is exposed
end;
$fn$;

revoke all on function app.try_confirm_date_plan(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- vote
create or replace function app.vote_date_option(
  p_actor     uuid,
  p_option_id uuid
)
returns table (voted boolean, confirmed_option_id uuid)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_opt  app.date_plan_options;
  v_plan app.date_plans;
  v_elig record;
  v_confirmed uuid;
begin
  select * into v_opt from app.date_plan_options where id = p_option_id;
  if v_opt.id is null then
    raise exception 'unknown option' using errcode = 'no_data_found';
  end if;
  select * into v_plan from app.date_plans where id = v_opt.plan_id;

  select * into v_elig from app.date_plan_eligibility(p_actor, v_plan.conversation_id);
  if not v_elig.permitted then
    raise exception 'vote refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;
  if v_plan.cancelled_at is not null or v_plan.confirmed_at is not null then
    raise exception 'the plan is closed' using errcode = 'invalid_parameter_value';
  end if;

  -- IDEMPOTENT. A retried vote is the same vote; it is not a second one, and it must not
  -- raise — a flaky network should not look like a refusal.
  insert into app.date_plan_option_votes (option_id, user_id)
  values (p_option_id, p_actor)
  on conflict (option_id, user_id) do nothing;

  -- A VOTE IS NOT A PRIVATE CONSENT DECISION (FDD B4), deliberately unlike Keep Talking:
  -- votes are visible to both, because this is coordination rather than consent. So there
  -- is no concealment to preserve here, and the confirmation result is returned plainly.
  v_confirmed := app.try_confirm_date_plan(v_opt.plan_id);
  return query select true, v_confirmed;
end;
$fn$;

revoke all on function app.vote_date_option(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- withdraw a vote
create or replace function app.unvote_date_option(
  p_actor     uuid,
  p_option_id uuid
)
returns boolean
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_opt  app.date_plan_options;
  v_plan app.date_plans;
  v_elig record;
begin
  select * into v_opt from app.date_plan_options where id = p_option_id;
  if v_opt.id is null then
    raise exception 'unknown option' using errcode = 'no_data_found';
  end if;
  select * into v_plan from app.date_plans where id = v_opt.plan_id;

  select * into v_elig from app.date_plan_eligibility(p_actor, v_plan.conversation_id);
  if not v_elig.permitted then
    raise exception 'refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;
  -- A CONFIRMED PLAN DOES NOT UNWIND BY REMOVING A VOTE. Changing your mind about a
  -- confirmed date is a cancellation, which is a different act with a different surface.
  if v_plan.confirmed_at is not null then
    raise exception 'the plan is confirmed' using errcode = 'invalid_parameter_value';
  end if;

  delete from app.date_plan_option_votes
   where option_id = p_option_id and user_id = p_actor;
  return true;
end;
$fn$;

revoke all on function app.unvote_date_option(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- acknowledge the notice
create or replace function app.acknowledge_date_option(
  p_actor     uuid,
  p_option_id uuid,
  p_kind      text default 'cross_border'
)
returns table (acknowledged boolean, confirmed_option_id uuid)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_opt  app.date_plan_options;
  v_plan app.date_plans;
  v_elig record;
begin
  select * into v_opt from app.date_plan_options where id = p_option_id;
  if v_opt.id is null then
    raise exception 'unknown option' using errcode = 'no_data_found';
  end if;
  select * into v_plan from app.date_plans where id = v_opt.plan_id;

  select * into v_elig from app.date_plan_eligibility(p_actor, v_plan.conversation_id);
  if not v_elig.permitted then
    raise exception 'refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;

  -- ACKNOWLEDGING A NOTICE THAT DOES NOT APPLY is refused rather than silently accepted:
  -- a stored acknowledgement for an option with no notice would be a record of consent to
  -- something nobody was shown.
  if p_kind = 'cross_border' and not v_opt.requires_cross_border then
    raise exception 'no cross-border notice applies' using errcode = 'invalid_parameter_value';
  end if;

  insert into app.date_option_acknowledgements (option_id, user_id, kind)
  values (p_option_id, p_actor, p_kind)
  on conflict (option_id, user_id, kind) do nothing;

  return query select true, app.try_confirm_date_plan(v_opt.plan_id);
end;
$fn$;

revoke all on function app.acknowledge_date_option(uuid, uuid, text)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- cancel
create or replace function app.cancel_date_plan(
  p_actor   uuid,
  p_plan_id uuid
)
returns boolean
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_plan app.date_plans;
  v_elig record;
begin
  select * into v_plan from app.date_plans where id = p_plan_id for update;
  if v_plan.id is null then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;

  select * into v_elig from app.date_plan_eligibility(p_actor, v_plan.conversation_id);
  if not v_elig.permitted then
    raise exception 'refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;

  -- IDEMPOTENT. Cancelling a cancelled plan is the state the caller asked for.
  if v_plan.cancelled_at is not null then
    return true;
  end if;

  -- EITHER PARTICIPANT MAY CANCEL, including a confirmed plan. A date one person no longer
  -- wants to attend is not a date, and requiring mutual agreement to cancel would make
  -- leaving harder than arriving.
  update app.date_plans set cancelled_at = now() where id = p_plan_id;
  return true;
end;
$fn$;

revoke all on function app.cancel_date_plan(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- the read projection
--
-- ONE READ for the whole surface. The client renders what this returns and computes
-- nothing: not eligibility, not confirmation, not whether a notice is outstanding (rule 6).
create or replace function app.date_plan_view(
  p_actor   uuid,
  p_plan_id uuid
)
returns table (
  plan_id            uuid,
  connection_id      uuid,
  state              text,
  selected_option_id uuid,
  option_id          uuid,
  sort_order         smallint,
  proposed_by_me     boolean,
  venue_name         text,
  venue_address      text,
  venue_hours        text,
  venue_currency     char(3),
  venue_jurisdiction text,
  date_type          text,
  proposed_at        timestamptz,
  note               text,
  eligible           boolean,
  gate_reason        text,
  minimum_age        smallint,
  requires_cross_border boolean,
  i_acknowledged     boolean,
  they_acknowledged  boolean,
  my_vote            boolean,
  their_vote         boolean
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_plan  app.date_plans;
  v_elig  record;
  v_other uuid;
begin
  select * into v_plan from app.date_plans where id = p_plan_id;
  if v_plan.id is null then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;

  select * into v_elig from app.date_plan_eligibility(p_actor, v_plan.conversation_id);
  if not v_elig.permitted then
    raise exception 'refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;
  v_other := v_elig.counterparty_id;

  return query
  select v_plan.id,
         v_plan.connection_id,
         case
           when v_plan.cancelled_at is not null then 'cancelled'
           when v_plan.confirmed_at is not null then 'confirmed'
           else 'open'
         end,
         v_plan.selected_option_id,
         o.id,
         o.sort_order,
         o.proposed_by = p_actor,
         o.venue_name,
         v.address_line,
         v.opening_hours,
         v.currency_code,
         o.venue_jurisdiction_code,
         o.date_type,
         o.proposed_at,
         o.note,
         coalesce(o.gate_eligible, false),
         o.gate_reason,
         o.gate_minimum_age,
         o.requires_cross_border,
         exists (select 1 from app.date_option_acknowledgements a
                  where a.option_id = o.id and a.user_id = p_actor),
         exists (select 1 from app.date_option_acknowledgements a
                  where a.option_id = o.id and a.user_id = v_other),
         exists (select 1 from app.date_plan_option_votes dv
                  where dv.option_id = o.id and dv.user_id = p_actor),
         -- VISIBLE TO BOTH, by design (FDD B4). A vote is coordination, not a private
         -- consent decision, and is deliberately unlike Keep Talking.
         exists (select 1 from app.date_plan_option_votes dv
                  where dv.option_id = o.id and dv.user_id = v_other)
    from app.date_plan_options o
    left join app.venues v on v.id = o.venue_id
   where o.plan_id = p_plan_id
     and o.withdrawn_at is null
   order by o.sort_order;
end;
$fn$;

revoke all on function app.date_plan_view(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- the connection's plan
create or replace function app.current_date_plan(
  p_actor           uuid,
  p_conversation_id uuid
)
returns table (plan_id uuid, state text, selected_option_id uuid)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_elig record;
begin
  select * into v_elig from app.date_plan_eligibility(p_actor, p_conversation_id);
  if not v_elig.permitted then
    raise exception 'refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;

  return query
  select p.id,
         case
           when p.cancelled_at is not null then 'cancelled'
           when p.confirmed_at is not null then 'confirmed'
           else 'open'
         end,
         p.selected_option_id
    from app.date_plans p
   where p.connection_id = v_elig.connection_id
     and p.cancelled_at is null
   order by p.created_at desc
   limit 1;
end;
$fn$;

revoke all on function app.current_date_plan(uuid, uuid) from public, anon, authenticated;

commit;
