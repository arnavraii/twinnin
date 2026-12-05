-- 0064_booking_state.sql
-- M9-B. Booking state, kept separate from plan state by construction.
--
-- Spec: FDD 5.12 ("booking status is distinct from the date-plan status; the app must never
-- imply a reservation exists without partner confirmation"), FDD 7, M1 BK-01..BK-04, M0 S5.
--
-- THE CLAIM THE PRODUCT MUST NEVER MAKE is that a table is held when nobody has held one.
-- A confirmed Twinnin date means two people agreed; it means nothing about a restaurant.
-- Conflating them would send somebody to a venue that is not expecting them, which is a
-- worse outcome than no booking feature at all.
--
-- SO THE SEPARATION IS STRUCTURAL, not a matter of careful wording:
--
--   * booking state lives in its OWN table. `app.date_plans` has no booking column, so a
--     query about the plan cannot accidentally answer about the booking;
--   * `confirmed` REQUIRES a provider reference, enforced by a check constraint. A state
--     nobody can reach without evidence from a provider cannot be reached by optimism;
--   * the only function a client can cause writes `handoff_started` and nothing else.
--     There is no parameter by which a caller sets a state at all.
--
-- M0 S5: partner booking is NOT MVP. The state model, the provider interface and the
-- deep-link fallback are built; zero partner contracts exist. `confirmed` is therefore
-- UNREACHABLE today, and that is the correct behaviour rather than a gap — the surface
-- says "not booked" because nothing has booked anything.

begin;

create type app.booking_state as enum (
  -- Nothing has been attempted. The normal state of almost every plan.
  'none',
  -- The person was handed off to a venue or provider. We know they left; we do not know
  -- what happened next, and this state deliberately does not pretend to.
  'handoff_started',
  -- A provider told us a reservation exists. UNREACHABLE without a provider reference.
  'confirmed',
  -- A provider told us it did not work. The PLAN still stands (FDD 5.12).
  'failed',
  -- No provider serves this venue or jurisdiction. The plan still stands.
  'unavailable'
);

create table app.date_bookings (
  id          uuid primary key default gen_random_uuid(),
  plan_id     uuid not null references app.date_plans(id) on delete cascade,
  option_id   uuid not null references app.date_plan_options(id) on delete cascade,

  state       app.booking_state not null default 'none',
  -- The provider's own identifier for the reservation. The ONLY evidence that one exists.
  provider_ref text,
  provider     text,

  started_at  timestamptz,
  updated_at  timestamptz not null default now(),
  -- A stable code, never a provider's prose (rule 50).
  last_error  text,

  -- ONE BOOKING PER PLAN. Two would make "is it booked" a question with two answers.
  constraint date_bookings_one_per_plan unique (plan_id),

  -- THE CONSTRAINT THAT MAKES THE CLAIM IMPOSSIBLE TO FAKE. `confirmed` cannot exist
  -- without a provider reference and the provider's name. No amount of optimism in
  -- application code can produce this row.
  constraint date_bookings_confirmed_needs_provider check (
    state <> 'confirmed'
    or (provider_ref is not null and btrim(provider_ref) <> '' and provider is not null)
  ),
  constraint date_bookings_handoff_has_time check (
    state <> 'handoff_started' or started_at is not null
  )
);

comment on table app.date_bookings is
  'Booking state, SEPARATE from the date plan (FDD 5.12, FDD 7). `app.date_plans` carries
   no booking column on purpose. `confirmed` requires a provider reference by constraint,
   so the product cannot claim a reservation exists without one — and with no partner
   contracts (M0 S5) it is currently unreachable, which is the honest state rather than a
   gap.';

alter table app.date_bookings enable row level security;
revoke all on app.date_bookings from public, anon, authenticated;

create index date_bookings_option on app.date_bookings (option_id);

-- ---------------------------------------------------------------- the handoff
create or replace function app.start_booking_handoff(
  p_actor     uuid,
  p_plan_id   uuid,
  p_option_id uuid
)
returns table (state app.booking_state, booking_id uuid)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_plan   app.date_plans;
  v_opt    app.date_plan_options;
  v_elig   record;
  v_id     uuid;
begin
  select * into v_plan from app.date_plans where id = p_plan_id for update;
  if v_plan.id is null then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;

  select * into v_elig from app.date_plan_eligibility(p_actor, v_plan.conversation_id);
  if not v_elig.permitted then
    raise exception 'refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;

  select * into v_opt from app.date_plan_options
   where id = p_option_id and plan_id = p_plan_id;
  if v_opt.id is null then
    raise exception 'unknown option' using errcode = 'no_data_found';
  end if;

  -- A HANDOFF IS NOT A BOOKING, and this is the only state a client can cause. There is no
  -- parameter here that names a state; the caller is telling us they are leaving, not that
  -- they succeeded.
  insert into app.date_bookings (plan_id, option_id, state, started_at, provider)
  values (p_plan_id, p_option_id, 'handoff_started', now(), 'deep_link')
  on conflict (plan_id) do update
     set state = case
                   -- A CONFIRMED BOOKING IS NOT UNDONE BY SOMEBODY TAPPING AGAIN.
                   when app.date_bookings.state = 'confirmed' then 'confirmed'
                   else 'handoff_started'
                 end,
         option_id = excluded.option_id,
         started_at = coalesce(app.date_bookings.started_at, now()),
         updated_at = now()
  returning id into v_id;

  return query
  select b.state, b.id from app.date_bookings b where b.id = v_id;
end;
$fn$;

revoke all on function app.start_booking_handoff(uuid, uuid, uuid)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- a provider's word
--
-- NOT REACHABLE FROM ANY CLIENT PATH. No endpoint calls this; it exists so the shape of a
-- provider callback is defined and tested before a provider exists. When one is approved it
-- will be called by a webhook handler that authenticates the provider, the same way the
-- assurance callback does.
create or replace function app.record_provider_booking(
  p_booking_id  uuid,
  p_provider    text,
  p_provider_ref text,
  p_state       app.booking_state
)
returns app.booking_state
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
begin
  if p_state = 'confirmed'
     and (p_provider_ref is null or btrim(p_provider_ref) = '') then
    -- Belt and braces beside the constraint: a confirmation with no reference is not a
    -- confirmation, and refusing it here names the reason.
    raise exception 'a confirmed booking requires a provider reference'
      using errcode = 'check_violation';
  end if;

  update app.date_bookings
     set state = p_state,
         provider = p_provider,
         provider_ref = p_provider_ref,
         updated_at = now()
   where id = p_booking_id;

  return p_state;
end;
$fn$;

revoke all on function
  app.record_provider_booking(uuid, text, text, app.booking_state)
  from public, anon, authenticated;

comment on function app.record_provider_booking(uuid, text, text, app.booking_state) is
  'The provider callback shape, defined and tested before a provider exists (M0 S5). NO
   endpoint calls it. When a partner is approved it is driven by an authenticated webhook,
   never by a client.';

commit;
