-- 0009_policy_rls.sql
-- Enable RLS on the policy schema.
--
-- Raised by tests/sql/010: policy tables had their client grants revoked but RLS was not
-- enabled. Revoked grants are sufficient today and are the wrong thing to rely on — the
-- failure mode is a later migration granting SELECT for a reporting view and silently
-- exposing the whole jurisdiction matrix. With RLS enabled and no policies, a future
-- grant denies by default instead.
--
-- Forward-only: this is a new migration rather than an edit to 0003 or 0008 (TDD
-- migration strategy).

begin;

alter table policy.jurisdictions            enable row level security;
alter table policy.jurisdiction_release     enable row level security;
alter table policy.versions                 enable row level security;
alter table policy.age_content              enable row level security;
alter table policy.av_methods               enable row level security;
alter table policy.locales                  enable row level security;
alter table policy.retention                enable row level security;
alter table policy.cache_token              enable row level security;
alter table policy.release_gates            enable row level security;
alter table policy.jurisdiction_gate_status enable row level security;

-- No policies, deliberately. Nothing reads these through PostgREST: clients receive
-- resolved values from the domain layer, which also records the version on the decision
-- (rule 45). The resolver functions are SECURITY DEFINER and owned by the migration role,
-- so they are unaffected.

-- One exception is needed: jurisdiction display names are reference data the client needs
-- during onboarding, BEFORE it has a user row, in order to let someone pick where they
-- are. Expose names and codes only — never release state, never policy values.
create view policy.jurisdiction_names
  with (security_invoker = false)
  as select code, country, subdivision, display_name_en, display_name_fr
       from policy.jurisdictions;

grant select on policy.jurisdiction_names to anon, authenticated;

comment on view policy.jurisdiction_names is
  'Onboarding reference data only. Deliberately excludes release state and every policy
   value: whether a jurisdiction is open, and what its ceiling is, are server decisions
   (rule 6).';

commit;
