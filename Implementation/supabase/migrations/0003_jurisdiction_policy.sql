-- 0003_jurisdiction_policy.sql
-- Jurisdictional difference is data, not code (rule 7). Effective-dated and versioned,
-- read only through the resolver, cached under a version token.
--
-- Spec: FDD E4 / TDD E6 (Amendment E). Rules 7, 11, 45.
--
-- Policy ROWS for the US state AV matrix and retention periods await counsel's findings
-- (M0 C1, C5-C7, C16). The STRUCTURE does not: a late answer changes data, not code.

begin;

-- ---------------------------------------------------------------- registry
create table policy.jurisdictions (
  code            text primary key,          -- 'CA-ON', 'US-IL' (ISO 3166-2)
  country         text not null,             -- 'CA', 'US'
  subdivision     text not null,
  display_name_en text not null,
  display_name_fr text not null,
  created_at      timestamptz not null default now(),

  constraint jurisdictions_code_fmt check (code ~ '^(CA|US)-[A-Z]{2}$'),
  constraint jurisdictions_country_fmt check (country in ('CA', 'US')),
  constraint jurisdictions_code_matches_country check (code like country || '-%')
);

comment on table policy.jurisdictions is
  'Canada and USA nationwide. Technical availability is national; release is gated per
   jurisdiction (M0 7.2).';

-- Release state is current-value plus audited history, never a deployment (rule 7).
create table policy.jurisdiction_release (
  jurisdiction_code text primary key references policy.jurisdictions(code),
  state             app.release_state not null default 'dev',
  gates_passed      smallint not null default 0,
  approver          text,
  changed_at        timestamptz not null default now(),

  constraint release_gates_range check (gates_passed between 0 and 10),
  -- Ten gates and a named approver before public (M0 7.3).
  constraint release_public_requires_all_gates
    check (state <> 'public' or (gates_passed = 10 and approver is not null))
);

comment on constraint release_public_requires_all_gates on policy.jurisdiction_release is
  'A jurisdiction cannot reach public without all ten readiness gates and a named
   approver. Enforced in the schema so no code path can bypass it.';

-- ---------------------------------------------------------------- versions
create table policy.versions (
  id                uuid primary key default gen_random_uuid(),
  jurisdiction_code text not null references policy.jurisdictions(code),
  version           integer not null,
  effective_from    timestamptz not null,
  effective_to      timestamptz,              -- null = in force
  published_at      timestamptz,
  published_by      text,
  notes             text,

  unique (jurisdiction_code, version),
  constraint versions_version_positive check (version >= 1),
  constraint versions_range_ordered
    check (effective_to is null or effective_to > effective_from)
);

comment on table policy.versions is
  'Effective-dated versions, never overwrites. A law changes on a date, and a session
   played last month was played under the policy in force then (FDD E4).';

-- At most one version in force per jurisdiction at any instant.
create unique index versions_one_in_force
  on policy.versions (jurisdiction_code)
  where effective_to is null;

create index versions_lookup
  on policy.versions (jurisdiction_code, effective_from desc);

-- ---------------------------------------------------------------- policy rows
create table policy.age_content (
  version_id      uuid primary key references policy.versions(id) on delete cascade,
  age_floor       smallint not null,
  drinking_age    smallint,                   -- null where not applicable
  content_ceiling app.intensity_level not null,

  -- 18+ both countries, no jurisdictional variation (M0 decisions)
  constraint age_floor_is_18_plus check (age_floor >= 18),
  constraint drinking_age_range check (drinking_age is null or drinking_age between 18 and 21),
  -- S4 is unauthored and unservable at launch (M0 D-c)
  constraint ceiling_excludes_spicy check (content_ceiling <> 'spicy')
);

create table policy.av_methods (
  version_id   uuid not null references policy.versions(id) on delete cascade,
  method_class policy.av_method_class not null,
  requirement  policy.av_requirement not null,
  notes        text,
  primary key (version_id, method_class)
);

comment on table policy.av_methods is
  'Method classes, not vendors. Illinois BIPA and Texas CUBI make biometric-only
   unviable, so M0 C4 requires a non-biometric path everywhere — asserted by
   policy.assert_non_biometric_path().';

create table policy.locales (
  version_id uuid not null references policy.versions(id) on delete cascade,
  locale     text not null,
  required   boolean not null default false,
  primary key (version_id, locale),
  constraint locales_supported check (locale in ('en-CA', 'en-US', 'fr-CA'))
);

comment on column policy.locales.required is
  'Where a locale is legally required it must be available and complete regardless of
   what any individual user selects (rule 9).';

create table policy.retention (
  version_id      uuid not null references policy.versions(id) on delete cascade,
  data_category   text not null,
  retention_class text not null,
  -- NEVER hardcoded in application code (rule 14). Null = awaiting counsel's finding.
  retention_period interval,
  legal_basis     text,
  primary key (version_id, data_category),

  constraint retention_category_known check (data_category in (
    'abandoned_unverified_account',
    'assurance_result',
    'assurance_artefact',
    'audit_event',
    'profile',
    'messages',
    'game_answers',
    'location_cell',
    'safety_case',
    'operational_logs'
  ))
);

comment on table policy.retention is
  'Multi-regime retention and deletion policy (M0 C16). A NULL retention_period means
   the period is not yet legally established — the application must refuse to act on it
   rather than assume a default.';

-- ---------------------------------------------------------------- cache token
-- Policy must never be stale at the point of decision, and must not be read from disk on
-- every request. The contract: short-lived cache, invalidated by a version token that
-- every policy write advances (FDD E4 / TDD E6).
create table policy.cache_token (
  id      boolean primary key default true,
  token   uuid not null default gen_random_uuid(),
  bumped_at timestamptz not null default now(),
  constraint cache_token_singleton check (id)
);

insert into policy.cache_token (id) values (true);

create or replace function policy.bump_cache_token()
returns trigger
language plpgsql
security definer
set search_path = policy, pg_temp
as $$
begin
  update policy.cache_token
     set token = gen_random_uuid(), bumped_at = now()
   where id;
  return null;
end;
$$;

-- Every policy write advances the token. Statement-level: one bump per statement.
create trigger versions_bump_token after insert or update or delete on policy.versions
  for each statement execute function policy.bump_cache_token();
create trigger age_content_bump_token after insert or update or delete on policy.age_content
  for each statement execute function policy.bump_cache_token();
create trigger av_methods_bump_token after insert or update or delete on policy.av_methods
  for each statement execute function policy.bump_cache_token();
create trigger locales_bump_token after insert or update or delete on policy.locales
  for each statement execute function policy.bump_cache_token();
create trigger retention_bump_token after insert or update or delete on policy.retention
  for each statement execute function policy.bump_cache_token();
create trigger release_bump_token after insert or update or delete on policy.jurisdiction_release
  for each statement execute function policy.bump_cache_token();

-- ---------------------------------------------------------------- resolver
-- THE ONLY READER of policy tables (rule 45). Scattered policy lookups are a defect.

create type policy.resolved as (
  jurisdiction_code text,
  policy_id         uuid,
  policy_version    integer,
  release_state     app.release_state,
  age_floor         smallint,
  drinking_age      smallint,
  content_ceiling   app.intensity_level,
  cache_token       uuid
);

create or replace function policy.resolve(
  p_jurisdiction text,
  p_at           timestamptz default now()
)
returns policy.resolved
language plpgsql
stable
security definer
set search_path = policy, app, pg_temp
as $$
declare
  r policy.resolved;
begin
  select j.code,
         v.id,
         v.version,
         rel.state,
         ac.age_floor,
         ac.drinking_age,
         ac.content_ceiling,
         t.token
    into r
    from policy.jurisdictions j
    join policy.jurisdiction_release rel on rel.jurisdiction_code = j.code
    join policy.versions v
      on v.jurisdiction_code = j.code
     and v.published_at is not null
     and v.effective_from <= p_at
     and (v.effective_to is null or v.effective_to > p_at)
    join policy.age_content ac on ac.version_id = v.id
   cross join policy.cache_token t
   where j.code = p_jurisdiction;

  if r.policy_id is null then
    -- Fail closed. An unresolvable jurisdiction is never treated as permissive.
    raise exception 'no policy in force for jurisdiction % at %', p_jurisdiction, p_at
      using errcode = 'no_data_found';
  end if;

  return r;
end;
$$;

comment on function policy.resolve is
  'Resolves the policy in force at an instant, and returns its version so the caller can
   persist it on the decision (FDD E4). Fails closed: no policy means no permission.';

-- Per-pair rules take the STRICTER of the two jurisdictions (rule 11).
-- effective level = min(ceiling(A), ceiling(B), mutually accepted)
create or replace function policy.pair_ceiling(
  p_jurisdiction_a text,
  p_jurisdiction_b text,
  p_accepted       app.intensity_level default 'spicy',
  p_at             timestamptz default now()
)
returns table (
  effective_ceiling app.intensity_level,
  policy_a_id       uuid,
  policy_a_version  integer,
  policy_b_id       uuid,
  policy_b_version  integer
)
language plpgsql
stable
security definer
set search_path = policy, app, pg_temp
as $$
declare
  a policy.resolved;
  b policy.resolved;
begin
  a := policy.resolve(p_jurisdiction_a, p_at);
  b := policy.resolve(p_jurisdiction_b, p_at);

  -- enum ordering is the intensity ladder, so least() is the stricter-of rule
  return query
  select least(a.content_ceiling, b.content_ceiling, p_accepted)::app.intensity_level,
         a.policy_id, a.policy_version,
         b.policy_id, b.policy_version;
end;
$$;

comment on function policy.pair_ceiling is
  'The rule most likely to be reimplemented incorrectly elsewhere, so it exists once.
   Returns BOTH policy versions because a pair decision is derived from two policies and
   must be able to name both (FDD E4).';

-- M0 C4 is blocking: every jurisdiction must permit at least one non-biometric method.
create or replace function policy.assert_non_biometric_path(p_version_id uuid)
returns void
language plpgsql
stable
set search_path = policy, pg_temp
as $$
begin
  if not exists (
    select 1 from policy.av_methods m
     where m.version_id = p_version_id
       and m.requirement in ('required', 'permitted')
       and m.method_class in ('credit_reference', 'mobile_network', 'vouching', 'document')
  ) then
    raise exception
      'policy version % permits no non-biometric assurance path (M0 C4)', p_version_id
      using errcode = 'restrict_violation';
  end if;
end;
$$;

-- ---------------------------------------------------------------- client exposure
-- Clients may read nothing from the policy schema directly. They receive resolved values
-- from the domain layer, which also records the version on any resulting decision.
revoke all on all tables in schema policy from anon, authenticated;
revoke all on all functions in schema policy from anon, authenticated;

commit;
