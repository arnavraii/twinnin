-- 0069_twinnin_owned_venue_facts.sql
-- M9-B.1. Jurisdiction and currency belong to TWINNIN; Google's types stay TRANSIENT.
--
-- WHAT CHANGES, AND WHY.
--
-- 1. THE AREA DECIDES THE JURISDICTION, NOT GOOGLE. A Google venue's jurisdiction is the
--    jurisdiction of the Twinnin search AREA the person chose (`app.search_areas`), and its
--    currency is our policy row for that jurisdiction's country. Google's address
--    components are used for one thing only, inside the request: to REFUSE a place that is
--    not in that area's jurisdiction. Google can stop a selection; it can never choose a
--    jurisdiction. Without the refusal, a client could submit a New York bar's place ID
--    with a Toronto area and take Ontario's 19 instead of New York's 21.
--
-- 2. GOOGLE'S TYPES ARE NEVER PERSISTED, AND NEITHER IS A VENUE-LEVEL CLASSIFICATION DERIVED
--    FROM THEM. `add_provider_date_option` receives the types for the duration of one
--    transaction, lets the M9-A classifier see "this venue serves alcohol" while the
--    option is evaluated, and puts the venue row back to `unknown` before commit. A
--    DEFERRED constraint trigger refuses to commit a Google venue row holding anything
--    else, so this is enforced rather than remembered.
--
--    What DOES persist is TWINNIN'S DECISION on the option — `alcohol_involved` and
--    `alcohol_source = 'venue'` — because that is the record of the rule we enforced
--    (rule 45's principle), not Google content.
--
-- 3. CONFIRMATION NEVER LOWERS A VENUE-ESTABLISHED RESTRICTION. M9-A re-classifies at
--    confirmation from the declaration and the venue row. With the Google row now always
--    `unknown`, that would let a custom option the venue restricted ("no alcohol" at a bar)
--    fall back to its declaration and confirm unrestricted — the Harriet's Rooftop bypass
--    by another door. So an option whose stored source is `venue` is re-evaluated as
--    restricted. Strictest still wins; nothing here can lower a classification.
--
-- `record_provider_venue` is DROPPED: it persisted a type-derived classification, which is
-- exactly what this migration removes. It is a function signature from this unreleased
-- milestone and holds no data (0061's reasoning; no DESTRUCTIVE-APPROVALS entry).

begin;

-- ---------------------------------------------------------------- existing DEV rows
-- Google rows written by 0067/0068 carried a type-derived `serves`. Twinnin's decisions on
-- the OPTIONS that used them are already stored and are untouched.
update app.venues set alcohol_service = 'unknown'
 where source = 'google_places' and alcohol_service <> 'unknown';

-- ---------------------------------------------------------------- the commit-time guard
create or replace function app.venues_provider_classification_guard()
returns trigger
language plpgsql
as $fn$
declare
  v_now app.venue_alcohol;
begin
  -- THE ROW AS IT IS NOW, at commit — not `new`, which is the row as it was when this event
  -- was queued. A deferred trigger checking `new` would fire on the transient `serves`
  -- write even after it had been put back.
  select v.alcohol_service into v_now from app.venues v
   where v.id = new.id and v.source = 'google_places';
  if v_now is not null and v_now <> 'unknown' then
    raise exception 'a Google venue row may not persist a classification derived from Google types'
      using errcode = 'check_violation';
  end if;
  return null;
end;
$fn$;

-- DEFERRED: the classification may be held for the length of one transaction, never past it.
create constraint trigger venues_provider_classification_transient
  after insert or update on app.venues
  deferrable initially deferred
  for each row execute function app.venues_provider_classification_guard();

-- A Google row carries the Twinnin AREA it was chosen in.
alter table app.venues
  add constraint venues_provider_has_area
    check (source <> 'google_places' or area_id is not null) not valid;

comment on column app.venues.area_id is
  'For a Google venue: the Twinnin search area it was chosen in, whose jurisdiction IS the
   venue''s jurisdiction. Google''s address can refuse a selection, never set one (0069).';

drop function if exists app.record_provider_venue(uuid, text, text, text, text[]);

-- ---------------------------------------------------------------- proposing a Google venue
create or replace function app.add_provider_date_option(
  p_actor                 uuid,
  p_plan_id               uuid,
  p_area_id               uuid,
  p_provider              text,
  p_ref                   text,
  -- TRANSIENT, from the provider, read by the server in this request. Never stored.
  p_provider_jurisdiction text,
  p_provider_types        text[],
  p_date_type             text,
  p_when                  timestamptz,
  p_note                  text default null,
  p_alcohol_declared      boolean default null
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
  v_area     app.search_areas;
  v_country  text;
  v_currency char(3);
  v_serves   boolean;
  v_venue    uuid;
begin
  if not app.is_interactive(p_actor) then
    raise exception 'not interactive' using errcode = 'insufficient_privilege';
  end if;
  if p_ref is null or btrim(p_ref) = '' then
    raise exception 'provider_ref_required' using errcode = 'invalid_parameter_value';
  end if;

  select * into v_area from app.search_areas where id = p_area_id;
  if v_area.id is null or v_area.provider_query is null then
    raise exception 'area_unknown' using errcode = 'invalid_parameter_value';
  end if;

  -- GOOGLE MAY REFUSE, NEVER DECIDE. A place outside the chosen area's jurisdiction is
  -- refused — including one Google cannot place at all.
  if p_provider_jurisdiction is distinct from v_area.jurisdiction_code then
    raise exception 'venue_outside_area' using errcode = 'invalid_parameter_value';
  end if;

  select j.country into v_country from policy.jurisdictions j
   where j.code = v_area.jurisdiction_code;
  select c.currency_code into v_currency from policy.country_currency c
   where c.country = v_country;
  if v_currency is null then
    raise exception 'currency_unconfigured' using errcode = 'invalid_parameter_value';
  end if;

  -- ANY serving type is enough: a venue Google lists first as a restaurant and also as a
  -- bar serves alcohol (0068). Evaluated here and never written.
  v_serves := exists (
    select 1 from app.provider_type_alcohol t
     where t.provider = p_provider
       and t.alcohol_service = 'serves'
       and t.provider_type = any(coalesce(p_provider_types, '{}'::text[]))
  );

  insert into app.venues (source, provider_ref, area_id, jurisdiction_code, currency_code,
                          alcohol_service, ref_checked_at, is_dev_fixture)
  values (p_provider, p_ref, v_area.id, v_area.jurisdiction_code, v_currency,
          'unknown', now(), false)
  on conflict (source, provider_ref) where provider_ref is not null
  do update set area_id           = excluded.area_id,
                jurisdiction_code = excluded.jurisdiction_code,
                currency_code     = excluded.currency_code,
                ref_checked_at    = excluded.ref_checked_at
  returning id into v_venue;

  -- FOR THE LENGTH OF THIS EVALUATION ONLY. The deferred guard refuses to commit it.
  if v_serves then
    update app.venues set alcohol_service = 'serves' where id = v_venue;
  end if;

  return query
  select * from app.add_date_option(p_actor, p_plan_id, v_venue, p_date_type, p_when,
                                    p_note, p_alcohol_declared);

  update app.venues set alcohol_service = 'unknown'
   where id = v_venue and alcohol_service <> 'unknown';
end;
$fn$;

revoke all on function app.add_provider_date_option(
  uuid, uuid, uuid, text, text, text, text[], text, timestamptz, text, boolean
) from public, anon, authenticated;

-- ---------------------------------------------------------------- confirmation floor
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
  v_decl   boolean;
  v_source app.alcohol_source;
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
           o.requires_cross_border, o.venue_id, o.alcohol_declared,
           o.alcohol_source as stored_source
      from app.date_plan_options o
      join app.date_plan_option_votes v on v.option_id = o.id
     where o.plan_id = p_plan_id
       and o.withdrawn_at is null
     group by o.id, o.sort_order, o.venue_jurisdiction_code, o.date_type, o.proposed_at,
              o.requires_cross_border, o.venue_id, o.alcohol_declared, o.alcohol_source
    having count(distinct v.user_id) >= v_needed
     order by o.sort_order
  loop
    -- A VENUE-ESTABLISHED RESTRICTION IS A FLOOR (0069). Where the venue decided at
    -- proposal, the option is re-evaluated as restricted whatever was declared, because the
    -- Google venue row no longer remembers why — by design.
    v_decl := case when v_option.stored_source = 'venue' then true
                   else v_option.alcohol_declared end;

    select * into v_gate
      from app.evaluate_date_option(v_option.venue_jurisdiction_code, v_option.date_type,
                                    coalesce(v_option.proposed_at, now()), v_a, v_b,
                                    v_option.venue_id, v_decl);

    v_source := case
      when v_option.stored_source = 'venue' and v_gate.alcohol_involved
        then 'venue'::app.alcohol_source
      else v_gate.alcohol_source
    end;

    if not v_gate.eligible then
      update app.date_plan_options
         set gate_eligible = false, gate_reason = v_gate.reason,
             gate_policy_id = v_gate.policy_id, gate_minimum_age = v_gate.minimum_age,
             alcohol_involved = v_gate.alcohol_involved,
             alcohol_source = v_source,
             gated_at = now()
       where id = v_option.id;
      continue;
    end if;

    update app.date_plan_options
       set alcohol_involved = v_gate.alcohol_involved,
           alcohol_source = v_source,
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

commit;
