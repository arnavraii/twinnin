-- 0060_date_option_declaration.sql
-- M9-A. The write path carries the declaration, and confirmation re-classifies.
--
-- WHY CONFIRMATION RE-CLASSIFIES RATHER THAN RE-READING THE STORED FLAG. The stored
-- classification is a snapshot for the surface to explain itself with. The DECLARATION is
-- the durable input, and the other two inputs — the venue's known category and the type's
-- own rule — can both change underneath it. When M9-B replaces fixture venue data with
-- provider data, an option proposed as "no alcohol" at a venue later known to serve it
-- becomes restricted at confirmation, which is the moment the product asserts the plan is
-- lawful (rule 78).
--
-- THE CLIENT CANNOT LOWER A CLASSIFICATION. `p_alcohol_declared` is one input of three and
-- the strictest wins (0059). A declaration of `false` at a venue that serves alcohol, or
-- for a `drinks` option, is simply ignored — there is no parameter anywhere that reaches
-- past the classifier.

begin;

create or replace function app.add_date_option(
  p_actor     uuid,
  p_plan_id   uuid,
  p_venue_id  uuid,
  p_date_type text,
  p_when      timestamptz,
  p_note      text default null,
  p_alcohol_declared boolean default null
)
returns table (
  option_id             uuid,
  eligible              boolean,
  reason                text,
  minimum_age           smallint,
  requires_cross_border boolean,
  alcohol_involved      boolean,
  alcohol_source        app.alcohol_source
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
                                  p_actor, v_other, p_venue_id, p_alcohol_declared);

  if v_gate.reason = 'unknown_date_type' then
    raise exception 'unknown_date_type' using errcode = 'invalid_parameter_value';
  end if;

  -- A TYPE THAT NEEDS AN ANSWER AND DID NOT GET ONE IS REFUSED AT THE DOOR. Storing an
  -- unclassifiable option would leave a row whose legal status nobody can determine, and
  -- the surface can ask the question before it ever gets here.
  if v_gate.needs_declaration then
    raise exception 'declaration_required' using errcode = 'invalid_parameter_value';
  end if;

  select coalesce(max(sort_order), 0) + 1 into v_sort
    from app.date_plan_options where plan_id = p_plan_id;

  insert into app.date_plan_options (
    plan_id, proposed_by, sort_order, venue_id, venue_ref, venue_name,
    venue_jurisdiction_code, date_type, proposed_at, note,
    gate_policy_id, gate_minimum_age, gate_eligible, gate_reason, gated_at,
    requires_cross_border, alcohol_declared, alcohol_involved, alcohol_source
  )
  values (p_plan_id, p_actor, v_sort, v_venue.id, v_venue.id::text, v_venue.name,
          v_venue.jurisdiction_code, p_date_type, p_when,
          nullif(btrim(coalesce(p_note, '')), ''),
          v_gate.policy_id, v_gate.minimum_age, v_gate.eligible, v_gate.reason, now(),
          v_gate.cross_border, p_alcohol_declared, v_gate.alcohol_involved,
          v_gate.alcohol_source)
  returning id into v_id;

  return query select v_id, v_gate.eligible, v_gate.reason, v_gate.minimum_age,
                      v_gate.cross_border, v_gate.alcohol_involved, v_gate.alcohol_source;
end;
$fn$;

revoke all on function
  app.add_date_option(uuid, uuid, uuid, text, timestamptz, text, boolean)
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
           o.requires_cross_border, o.venue_id, o.alcohol_declared
      from app.date_plan_options o
      join app.date_plan_option_votes v on v.option_id = o.id
     where o.plan_id = p_plan_id
       and o.withdrawn_at is null
     group by o.id, o.sort_order, o.venue_jurisdiction_code, o.date_type, o.proposed_at,
              o.requires_cross_border, o.venue_id, o.alcohol_declared
    having count(distinct v.user_id) >= v_needed
     order by o.sort_order
  loop
    -- RE-CLASSIFIED AND RE-GATED from the DECLARATION, not from the stored classification.
    -- The venue's known category and the type's rule are both current inputs, so an option
    -- that was unrestricted when proposed can become restricted here (D-M9-02, rule 78).
    select * into v_gate
      from app.evaluate_date_option(v_option.venue_jurisdiction_code, v_option.date_type,
                                    coalesce(v_option.proposed_at, now()), v_a, v_b,
                                    v_option.venue_id, v_option.alcohol_declared);

    if not v_gate.eligible then
      update app.date_plan_options
         set gate_eligible = false, gate_reason = v_gate.reason,
             gate_policy_id = v_gate.policy_id, gate_minimum_age = v_gate.minimum_age,
             alcohol_involved = v_gate.alcohol_involved,
             alcohol_source = v_gate.alcohol_source,
             gated_at = now()
       where id = v_option.id;
      continue;
    end if;

    -- The classification may have changed even where the option is still eligible; the
    -- snapshot follows it so the surface never explains itself with a stale reason.
    update app.date_plan_options
       set alcohol_involved = v_gate.alcohol_involved,
           alcohol_source = v_gate.alcohol_source,
           gate_policy_id = v_gate.policy_id,
           gate_minimum_age = v_gate.minimum_age,
           gated_at = now()
     where id = v_option.id;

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

  return null;
end;
$fn$;

revoke all on function app.try_confirm_date_plan(uuid) from public, anon, authenticated;

-- The projection carries the classification so a surface can say WHY it is asking, and a
-- test can assert that a client never saw a way to lower it.
drop function if exists app.date_plan_view(uuid, uuid);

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
  their_vote         boolean,
  alcohol_involved   boolean,
  alcohol_source     app.alcohol_source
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
         exists (select 1 from app.date_plan_option_votes dv
                  where dv.option_id = o.id and dv.user_id = v_other),
         coalesce(o.alcohol_involved, false),
         coalesce(o.alcohol_source, 'none'::app.alcohol_source)
    from app.date_plan_options o
    left join app.venues v on v.id = o.venue_id
   where o.plan_id = p_plan_id
     and o.withdrawn_at is null
   order by o.sort_order;
end;
$fn$;

revoke all on function app.date_plan_view(uuid, uuid) from public, anon, authenticated;

commit;
