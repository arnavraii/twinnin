-- 0065_venue_search.sql
-- M9-B. The search itself, and the booking projection.
--
-- TRANSIENT BY CONSTRUCTION. This function reads and returns; it writes nothing, and there
-- is no table it could write to. What somebody searched for, where and when is a movement
-- profile assembled one row at a time, and the only reliable way not to build one is to
-- have nowhere to put it (FDD E2, rule 43).
--
-- NO COORDINATE IS READ OR ACCEPTED. The inputs are an AREA (a name somebody chose) and a
-- CATEGORY. There is no latitude, no longitude, no cell, no radius and no "near me" — not
-- because they are unsupported, but because asking for them is what the architecture
-- forbids.

begin;

create or replace function app.search_venues(
  p_actor     uuid,
  p_area_id   uuid default null,
  p_date_type text default null
)
returns table (
  venue_id          uuid,
  name              text,
  address_line      text,
  opening_hours     text,
  currency_code     char(3),
  price_band        smallint,
  jurisdiction_code text,
  category          app.venue_category,
  area_name         text,
  serves_alcohol    boolean,
  website_url       text,
  booking_url       text,
  photo_ref         text,
  source            text
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
begin
  -- ELIGIBILITY IS STILL THE GATE. An account that may not interact may not browse venues
  -- either: a venue list is harmless, but the habit of checking is what keeps an inert
  -- account inert (rule 14).
  if not app.is_interactive(p_actor) then
    raise exception 'not interactive' using errcode = 'insufficient_privilege';
  end if;

  return query
  select v.id, v.name, v.address_line, v.opening_hours, v.currency_code, v.price_band,
         v.jurisdiction_code, v.category_key, a.name,
         v.alcohol_service = 'serves',
         v.website_url, v.booking_url, v.photo_ref, v.source
    from app.venues v
    left join app.search_areas a on a.id = v.area_id
   where (p_area_id is null or v.area_id = p_area_id)
     and (
       p_date_type is null
       or v.category_key in (
         select c.category from app.date_type_categories c
          where c.date_type = p_date_type
       )
     )
   order by v.name;
end;
$fn$;

revoke all on function app.search_venues(uuid, uuid, text)
  from public, anon, authenticated;

comment on function app.search_venues(uuid, uuid, text) is
  'Venue search by USER-CHOSEN AREA and category. Reads only — nothing is written, and
   there is no table to write a search to (FDD E2, rule 43). Accepts no coordinate of any
   kind.';

-- ---------------------------------------------------------------- areas to choose from
create or replace function app.list_search_areas(p_actor uuid)
returns table (area_id uuid, name text, jurisdiction_code text)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
begin
  if not app.is_interactive(p_actor) then
    raise exception 'not interactive' using errcode = 'insufficient_privilege';
  end if;

  -- THE SAME LIST FOR EVERYONE, deliberately. Ordering areas by proximity would require
  -- knowing where the person is, which is the thing this design does not do.
  return query
  select a.id, a.name, a.jurisdiction_code
    from app.search_areas a
   order by a.sort_order, a.name;
end;
$fn$;

revoke all on function app.list_search_areas(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- booking, as read
create or replace function app.booking_status(
  p_actor   uuid,
  p_plan_id uuid
)
returns table (
  state        app.booking_state,
  provider     text,
  has_provider_reference boolean,
  booking_url  text,
  website_url  text,
  last_error   text
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_plan app.date_plans;
  v_elig record;
begin
  select * into v_plan from app.date_plans where id = p_plan_id;
  if v_plan.id is null then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;

  select * into v_elig from app.date_plan_eligibility(p_actor, v_plan.conversation_id);
  if not v_elig.permitted then
    raise exception 'refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;

  return query
  select coalesce(b.state, 'none'::app.booking_state),
         b.provider,
         -- WHETHER a reference exists, never the reference itself. It is a provider's
         -- identifier for a reservation in somebody's name; the client needs to know a
         -- booking is real, not what it is called.
         b.provider_ref is not null and btrim(coalesce(b.provider_ref, '')) <> '',
         v.booking_url,
         v.website_url,
         b.last_error
    from app.date_plans p
    left join app.date_bookings b on b.plan_id = p.id
    left join app.date_plan_options o on o.id = coalesce(b.option_id, p.selected_option_id)
    left join app.venues v on v.id = o.venue_id
   where p.id = p_plan_id;
end;
$fn$;

revoke all on function app.booking_status(uuid, uuid) from public, anon, authenticated;

commit;
