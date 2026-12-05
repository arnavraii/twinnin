-- 0055_drinking_age_policy.sql
-- M9-A. The drinking age as VERSIONED POLICY DATA, and the DEV venue fixtures that
-- exercise it.
--
-- Spec: FDD A5, M0 4.1 / C11, D-M9-02 (approved 2026-11-15). Rules 7, 45.
--
-- WHY THIS IS A TABLE AND NEVER A CONDITIONAL. Jurisdictional difference is data (rule 7).
-- A `if country == 'US' then 21` in application code is a defect, and it is also wrong: the
-- US figure is federal only in effect, Canadian provinces each set their own, and both can
-- change without our code changing.
--
-- WHAT THE COLUMNS ARE NAMED FOR. The approved decision says to describe the ACTUAL legal
-- restriction rather than calling everything a "consumption age" — because they are not the
-- same thing. The US minimum is a PURCHASE AND PUBLIC POSSESSION age: most states permit
-- under-21 consumption in some circumstances, so "consumption age 21" would be false. Our
-- use is offering an alcohol-oriented date type at a venue, which is purchase in a public
-- place, so the purchase age is the right value to gate on — but the row says which
-- restriction it represents rather than leaving a reader to assume.
--
-- WHAT IS AND IS NOT VERIFIED. Every row this migration inserts is a **DEV FIXTURE**,
-- marked `provenance = 'dev_fixture'`. The Canadian values match every source consulted, but
-- the sources are SECONDARY — the Canadian Centre on Substance Use and Addiction (2017) and
-- an archived 2006 Health Canada page. The authoritative source is each province's or
-- territory's own liquor legislation, thirteen citations that do not yet exist. **A fixture
-- row may never be presented as legally verified**, and `policy.drinking_age_verified()`
-- exists so that a production readiness check can ask the question mechanically rather than
-- trusting a comment.

begin;

-- ---------------------------------------------------------------- the restriction kinds
create type policy.alcohol_restriction as enum (
  -- The US model: buying or possessing in public is restricted; private consumption is
  -- frequently permitted below the age by state law.
  'purchase_and_public_possession',
  -- The common Canadian provincial model: purchase and consumption are both restricted.
  'purchase_and_consumption'
);

create type policy.policy_provenance as enum (
  -- Authored for development. NOT legally verified. May not be used in production.
  'dev_fixture',
  -- Checked against a primary legal source, cited, dated and signed off by a human.
  'verified'
);

-- ---------------------------------------------------------------- the policy table
create table policy.drinking_age (
  id                uuid primary key default gen_random_uuid(),
  jurisdiction_code text not null references policy.jurisdictions(code),

  minimum_age       smallint not null,
  restriction       policy.alcohol_restriction not null,

  -- APPEND-ONLY VERSIONING. A change INSERTS a row and closes the previous one's
  -- `valid_to`. Nothing is ever updated in place, because a confirmed date plan must stay
  -- explainable under the rule that was in force when it was gated (rule 45).
  valid_from        timestamptz not null default now(),
  valid_to          timestamptz,

  -- The date the LAW took effect, where the statute states one. Distinct from valid_from,
  -- which is when WE started applying it — those differ whenever we learn late.
  effective_date    date,

  provenance        policy.policy_provenance not null,
  authoritative_source text,
  source_checked_at timestamptz,
  checked_by        text,

  created_at        timestamptz not null default now(),

  constraint drinking_age_plausible check (minimum_age between 16 and 25),
  constraint drinking_age_period check (valid_to is null or valid_to > valid_from),
  -- A VERIFIED ROW MUST CARRY ITS EVIDENCE. Without this the `verified` label could be
  -- applied to a value nobody checked, which is the failure this whole column exists to
  -- prevent.
  constraint drinking_age_verified_has_evidence check (
    provenance <> 'verified'
    or (authoritative_source is not null
        and source_checked_at is not null
        and checked_by is not null)
  )
);

comment on table policy.drinking_age is
  'Versioned, append-only drinking-age policy (D-M9-02). Gating is by the VENUE''s
   jurisdiction and applies to BOTH participants (FDD A5, M0 4.1). A change inserts a row
   and closes the previous period; rows are never updated, so a historical confirmed plan
   remains explainable under the rule that produced it (rule 45).';
comment on column policy.drinking_age.restriction is
  'WHAT THE NUMBER ACTUALLY RESTRICTS. The US minimum is purchase and public possession,
   not consumption — calling it a consumption age would be false. Named per row rather than
   assumed from the country.';
comment on column policy.drinking_age.provenance is
  'dev_fixture rows are NOT legally verified and must never be presented as such. Canadian
   provincial values currently rest on SECONDARY sources (CCSA 2017; an archived 2006 Health
   Canada page); each province''s liquor statute is the authoritative source and has not yet
   been cited.';

-- One live row per jurisdiction. A second open period would make "the rule in force" a
-- question with two answers.
create unique index drinking_age_one_live_per_jurisdiction
  on policy.drinking_age (jurisdiction_code)
  where valid_to is null;

create index drinking_age_lookup
  on policy.drinking_age (jurisdiction_code, valid_from desc);

alter table policy.drinking_age enable row level security;
revoke all on policy.drinking_age from public, anon, authenticated;

-- ---------------------------------------------------------------- the resolver
create or replace function policy.drinking_age_at(
  p_jurisdiction text,
  p_at           timestamptz default now()
)
returns table (
  policy_id   uuid,
  minimum_age smallint,
  restriction policy.alcohol_restriction,
  provenance  policy.policy_provenance
)
language sql
stable
security definer
set search_path = policy, pg_temp
as $$
  select d.id, d.minimum_age, d.restriction, d.provenance
    from policy.drinking_age d
   where d.jurisdiction_code = p_jurisdiction
     and d.valid_from <= p_at
     and (d.valid_to is null or d.valid_to > p_at)
   order by d.valid_from desc
   limit 1;
$$;

comment on function policy.drinking_age_at(text, timestamptz) is
  'The rule in force in a jurisdiction at an instant. Returns NO ROW where no rule is
   configured — the caller must fail closed rather than assume a default (rule 67''s
   principle applied to date gating).';

revoke all on function policy.drinking_age_at(text, timestamptz)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- the readiness check
create or replace function policy.drinking_age_verified()
returns table (jurisdiction_code text, provenance policy.policy_provenance)
language sql
stable
security definer
set search_path = policy, pg_temp
as $$
  select d.jurisdiction_code, d.provenance
    from policy.drinking_age d
   where d.valid_to is null
     and d.provenance <> 'verified'
   order by d.jurisdiction_code;
$$;

comment on function policy.drinking_age_verified() is
  'Lists live rules that are NOT legally verified. A production readiness gate asks this
   rather than trusting a comment: every row it returns is a jurisdiction whose primary
   statute has not been cited and signed off (D-M9-02).';

revoke all on function policy.drinking_age_verified() from public, anon, authenticated;

-- ---------------------------------------------------------------- DEV fixture values
--
-- MARKED `dev_fixture` DELIBERATELY AND WITHOUT EXCEPTION. These values are consistent with
-- every source consulted and are NOT legally verified. Replacing them is not a data edit:
-- it is a new row per jurisdiction carrying a primary statutory citation, a checked date and
-- a human's name, after which the old row's period closes.
insert into policy.drinking_age
  (jurisdiction_code, minimum_age, restriction, provenance, authoritative_source)
select j.code,
       case
         when j.country = 'US' then 21
         when j.code in ('CA-AB', 'CA-MB', 'CA-QC') then 18
         else 19
       end,
       case
         when j.country = 'US' then 'purchase_and_public_possession'::policy.alcohol_restriction
         else 'purchase_and_consumption'::policy.alcohol_restriction
       end,
       'dev_fixture',
       case
         when j.country = 'US'
           then 'DEV FIXTURE. Consistent with 23 U.S.C. 158 and the universal state adoption '
                'of 21 for purchase and public possession. Primary state statutes not cited.'
         else 'DEV FIXTURE. Consistent with CCSA (2017) and an archived 2006 Health Canada '
              'page. The provincial/territorial liquor statute is authoritative and is NOT '
              'yet cited. NOT legally verified.'
       end
  from policy.jurisdictions j;

commit;
