-- 0067_provider_venues.sql
-- M9-B. Google Places (New) as a venue SOURCE, without Google Places becoming our venue
-- database.
--
-- Spec: FDD 5.12 / A5 / E2, the M9-B authorization (Google Places storage rules), rules 7,
-- 43, 45, 54. Provider facts read from Google's own pages 2026-11-17 and recorded in
-- Milestones/M9/M9B-Places-Provider-Gate.md.
--
-- WHAT A PROVIDER ROW HOLDS, AND NOTHING ELSE:
--
--   * `provider_ref` — the Google place ID. Google's policies permit storing place IDs
--     indefinitely, and recommend refreshing one older than twelve months, which is what
--     `ref_checked_at` is for;
--   * `jurisdiction_code` — OUR determination, resolved from the provider's address
--     components at selection and checked against `policy.jurisdictions`. It drives the
--     drinking-age rule, the cross-border notice and the currency;
--   * `currency_code` — OUR policy data (`policy.country_currency`), from the jurisdiction,
--     never from the provider;
--   * `alcohol_service` — OUR classification, derived through `app.provider_type_alcohol`
--     from the provider's type at selection. The type itself is not kept.
--
-- WHAT IT NEVER HOLDS: the name, address, hours, website, booking link, price level,
-- rating, reviews or photo resource name. Google's terms give those no caching exception,
-- and its Place Photos page says a photo name cannot be cached at all. They are fetched at
-- render time and discarded, and a TABLE CONSTRAINT refuses a provider row that carries
-- any of them — a review note is not a control.

begin;

-- ---------------------------------------------------------------- currency, as policy
-- Which currency a country prices in. DATA, not a branch on country (rule 7), so the
-- venue's currency comes from a row someone can read rather than from code that happens to
-- know Canada uses dollars.
create table policy.country_currency (
  country       text primary key,
  currency_code char(3) not null,
  created_at    timestamptz not null default now(),

  constraint country_currency_upper check (currency_code = upper(currency_code)),
  constraint country_currency_known check (country in ('CA', 'US'))
);

comment on table policy.country_currency is
  'The currency a venue prices in, by the venue''s country. Displayed with the price band
   and never converted (FDD A5). A country with no row FAILS CLOSED: a provider venue there
   cannot be selected rather than being shown in a guessed currency.';

insert into policy.country_currency (country, currency_code) values
  ('CA', 'CAD'),
  ('US', 'USD');

alter table policy.country_currency enable row level security;
revoke all on policy.country_currency from public, anon, authenticated;

-- ---------------------------------------------------------------- the provider row
alter table app.venues
  alter column name drop not null,
  alter column address_line drop not null,
  add column provider_ref   text,
  -- WHEN WE LAST CONFIRMED THE PLACE ID STILL RESOLVES. Google recommends refreshing a
  -- place ID older than twelve months; this is the date that makes the refresh possible.
  add column ref_checked_at timestamptz,
  add constraint venues_source_known
    check (source in ('dev_fixture', 'google_places')),
  -- A FIXTURE IS DISPLAYED FROM ITS OWN ROW, so it must have something to display.
  add constraint venues_fixture_has_display
    check (source <> 'dev_fixture' or (name is not null and address_line is not null)),
  -- A PROVIDER ROW HOLDS A REFERENCE AND OUR OWN DETERMINATIONS, and refuses every
  -- display field. This is the storage rule as a constraint, not as a promise.
  add constraint venues_provider_holds_no_display
    check (
      source <> 'google_places'
      or (
        provider_ref is not null and btrim(provider_ref) <> ''
        and name is null and address_line is null and opening_hours is null
        and website_url is null and booking_url is null and photo_ref is null
        and price_band is null and category is null
      )
    );

create unique index venues_provider_ref_unique
  on app.venues (source, provider_ref)
  where provider_ref is not null;

comment on column app.venues.provider_ref is
  'The provider''s stable place ID — the only provider field kept. Display content is
   fetched at render time and never stored (venues_provider_holds_no_display).';

-- An option at a provider venue has no name to copy. The column was a fixture-era
-- convenience; the projection resolves display at render time instead.
alter table app.date_plan_options alter column venue_name drop not null;

-- ---------------------------------------------------------------- provider type -> alcohol
-- WHICH PROVIDER TYPES ESTABLISH THAT A VENUE SERVES ALCOHOL, as data (rule 7). Only types
-- whose whole definition is serving alcohol are listed. A restaurant MAY serve wine, and
-- that is deliberately not enough: M9-A's rule covers buying or drinking alcohol, and the
-- classification must not widen past it (rule 81). An unlisted type is `unknown`, which
-- leaves the date type and the structured declaration to decide, exactly as for fixtures.
create table app.provider_type_alcohol (
  provider        text not null,
  provider_type   text not null,
  alcohol_service app.venue_alcohol not null,
  primary key (provider, provider_type)
);

insert into app.provider_type_alcohol (provider, provider_type, alcohol_service) values
  ('google_places', 'bar',           'serves'),
  ('google_places', 'pub',           'serves'),
  ('google_places', 'wine_bar',      'serves'),
  ('google_places', 'cocktail_bar',  'serves'),
  ('google_places', 'lounge_bar',    'serves'),
  ('google_places', 'sports_bar',    'serves'),
  ('google_places', 'irish_pub',     'serves'),
  ('google_places', 'bar_and_grill', 'serves'),
  ('google_places', 'beer_garden',   'serves'),
  ('google_places', 'brewpub',       'serves'),
  ('google_places', 'brewery',       'serves'),
  ('google_places', 'winery',        'serves'),
  ('google_places', 'night_club',    'serves');

alter table app.provider_type_alcohol enable row level security;
revoke all on app.provider_type_alcohol from public, anon, authenticated;

-- ---------------------------------------------------------------- what is sent
-- THE AREA AS THE PROVIDER SHOULD READ IT. A search area's display name is ours ("Toronto
-- — Downtown"); this is the phrase sent in the text query. It is a place NAME, never a
-- point (rules 43, 54).
alter table app.search_areas add column provider_query text;

update app.search_areas set provider_query = 'Downtown Toronto, ON'
 where name = 'Toronto — Downtown';
update app.search_areas set provider_query = 'West End, Toronto, ON'
 where name = 'Toronto — West End';
update app.search_areas set provider_query = 'Beltline, Calgary, AB'
 where name = 'Calgary — Beltline';
update app.search_areas set provider_query = 'Plateau-Mont-Royal, Montréal, QC'
 where name = 'Montréal — Plateau';
update app.search_areas set provider_query = 'Manhattan, New York, NY'
 where name = 'New York — Manhattan';

-- HOW A CATEGORY IS ASKED FOR. One text search per (area, category) the person chose:
-- `included_type` narrows the provider to one type where one exists, and `query_term` is
-- the words. `activity` has no single provider type, so it is words alone.
create table app.venue_category_provider (
  category      app.venue_category not null,
  provider      text not null,
  included_type text,
  query_term    text not null,
  primary key (category, provider)
);

insert into app.venue_category_provider (category, provider, included_type, query_term) values
  ('restaurant', 'google_places', 'restaurant',    'restaurants'),
  ('cafe',       'google_places', 'cafe',          'cafes'),
  ('bar',        'google_places', 'bar',           'bars'),
  ('cinema',     'google_places', 'movie_theater', 'movie theaters'),
  ('activity',   'google_places', null,            'things to do'),
  ('outdoors',   'google_places', 'park',          'parks');

alter table app.venue_category_provider enable row level security;
revoke all on app.venue_category_provider from public, anon, authenticated;

-- ---------------------------------------------------------------- the search context
-- What the endpoint needs to ask the provider, and nothing about the person. Eligibility
-- is still the gate: an inert account does not search (rule 14).
create or replace function app.provider_search_context(
  p_actor    uuid,
  p_area_id  uuid,
  p_category app.venue_category,
  p_provider text
)
returns table (
  provider_query    text,
  jurisdiction_code text,
  country           text,
  currency_code     char(3),
  included_type     text,
  query_term        text
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
begin
  if not app.is_interactive(p_actor) then
    raise exception 'not interactive' using errcode = 'insufficient_privilege';
  end if;

  return query
  select a.provider_query, a.jurisdiction_code, j.country, cc.currency_code,
         c.included_type, c.query_term
    from app.search_areas a
    join policy.jurisdictions j on j.code = a.jurisdiction_code
    -- AN INNER JOIN, so a country with no currency row yields no context and therefore
    -- no search: fail closed rather than show prices in a guessed currency.
    join policy.country_currency cc on cc.country = j.country
    join app.venue_category_provider c
      on c.category = p_category and c.provider = p_provider
   where a.id = p_area_id
     and a.provider_query is not null;
end;
$fn$;

revoke all on function app.provider_search_context(uuid, uuid, app.venue_category, text)
  from public, anon, authenticated;

-- WHICH PROVIDER TYPES ARE KNOWN TO SERVE, for a search list to EXPLAIN that a declaration
-- would be overridden there. Explanation only: the classification that binds is made at
-- selection by `record_provider_venue` from the same table.
create or replace function app.provider_serving_types(p_provider text)
returns setof text
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  select t.provider_type from app.provider_type_alcohol t
   where t.provider = p_provider and t.alcohol_service = 'serves';
$fn$;

revoke all on function app.provider_serving_types(text) from public, anon, authenticated;

-- ---------------------------------------------------------------- selection
-- RECORDS A PROVIDER VENUE THE PERSON CHOSE, from facts the SERVER just read from the
-- provider — never from anything the client sent. The jurisdiction must be one we have
-- configured, and its country must have a currency row; either missing FAILS CLOSED, so a
-- venue we cannot gate is a venue nobody can select.
create or replace function app.record_provider_venue(
  p_actor         uuid,
  p_provider      text,
  p_ref           text,
  p_jurisdiction  text,
  p_provider_type text
)
returns uuid
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_country  text;
  v_currency char(3);
  v_alcohol  app.venue_alcohol;
  v_id       uuid;
begin
  if not app.is_interactive(p_actor) then
    raise exception 'not interactive' using errcode = 'insufficient_privilege';
  end if;
  if p_ref is null or btrim(p_ref) = '' then
    raise exception 'provider_ref_required' using errcode = 'invalid_parameter_value';
  end if;

  select j.country into v_country from policy.jurisdictions j where j.code = p_jurisdiction;
  if v_country is null then
    raise exception 'jurisdiction_unsupported' using errcode = 'invalid_parameter_value';
  end if;

  select c.currency_code into v_currency from policy.country_currency c
   where c.country = v_country;
  if v_currency is null then
    raise exception 'currency_unconfigured' using errcode = 'invalid_parameter_value';
  end if;

  select t.alcohol_service into v_alcohol from app.provider_type_alcohol t
   where t.provider = p_provider and t.provider_type = p_provider_type;
  v_alcohol := coalesce(v_alcohol, 'unknown');

  insert into app.venues (source, provider_ref, jurisdiction_code, currency_code,
                          alcohol_service, ref_checked_at, is_dev_fixture)
  values (p_provider, p_ref, p_jurisdiction, v_currency, v_alcohol, now(), false)
  on conflict (source, provider_ref) where provider_ref is not null
  -- THE LATEST PROVIDER READING WINS. A venue that became a bar becomes `serves`, and
  -- confirmation re-classifies against it (0060) — which is the point of re-reading.
  do update set jurisdiction_code = excluded.jurisdiction_code,
                currency_code     = excluded.currency_code,
                alcohol_service   = excluded.alcohol_service,
                ref_checked_at    = excluded.ref_checked_at
  returning id into v_id;

  return v_id;
end;
$fn$;

revoke all on function app.record_provider_venue(uuid, text, text, text, text)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- render-time lookup
-- THE REFERENCE AN OPTION'S DISPLAY IS FETCHED BY, for a participant of its plan only. The
-- client asks by OPTION, never by place ID, so the endpoint cannot be used as a general
-- Places proxy for any place somebody names.
create or replace function app.option_venue_ref(
  p_actor     uuid,
  p_option_id uuid
)
returns table (
  source            text,
  provider_ref      text,
  currency_code     char(3),
  jurisdiction_code text
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_plan uuid;
  v_conv uuid;
  v_elig record;
begin
  select o.plan_id, p.conversation_id into v_plan, v_conv
    from app.date_plan_options o
    join app.date_plans p on p.id = o.plan_id
   where o.id = p_option_id;
  if v_plan is null then
    raise exception 'unknown option' using errcode = 'no_data_found';
  end if;

  select * into v_elig from app.date_plan_eligibility(p_actor, v_conv);
  if not v_elig.permitted then
    raise exception 'refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;

  return query
  select v.source, v.provider_ref, v.currency_code, v.jurisdiction_code
    from app.date_plan_options o
    join app.venues v on v.id = o.venue_id
   where o.id = p_option_id;
end;
$fn$;

revoke all on function app.option_venue_ref(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- the projection
-- Gains the venue's SOURCE so the surface knows which options to fetch display for. The
-- return shape changes, so the function is dropped and recreated (it holds no data).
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
  venue_source       text,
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
         coalesce(v.source, 'dev_fixture'),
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
