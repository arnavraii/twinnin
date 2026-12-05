-- 0017_age_eligibility_model.sql
-- The age-eligibility model: policy requirements, evidence, platform signals, and the
-- separation of concepts CR-027 requires.
--
-- CR-027 decisions applied:
--   A  age eligibility replaces mandatory biometric assurance in standard onboarding
--   C  NO photo-verified feature in MVP: no column, no workflow, no complexity
--   D  a trusted contradicting platform signal is a hard block, modelled richly
--
-- Expand/contract: columns are ADDED. Nothing is dropped and no applied migration is
-- edited (rule 53).

begin;

-- ---------------------------------------------------------------- policy requirements
-- Which combination satisfies the age requirement, per policy version. This is what makes
-- the approach jurisdiction-configurable instead of hardcoded (rule 7).
create table policy.age_assurance_requirements (
  version_id uuid primary key references policy.versions(id) on delete cascade,

  require_declared_dob          boolean not null default true,
  require_account_verification  boolean not null default true,
  -- Where a trusted platform signal is obtainable, must it be consulted?
  platform_signal_required_when_available boolean not null default true,
  -- May we persist the returned age value/range in this jurisdiction? Google Play's API
  -- terms prohibit long-term storage of age data, so this defaults to FALSE and is only
  -- enabled where explicitly permitted (CR-027 decision D, "where permitted").
  platform_signal_storage_permitted boolean not null default false,
  -- Stronger assurance demanded of every user in this jurisdiction (not MVP default).
  require_step_up               boolean not null default false,
  step_up_method_class          policy.av_method_class,

  notes text,

  constraint age_req_step_up_names_method
    check (not require_step_up or step_up_method_class is not null)
);

comment on table policy.age_assurance_requirements is
  'CR-027. A jurisdiction with no row has NO configured combination, so eligibility cannot
   be established there and the user stays inert — fail closed.';

comment on column policy.age_assurance_requirements.require_step_up is
  'Universal step-up for a jurisdiction. Default false: MVP standard onboarding requires no
   biometric method anywhere. Setting this true with a biometric step_up_method_class
   additionally requires the pre-activation legal review (CR-027 decision A/E).';

create trigger age_req_bump_token
  after insert or update or delete on policy.age_assurance_requirements
  for each statement execute function policy.bump_cache_token();

alter table policy.age_assurance_requirements enable row level security;

-- ---------------------------------------------------------------- users: five concepts
-- CR-027 requires that one generic `verified` state not stand for everything.
alter table app.users
  add column age_eligibility_state app.age_eligibility_state not null default 'unknown',
  add column age_eligible_at timestamptz,
  add column age_eligibility_policy_id uuid,
  add column age_eligibility_policy_version integer,
  -- Concept 2: account verification (phone/email). Distinct from age eligibility.
  add column account_verified_at timestamptz;

comment on column app.users.age_eligibility_state is
  'THE GATING STATE (CR-027). Replaces verification_state as the interaction gate.
   verification_state is retained and re-scoped to the assurance-ATTEMPT lifecycle used by
   step-up.';
comment on column app.users.account_verified_at is
  'Concept 2 — account verification. NEVER implies age eligibility, and age eligibility
   never implies this.';

-- Concepts 3 and 4 are DELIBERATELY ABSENT (CR-027 decision C):
--   photo_verified_at    — no Photo Verified feature in MVP, so no column and no workflow
--   identity_verified_at — future identity verification, not MVP
-- They remain distinct CONCEPTS, recorded in FDD G1, and are added when implemented.
-- Adding unused nullable columns now would be the "unnecessary schema complexity" the
-- decision excludes, and an unused verification column invites something to start writing
-- to it.

-- An eligible user must name the policy that judged them so (FDD E4).
alter table app.users
  add constraint users_eligible_names_policy
  check (age_eligibility_state <> 'eligible'
         or (age_eligibility_policy_id is not null
             and age_eligibility_policy_version is not null
             and age_eligible_at is not null));

create index users_age_eligibility_idx on app.users (age_eligibility_state)
  where deleted_at is null;

-- ---------------------------------------------------------------- evidence
-- What actually made someone eligible. Append-only: this is the record a regulator or an
-- auditor asks for.
create table app.age_eligibility_evidence (
  id             bigint generated always as identity primary key,
  user_id        uuid not null references app.users(id) on delete cascade,
  method_class   policy.av_method_class not null,
  satisfied      boolean not null,
  jurisdiction_code text not null references policy.jurisdictions(code),
  policy_id      uuid not null,
  policy_version integer not null,
  observed_at    timestamptz not null default now(),
  -- opaque detail only; never an age value (see platform_age_signals for that)
  detail_code    text,

  constraint evidence_detail_is_code
    check (detail_code is null or detail_code ~ '^[a-z][a-z0-9_.]{1,47}$')
);

create index age_evidence_user_idx on app.age_eligibility_evidence (user_id, observed_at desc);

create trigger age_evidence_no_update
  before update on app.age_eligibility_evidence
  for each row execute function audit.reject_mutation();
create trigger age_evidence_no_delete
  before delete on app.age_eligibility_evidence
  for each row execute function audit.reject_mutation();

comment on table app.age_eligibility_evidence is
  'Append-only. detail_code is a CODE, never prose and never an age value (rule 50).';

-- ---------------------------------------------------------------- platform signals
-- CR-027 decision D, modelled as specified: source, type, returned value where permitted,
-- availability, evaluated jurisdiction, policy version, decision, timestamp.
--
-- Deliberately NOT a simple equality against declared DOB.
create table app.platform_age_signals (
  id                bigint generated always as identity primary key,
  user_id           uuid not null references app.users(id) on delete cascade,

  signal_source     app.age_signal_source not null,
  signal_type       text not null,
  availability      app.age_signal_availability not null,

  -- The returned age/range/category, ONLY where policy permits storing it. Null whenever
  -- platform_signal_storage_permitted is false, which is the default.
  returned_value    text,
  -- The derived fact we always keep: did a trusted signal assert the user meets the
  -- jurisdiction minimum? Null where no usable signal was returned.
  asserts_meets_minimum boolean,
  trusted           boolean not null default false,

  evaluated_jurisdiction text not null references policy.jurisdictions(code),
  policy_id         uuid not null,
  policy_version    integer not null,

  eligibility_decision app.age_eligibility_state not null,
  observed_at       timestamptz not null default now(),

  constraint signal_type_fmt check (signal_type ~ '^[a-z][a-z0-9_.]{1,47}$'),
  -- A value may only be present when a signal was actually available.
  constraint signal_value_requires_availability
    check (returned_value is null or availability = 'available'),
  -- A usable assertion requires an available signal.
  constraint signal_assertion_requires_availability
    check (asserts_meets_minimum is null or availability = 'available')
);

comment on table app.platform_age_signals is
  'CR-027 decision D. Never exposed to another user, at any precision, under any
   circumstance — there is no RLS policy granting read access to anyone but the subject,
   and no product surface reads it. `returned_value` is populated ONLY where
   policy.age_assurance_requirements.platform_signal_storage_permitted is true, because
   Google Play''s API terms prohibit long-term storage of age data.';

create index platform_signals_user_idx on app.platform_age_signals (user_id, observed_at desc);

-- ---------------------------------------------------------------- the gate
-- Rewritten: interaction is gated on AGE ELIGIBILITY, not on the assurance-attempt state.
-- Still exactly one function, so the inert-and-invisible rule exists in one place.
create or replace function app.is_interactive(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = app, pg_temp
as $$
  select exists (
    select 1 from app.users u
     where u.id = p_user_id
       and u.age_eligibility_state = 'eligible'
       and u.deleted_at is null
  )
$$;

comment on function app.is_interactive is
  'CR-027: gated on age_eligibility_state, not verification_state. An age-ineligible,
   unknown or additional-required account is inert and invisible — no discoverability,
   likes, matching, Game Now, play, chat, calls or date plans (rule 14).';

-- ---------------------------------------------------------------- audit event types
insert into audit.sensitive_event_types (event_type, rationale) values
  ('age_eligibility.changed',
   'Gates discoverability and all interaction (CR-027). The replacement for the
    verification-state gate'),
  ('age_eligibility.evaluated',
   'Records which evidence combination was considered and under which policy version'),
  ('platform_age_signal.recorded',
   'A trusted contradicting signal is a hard block, so the signal and its decision must be
    evidenced (CR-027 decision D)');

-- ---------------------------------------------------------------- RLS
alter table app.age_eligibility_evidence enable row level security;
alter table app.platform_age_signals    enable row level security;

-- A user may see their own eligibility evidence. No policy grants anyone sight of
-- another user's evidence or signals.
create policy age_evidence_select_own on app.age_eligibility_evidence
  for select to authenticated using (user_id = app.current_user_id());

grant select on app.age_eligibility_evidence to authenticated;

-- Platform signals are NOT client-readable at all, not even by the subject: the returned
-- band is platform-restricted data and nothing in the client needs it.
revoke all on app.platform_age_signals from anon, authenticated;
revoke all on policy.age_assurance_requirements from anon, authenticated;

-- No client write grant on any of the new user columns: app.users remains read-only to
-- clients, so the five concepts can only be set by the domain layer (rule 42).

commit;
