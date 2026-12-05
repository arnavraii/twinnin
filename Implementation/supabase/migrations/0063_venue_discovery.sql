-- 0063_venue_discovery.sql
-- M9-B. Venue discovery by a USER-CHOSEN AREA, venue categories, and the external links a
-- date needs — with no coordinate anywhere in any of it.
--
-- Spec: FDD 5.12 / A5, M1 DT-04 / DT-05 / DT-15, BK-01..BK-04. Rules 43, 54.
--
-- HOW SEARCH WORKS WITHOUT A LOCATION. The person picks an AREA by name — the same way
-- somebody says "somewhere downtown" rather than handing over a position. An area is a row
-- with a name and a jurisdiction; it is not a point, not a radius and not a cell, and no
-- user coordinate is read, stored or sent to anybody to produce it.
--
-- THIS IS NOT A WEAKER VERSION OF A GEO SEARCH, it is a different question. "What is near
-- me" requires knowing where someone is; "what is in this area" does not, and the second
-- question is the one the product actually needs to plan a date somebody will travel to.
-- When a provider arrives, the area's name is what gets sent — never the user's position
-- (rule 43), and never because the provider happens to accept coordinates.
--
-- NO `app.search_queries` TABLE AND NO SEARCH LOG. A venue search is transient by design
-- (FDD E2): what somebody looked for, where and when is a movement profile assembled one
-- row at a time, and the only reliable way not to build one is to have nowhere to put it.

begin;

-- ---------------------------------------------------------------- areas
create table app.search_areas (
  id                uuid primary key default gen_random_uuid(),
  name              text not null,
  jurisdiction_code text not null references policy.jurisdictions(code),
  -- The order a human would expect them in, not a distance from anybody.
  sort_order        smallint not null default 0,
  is_dev_fixture    boolean not null default true,
  created_at        timestamptz not null default now()
);

comment on table app.search_areas is
  'A user-chosen search area: a NAME and a jurisdiction. Not a point, not a radius, not a
   cell. Venue search takes one of these instead of a user position, so no coordinate is
   read, stored or sent (rules 43, 54). A provider receives the AREA NAME, never the
   person''s location.';

alter table app.search_areas enable row level security;
revoke all on app.search_areas from public, anon, authenticated;

insert into app.search_areas (name, jurisdiction_code, sort_order) values
  ('Toronto — Downtown',  'CA-ON', 1),
  ('Toronto — West End',  'CA-ON', 2),
  ('Calgary — Beltline',  'CA-AB', 3),
  ('Montréal — Plateau',  'CA-QC', 4),
  ('New York — Manhattan','US-NY', 5);

-- ---------------------------------------------------------------- categories
create type app.venue_category as enum (
  'restaurant', 'cafe', 'bar', 'cinema', 'activity', 'outdoors'
);

-- WHICH CATEGORIES A DATE TYPE SHOULD OFFER, as data rather than a condition (rule 7).
-- A type can map to several categories and a category can serve several types: dinner is
-- restaurants, drinks is bars, and `custom` deliberately maps to everything because the
-- person is describing something we did not anticipate.
create table app.date_type_categories (
  date_type text not null references app.date_type_traits(date_type),
  category  app.venue_category not null,
  primary key (date_type, category)
);

insert into app.date_type_categories (date_type, category) values
  ('dinner',   'restaurant'),
  ('coffee',   'cafe'),
  ('drinks',   'bar'),
  ('movie',    'cinema'),
  ('activity', 'activity'),
  ('outdoors', 'outdoors'),
  -- Custom offers everything. It is the type for the thing nobody listed, and narrowing
  -- its venues would make it the type for the thing nobody listed in a cafe.
  ('custom',   'restaurant'), ('custom', 'cafe'), ('custom', 'bar'),
  ('custom',   'cinema'), ('custom', 'activity'), ('custom', 'outdoors');

alter table app.date_type_categories enable row level security;
revoke all on app.date_type_categories from public, anon, authenticated;

-- ---------------------------------------------------------------- venue detail
alter table app.venues
  add column area_id        uuid references app.search_areas(id),
  add column category_key   app.venue_category,
  -- EXTERNAL LINKS, stored as given. Validated before launch, never auto-followed.
  add column website_url    text,
  add column booking_url    text,
  -- A PROVIDER'S PHOTO REFERENCE, never image bytes. Caching a provider's photography is
  -- restricted by its terms, and storing a reference keeps us on the right side of that
  -- while the surface fetches at render time under those terms (M9-B media decision).
  add column photo_ref      text,
  add column price_band     smallint,
  -- WHERE THIS VENUE CAME FROM. `dev_fixture` today; a provider name when one is approved,
  -- so a row can never silently change provenance.
  add column source         text not null default 'dev_fixture',
  add constraint venues_price_band_range
    check (price_band is null or price_band between 1 and 4),
  add constraint venues_links_are_https
    check (
      (website_url is null or website_url like 'https://%')
      and (booking_url is null or booking_url like 'https://%')
    );

comment on column app.venues.photo_ref is
  'A PROVIDER REFERENCE, never image bytes. Provider photo terms restrict copying and
   caching; a reference lets the surface fetch under those terms and lets us delete nothing
   because we stored nothing.';
comment on column app.venues.price_band is
  '1-4, the venue''s own band. Displayed with the venue''s CURRENCY and never converted
   (FDD A5) — there is deliberately no amount column, because an amount with no currency
   beside it is how an in-app conversion gets invented.';

-- The DEV fixtures gain their area, category and links.
update app.venues set
  area_id = (select id from app.search_areas where name = 'Toronto — West End'),
  category_key = 'bar', price_band = 3,
  website_url = 'https://barraval.com'
 where name = 'Bar Raval';
update app.venues set
  area_id = (select id from app.search_areas where name = 'Toronto — Downtown'),
  category_key = 'cafe', price_band = 1,
  website_url = 'https://darkhorseespresso.com'
 where name = 'Dark Horse Espresso';
update app.venues set
  area_id = (select id from app.search_areas where name = 'Toronto — West End'),
  category_key = 'outdoors', price_band = null
 where name = 'Trinity Bellwoods Park';
update app.venues set
  area_id = (select id from app.search_areas where name = 'Calgary — Beltline'),
  category_key = 'bar', price_band = 2
 where name = 'The Gaslamp';
update app.venues set
  area_id = (select id from app.search_areas where name = 'Montréal — Plateau'),
  category_key = 'bar', price_band = 3
 where name = 'Le Mal Nécessaire';
update app.venues set
  area_id = (select id from app.search_areas where name = 'New York — Manhattan'),
  category_key = 'bar', price_band = 4,
  booking_url = 'https://resy.com/cities/ny/pdt'
 where name = 'Please Don''t Tell';

-- A venue with a LONG NAME, NO HOURS, NO PHOTO and NO LINKS: the row that breaks a
-- confident layout, kept as a fixture precisely so the surface has to survive it.
insert into app.venues
  (name, jurisdiction_code, currency_code, address_line, category_key, area_id,
   alcohol_service, opening_hours, price_band)
values
  ('The Extraordinarily Long And Quite Unreasonably Named Neighbourhood Bistro & Wine Room',
   'CA-ON', 'CAD', '1 Long Name Lane, Toronto', 'restaurant',
   (select id from app.search_areas where name = 'Toronto — Downtown'),
   'serves', null, 4);

create index venues_area_category on app.venues (area_id, category_key);

commit;
