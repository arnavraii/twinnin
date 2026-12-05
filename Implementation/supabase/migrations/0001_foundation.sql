-- 0001_foundation.sql
-- Twinnin — M5 foundation: schemas, extensions, enums, helpers.
--
-- Governance: forward-only. Never edit an applied migration; correct it with a new one.
-- Spec: TDD v2.5. Rule 42 (domain layer is the only writer of authoritative state).
--
-- NOTE ON POSTGIS: deliberately NOT enabled. Under the approved location-minimization
-- model (FDD E2 / TDD E4) no persistent exact user coordinate exists, so there is no
-- user geometry to index. PostGIS is introduced in M9 for venue search only, if at all.

begin;

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------- schemas
-- app:   authoritative domain tables. No client write path (rule 42).
-- audit: append-only ledger (rule 44).
-- policy: jurisdiction configuration (rule 45).
create schema if not exists app;
create schema if not exists audit;
create schema if not exists policy;

comment on schema app is
  'Authoritative domain state. Written only by the domain layer under the service role.';
comment on schema audit is
  'Append-only audit ledger. No application update or delete path.';
comment on schema policy is
  'Effective-dated, versioned jurisdiction policy. Ops writes only, audited.';

-- Clients must never reach these schemas directly.
revoke all on schema app    from anon, authenticated;
revoke all on schema audit  from anon, authenticated;
revoke all on schema policy from anon, authenticated;
grant usage on schema policy to authenticated;  -- read-only views are granted explicitly

-- ---------------------------------------------------------------- enums
create type app.verification_state as enum (
  'unverified',   -- account exists, inert and invisible (rule 14)
  'pending',      -- assurance submitted, awaiting outcome
  'verified',
  'rejected'
);

create type app.intensity_level as enum (
  'icebreaker', 'romantic', 'flirty', 'chemistry', 'spicy'
);
comment on type app.intensity_level is
  'spicy (S4) is modelled but unauthored and unservable at launch (M0 D-c).';

create type app.release_state as enum (
  'dev', 'internal', 'closed_beta', 'public'
);

create type app.conversation_scope as enum (
  'temporary_match', 'temporary_game', 'persistent'
);
comment on type app.conversation_scope is
  'Immutable (rule 16). A connection creates a new persistent conversation; it never
   mutates a temporary one.';

create type policy.av_method_class as enum (
  'document',            -- government ID document check
  'biometric_estimation', -- facial age estimation
  'biometric_match',     -- face-to-document match
  'credit_reference',    -- non-biometric
  'mobile_network',      -- non-biometric
  'vouching'             -- non-biometric
);
comment on type policy.av_method_class is
  'Method classes, not vendors. No vendor is selected (M0 C3). At least one
   non-biometric class must be permitted in every jurisdiction (M0 C4).';

create type policy.av_requirement as enum ('required', 'permitted', 'prohibited');

create type audit.actor_type as enum ('user', 'service', 'operator', 'job');

-- ---------------------------------------------------------------- helpers
-- Current request's authenticated user, or null. Used by RLS predicates only.
create or replace function app.current_user_id()
returns uuid
language sql
stable
as $$
  select nullif(
    current_setting('request.jwt.claim.sub', true),
    ''
  )::uuid
$$;

comment on function app.current_user_id is
  'For RLS predicates. RLS is defence in depth and never the sole control over an
   authoritative mutation (rule 42).';

-- Guard installed on every append-only table (rule 44).
create or replace function audit.reject_mutation()
returns trigger
language plpgsql
as $$
begin
  raise exception
    'append-only: % is not permitted on %.%',
    tg_op, tg_table_schema, tg_table_name
    using errcode = 'restrict_violation';
end;
$$;

-- updated_at maintenance
create or replace function app.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

commit;
