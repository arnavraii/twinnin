-- 0058_gate_takes_jurisdiction.sql
-- M9-A. The gate takes a JURISDICTION, not a venue.
--
-- WHY THIS CHANGED, found by a regression rather than by reading. 0056's
-- `evaluate_date_option` took a venue id and looked the jurisdiction up from it. Two suites
-- that predate venues — 040 and 080 — insert date options directly with a
-- `venue_jurisdiction_code` and no venue row, and their mutually-voted plans stopped
-- confirming: the gate resolved `unknown_venue` and refused an option whose jurisdiction was
-- sitting on the row in front of it.
--
-- The fix is not to repair the fixtures. The gate's actual input IS the jurisdiction — a
-- venue is merely one place to get it, along with a currency and a name it does not use.
-- Taking the venue made the function depend on a table it had no business needing, and a
-- date option already carries `venue_jurisdiction_code` precisely because the jurisdiction,
-- not the venue, is what governs (M0 4.1).
--
-- This also leaves M9-B free: when real venue search arrives, it supplies a jurisdiction the
-- same way the fixtures do, and the gate is untouched.

begin;

drop function if exists app.evaluate_date_option(uuid, text, timestamptz, uuid, uuid);

create or replace function app.evaluate_date_option(
  p_jurisdiction text,
  p_date_type    text,
  p_when         timestamptz,
  p_user_a       uuid,
  p_user_b       uuid
)
returns table (
  eligible     boolean,
  reason       text,
  policy_id    uuid,
  minimum_age  smallint,
  cross_border boolean
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_alcohol boolean;
  v_rule    record;
  v_a       app.users;
  v_b       app.users;
  v_age_a   integer;
  v_age_b   integer;
  v_cross   boolean;
begin
  if p_jurisdiction is null
     or not exists (select 1 from policy.jurisdictions where code = p_jurisdiction) then
    return query select false, 'unknown_jurisdiction', null::uuid, null::smallint, false;
    return;
  end if;

  select t.alcohol_oriented into v_alcohol
    from app.date_type_traits t where t.date_type = p_date_type;
  if v_alcohol is null then
    return query select false, 'unknown_date_type', null::uuid, null::smallint, false;
    return;
  end if;

  select * into v_a from app.users where id = p_user_a;
  select * into v_b from app.users where id = p_user_b;

  -- CROSS-BORDER IS ABOUT THE VENUE'S COUNTRY, not the pair's. Two Ontarians proposing a
  -- New York bar both need the notice; so does a cross-border pair whose venue happens to
  -- be at home for one of them.
  v_cross := exists (
    select 1
      from policy.jurisdictions vj
      join policy.jurisdictions uj on uj.country <> vj.country
     where vj.code = p_jurisdiction
       and uj.code in (v_a.jurisdiction_code, v_b.jurisdiction_code)
  );

  if not v_alcohol then
    return query select true, 'ok', null::uuid, null::smallint, v_cross;
    return;
  end if;

  select * into v_rule from policy.drinking_age_at(p_jurisdiction, p_when);

  -- FAIL CLOSED. A jurisdiction with no configured rule cannot establish eligibility — the
  -- same principle age eligibility works on (rule 67). Assuming a default would be
  -- inventing a legal position.
  if v_rule.policy_id is null then
    return query select false, 'no_policy', null::uuid, null::smallint, v_cross;
    return;
  end if;

  if v_a.declared_birth_date is null or v_b.declared_birth_date is null then
    return query select false, 'unknown_age', v_rule.policy_id, v_rule.minimum_age, v_cross;
    return;
  end if;

  -- AGE AT THE TIME OF THE DATE, not today. Someone who turns 19 next week is not 19
  -- tonight, and someone who turns 21 before the booking is 21 when they arrive. The
  -- declared date of birth is authoritative (rule 14).
  v_age_a := extract(year from age(p_when, v_a.declared_birth_date::timestamptz));
  v_age_b := extract(year from age(p_when, v_b.declared_birth_date::timestamptz));

  -- BOTH PARTICIPANTS, against the VENUE's jurisdiction (FDD A5, M0 4.1) — never the
  -- proposer alone, and never either person's own jurisdiction. The 18+ account floor
  -- establishes nothing here (rule 64: one state never implies another).
  --
  -- THE REASON IS DELIBERATELY NOT ATTRIBUTED. `under_minimum_age` does not say which
  -- person, because the surface is shown to both and one of them would otherwise learn the
  -- other's age from it. The option is simply unavailable to this pair.
  if v_age_a < v_rule.minimum_age or v_age_b < v_rule.minimum_age then
    return query select false, 'under_minimum_age', v_rule.policy_id, v_rule.minimum_age,
                        v_cross;
    return;
  end if;

  return query select true, 'ok', v_rule.policy_id, v_rule.minimum_age, v_cross;
end;
$fn$;

revoke all on function app.evaluate_date_option(text, text, timestamptz, uuid, uuid)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- callers follow
create or replace function app.add_date_option(
  p_actor     uuid,
  p_plan_id   uuid,
  p_venue_id  uuid,
  p_date_type text,
  p_when      timestamptz,
  p_note      text default null
)
returns table (
  option_id             uuid,
  eligible              boolean,
  reason                text,
  minimum_age           smallint,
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
  v_venue app.venues;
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

  select * into v_venue from app.venues where id = p_venue_id;
  if v_venue.id is null then
    raise exception 'unknown_venue' using errcode = 'invalid_parameter_value';
  end if;

  v_other := v_elig.counterparty_id;

  select * into v_gate
    from app.evaluate_date_option(v_venue.jurisdiction_code, p_date_type, p_when,
                                  p_actor, v_other);

  if v_gate.reason = 'unknown_date_type' then
    raise exception 'unknown_date_type' using errcode = 'invalid_parameter_value';
  end if;

  select coalesce(max(sort_order), 0) + 1 into v_sort
    from app.date_plan_options where plan_id = p_plan_id;

  -- ADDING AN OPTION NEVER INVALIDATES VOTES ON OTHERS (FDD B4). The only thing this does
  -- is insert; there is no delete and no update of a sibling anywhere in it.
  insert into app.date_plan_options (
    plan_id, proposed_by, sort_order, venue_id, venue_ref, venue_name,
    venue_jurisdiction_code, date_type, proposed_at, note,
    gate_policy_id, gate_minimum_age, gate_eligible, gate_reason, gated_at,
    requires_cross_border
  )
  values (p_plan_id, p_actor, v_sort, v_venue.id, v_venue.id::text, v_venue.name,
          v_venue.jurisdiction_code, p_date_type, p_when,
          nullif(btrim(coalesce(p_note, '')), ''),
          v_gate.policy_id, v_gate.minimum_age, v_gate.eligible, v_gate.reason, now(),
          v_gate.cross_border)
  returning id into v_id;

  return query select v_id, v_gate.eligible, v_gate.reason, v_gate.minimum_age,
                      v_gate.cross_border;
end;
$fn$;

revoke all on function app.add_date_option(uuid, uuid, uuid, text, timestamptz, text)
  from public, anon, authenticated;

create or replace function app.try_confirm_date_plan(p_plan_id uuid)
returns uuid
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_plan   app.date_plans;
  v_option record;
  v_needed integer;
  v_gate   record;
  v_a      uuid;
  v_b      uuid;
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

  for v_option in
    select o.id, o.sort_order, o.venue_jurisdiction_code, o.date_type, o.proposed_at,
           o.requires_cross_border
      from app.date_plan_options o
      join app.date_plan_option_votes v on v.option_id = o.id
     where o.plan_id = p_plan_id
       and o.withdrawn_at is null
     group by o.id, o.sort_order, o.venue_jurisdiction_code, o.date_type, o.proposed_at,
              o.requires_cross_border
    having count(distinct v.user_id) >= v_needed
     order by o.sort_order
  loop
    -- RE-EVALUATED HERE rather than trusted from the snapshot (D-M9-02, rule 78).
    -- Confirmation is the moment the product asserts the plan is lawful, so it asks again:
    -- the policy may have changed, and so may a participant's age.
    select * into v_gate
      from app.evaluate_date_option(v_option.venue_jurisdiction_code, v_option.date_type,
                                    coalesce(v_option.proposed_at, now()), v_a, v_b);

    if not v_gate.eligible then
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

commit;
