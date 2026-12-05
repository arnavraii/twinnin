-- 0073_safety_resources.sql — M9-D. Per-jurisdiction safety resources (M0 C10, FDD A4/5.13).
--
-- Crisis lines, support resources and emergency / law-enforcement routing are POLICY DATA by
-- country and province/state (rule 7), never strings in the client. A resource row says what
-- it is, where it applies, which languages it serves, where the fact came from and when it
-- was checked, when it takes effect and when it is due for review, and whether it is active —
-- and every change is a NEW VERSION, never an edit, so what a person was shown can always be
-- reconstructed (rule 45).
--
-- NOTHING HERE IS PRESENTED AS VERIFIED. Each seeded row cites an official source read on
-- 2026-11-18 and is `cited_unverified`: production designation needs a named human to check
-- it, which `policy.safety_resources_verified()` answers mechanically (the drinking-age
-- precedent, 0055). Only national rows with an official source are seeded; provincial/state
-- rows and police non-emergency routing are SUPPORTED and EMPTY until an authoritative
-- source is read — an invented crisis number is the worst possible fixture.

begin;

create type policy.safety_resource_type as enum
  ('emergency', 'crisis', 'sexual_violence', 'support', 'police_non_emergency');
create type policy.safety_resource_status as enum ('cited_unverified', 'verified');
create type policy.safety_resource_state as enum ('active', 'inactive');

create table policy.safety_resources (
  id                uuid primary key default gen_random_uuid(),
  -- STABLE across versions: 'ca-988'. The version is what changes.
  resource_key      text not null,
  version           integer not null,
  -- 'CA' / 'US' for a whole country, or an ISO 3166-2 code for one province or state.
  jurisdiction_code text not null,
  resource_type     policy.safety_resource_type not null,
  -- The organisation's OWN names. A missing French name is left missing — never translated
  -- here (rule 9); the client shows the official name it has.
  name_en           text not null,
  name_fr           text,
  -- How to reach it. Digits only for phone and text, so a launcher can only ever dial.
  phone             text,
  sms               text,
  url               text,
  languages         text[] not null,
  -- PROVENANCE. A row with no official source does not exist.
  source_url        text not null,
  source_checked_on date not null,
  status            policy.safety_resource_status not null default 'cited_unverified',
  verified_by       text,
  verified_on       date,
  effective_from    date not null,
  review_due        date not null,
  state             policy.safety_resource_state not null default 'active',
  created_at        timestamptz not null default now(),

  constraint safety_resources_version unique (resource_key, version),
  constraint safety_resources_jurisdiction
    check (jurisdiction_code in ('CA', 'US') or jurisdiction_code ~ '^(CA|US)-[A-Z]{2}$'),
  constraint safety_resources_reachable check (coalesce(phone, sms, url) is not null),
  constraint safety_resources_digits
    check ((phone is null or phone ~ '^[0-9]{3,15}$') and (sms is null or sms ~ '^[0-9]{3,15}$')),
  constraint safety_resources_https
    check ((url is null or url ~ '^https://[^/@\s]+(/\S*)?$') and source_url ~ '^https://[^/@\s]+(/\S*)?$'),
  constraint safety_resources_languages
    check (cardinality(languages) > 0 and languages <@ array['en', 'fr']),
  constraint safety_resources_verified_named
    check (status <> 'verified' or (verified_by is not null and verified_on is not null)),
  constraint safety_resources_review_after check (review_due > effective_from)
);

comment on table policy.safety_resources is
  'M0 C10. Per-jurisdiction safety resources as versioned, append-only policy data. No
   personal data. Retention: permanent policy history (rule 45), superseded by new versions,
   never deleted.';

-- APPEND-ONLY. A correction is a new version; withdrawal is a new version with state
-- `inactive`. An edit would erase what somebody was shown.
create or replace function policy.safety_resources_append_only() returns trigger
language plpgsql as $fn$
begin
  raise exception 'policy.safety_resources is append-only: insert a new version'
    using errcode = 'insufficient_privilege';
end;
$fn$;

create trigger safety_resources_append_only
  before update or delete on policy.safety_resources
  for each row execute function policy.safety_resources_append_only();

alter table policy.safety_resources enable row level security;
revoke all on policy.safety_resources from public, anon, authenticated;

-- ---------------------------------------------------------------- the seed (2026-11-18)
-- Four national rows, each from the official page named. `cited_unverified` throughout.
insert into policy.safety_resources
  (resource_key, version, jurisdiction_code, resource_type, name_en, name_fr, phone, sms, url,
   languages, source_url, source_checked_on, effective_from, review_due)
values
  ('ca-emergency', 1, 'CA', 'emergency', '9-1-1', '9-1-1', '911', null, null,
   array['en', 'fr'], 'https://crtc.gc.ca/eng/phone/911/', '2026-11-18', '2026-11-18', '2027-05-18'),
  ('us-emergency', 1, 'US', 'emergency', '911', null, '911', null, null,
   array['en'], 'https://www.911.gov/', '2026-11-18', '2026-11-18', '2027-05-18'),
  -- The official French name was not confirmed from the source: left null, not translated.
  ('ca-988', 1, 'CA', 'crisis', '9-8-8: Suicide Crisis Helpline', null, '988', '988',
   'https://988.ca/', array['en', 'fr'], 'https://988.ca/', '2026-11-18', '2026-11-18', '2027-05-18'),
  ('us-988', 1, 'US', 'crisis', '988 Suicide & Crisis Lifeline', null, '988', '988',
   'https://988lifeline.org/', array['en'], 'https://988lifeline.org/', '2026-11-18',
   '2026-11-18', '2027-05-18');

-- ---------------------------------------------------------------- resolution
-- The CURRENT version of each resource that applies to a jurisdiction: the country's rows
-- and that province's or state's own, the specific first within a type. Inactive or not yet
-- effective versions resolve to nothing. Every row names its version (rule 45).
create or replace function app.safety_resources_in(p_jurisdiction text)
returns table (
  resource_key text, version integer, jurisdiction_code text, resource_type text,
  name_en text, name_fr text, phone text, sms text, url text, languages text[],
  status text, review_due date
)
language sql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
  with current as (
    select distinct on (r.resource_key) r.*
      from policy.safety_resources r
     where r.effective_from <= current_date
     order by r.resource_key, r.version desc
  )
  select c.resource_key, c.version, c.jurisdiction_code, c.resource_type::text,
         c.name_en, c.name_fr, c.phone, c.sms, c.url, c.languages, c.status::text, c.review_due
    from current c
   where c.state = 'active'
     and (c.jurisdiction_code = p_jurisdiction or c.jurisdiction_code = split_part(p_jurisdiction, '-', 1))
   order by array_position(enum_range(null::policy.safety_resource_type), c.resource_type),
            (c.jurisdiction_code = p_jurisdiction) desc, c.resource_key
$fn$;

revoke all on function app.safety_resources_in(text) from public, anon, authenticated;

-- WHERE THE CALLER IS, and — for a confirmed date — WHERE THE DATE IS. Both are decided
-- here, never taken from a request (rule 6): the caller's own jurisdiction, and the venue
-- jurisdiction of a confirmed plan the caller is IN. A cross-border date shows both
-- (M0 9.4). A plan the caller is not in is "not found", like everything else private.
create or replace function app.safety_resources_for(p_actor uuid, p_plan_id uuid default null)
returns table (
  scope text, jurisdiction_code text, display_name_en text, display_name_fr text,
  resource_key text, version integer, resource_type text, name_en text, name_fr text,
  phone text, sms text, url text, languages text[], status text
)
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
declare v_home text; v_date text;
begin
  select u.jurisdiction_code into v_home from app.users u where u.id = p_actor;
  if v_home is null then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;

  if p_plan_id is not null then
    if not exists (select 1 from app.date_plans p
                     join app.conversation_participants cp on cp.conversation_id = p.conversation_id
                    where p.id = p_plan_id and cp.user_id = p_actor) then
      raise exception 'unknown date plan' using errcode = 'no_data_found';
    end if;
    select v.jurisdiction_code into v_date
      from app.date_plans p
      join app.date_plan_options o on o.id = p.selected_option_id
      join app.venues v on v.id = o.venue_id
     where p.id = p_plan_id and p.confirmed_at is not null and p.cancelled_at is null;
  end if;

  return query
  select x.scope, x.jcode, j.display_name_en, j.display_name_fr,
         r.resource_key, r.version, r.resource_type, r.name_en, r.name_fr,
         r.phone, r.sms, r.url, r.languages, r.status
    from (values ('home'::text, v_home, 1),
                 ('date'::text, v_date, 2)) x(scope, jcode, ord)
    join policy.jurisdictions j on j.code = x.jcode
    cross join lateral app.safety_resources_in(x.jcode) r
   -- The date's place only when it differs from home: the same list twice is noise.
   where x.jcode is not null and (x.scope = 'home' or x.jcode <> v_home)
   order by x.ord;
end;
$fn$;

revoke all on function app.safety_resources_for(uuid, uuid) from public, anon, authenticated;

-- PRODUCTION DESIGNATION, answered mechanically: false while any current active row is not
-- verified by a named person. Never a reason to present a row as verified.
create or replace function policy.safety_resources_verified()
returns boolean
language sql
stable
security definer
set search_path = policy, pg_temp
as $fn$
  select not exists (
    select 1 from (
      select distinct on (r.resource_key) r.state, r.status
        from policy.safety_resources r
       where r.effective_from <= current_date
       order by r.resource_key, r.version desc
    ) c
     where c.state = 'active' and c.status <> 'verified')
$fn$;

revoke all on function policy.safety_resources_verified() from public, anon, authenticated;

commit;
