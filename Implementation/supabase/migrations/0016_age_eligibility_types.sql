-- 0016_age_eligibility_types.sql
-- New method classes and the age-eligibility state type.
--
-- CR-027 approved 2026-10-31. Standard onboarding no longer requires any biometric
-- method; age ELIGIBILITY gates interaction, and the method combination is selected by
-- jurisdiction, platform and product policy.
--
-- Types only, deliberately. PostgreSQL permits ALTER TYPE ... ADD VALUE inside a
-- transaction but forbids USING the new value in that same transaction, so the values are
-- added here and consumed from 0017 onward.

begin;

-- Non-biometric method classes. All three are new; none involves face geometry,
-- liveness, or any biometric identifier.
alter type policy.av_method_class add value if not exists 'declared_dob';
alter type policy.av_method_class add value if not exists 'platform_age_signal';
alter type policy.av_method_class add value if not exists 'payment_signal';

comment on type policy.av_method_class is
  'Method classes, not vendors. CR-027: declared_dob, platform_age_signal and
   payment_signal are the MVP standard-onboarding classes. biometric_estimation and
   biometric_match remain fully modelled but are NOT part of standard onboarding and
   cannot be enabled without a policy row, a consent record, and the mandatory
   pre-activation legal review (CR-027 decision A).';

-- THE gating state. Distinct from the assurance-attempt machine in 0010, which is
-- retained for step-up.
create type app.age_eligibility_state as enum (
  'unknown',             -- no determination yet; inert and invisible
  'eligible',            -- satisfies the jurisdiction's applicable age requirements
  'ineligible',          -- does not satisfy them; inert and invisible
  'additional_required'  -- cannot interact until a further required check completes
);

comment on type app.age_eligibility_state is
  'Age eligibility is NOT identity (CR-027). It states only that the user satisfies the
   currently applicable age-access requirements. Account verification, and any future
   profile-authenticity or identity verification, are separate concepts and are never
   inferred from this state.';

-- Where a platform age signal came from, and whether one was obtainable at all.
create type app.age_signal_source as enum (
  'apple_declared_age_range',
  'google_play_age_signals',
  'none'
);

create type app.age_signal_availability as enum (
  'available',        -- a signal was returned
  'unavailable',      -- the platform supports it but returned nothing for this user
  'unsupported',      -- the platform/jurisdiction does not offer it
  'not_requested'     -- the client did not ask
);

comment on type app.age_signal_availability is
  'Availability is modelled explicitly because platform coverage is partial and
   jurisdiction-dependent: Apple returns ranges mainly where a law compels it, and Google
   Play was mid-rollout as at 2026-10-31. Absence of a signal must never be treated as a
   negative signal (CR-027 decision D).';

commit;
