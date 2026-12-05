-- 0006_assurance.sql
-- Age assurance: consent, and RESULT ONLY. No artefacts, ever, in this database.
--
-- Spec: FDD E5 / TDD E7 (Amendment E). Rules 12, 46. D-M5-14.
--
-- D-M5-14: provider-held artefacts preferred. Dedicated isolated storage only where
-- provider or legal requirements make it necessary. The primary application database
-- remains RESULT-ONLY.
--
-- Why this matters structurally: because no artefact enters this database, destruction
-- of an artefact is genuine and cannot be undone by restoring this database from backup.
-- The primary backup set holds nothing under a statutory destruction schedule.
--
-- NO VENDOR IS SELECTED. Method CLASSES only (M0 C3, blocking until counsel's biometric
-- opinion lands).

begin;

create type app.assurance_outcome as enum (
  'passed', 'failed', 'inconclusive', 'abandoned', 'expired'
);

create type app.artefact_custody as enum (
  'provider_held',      -- preferred (D-M5-14)
  'isolated_store',     -- only where provider/legal requirements make it necessary
  'none_captured'       -- non-biometric methods that produce no artefact
);

-- ---------------------------------------------------------------- consent
-- No biometric capture without jurisdiction-valid consent recorded FIRST (rule 12).
create table app.assurance_consents (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references app.users(id) on delete cascade,
  method_class      policy.av_method_class not null,
  jurisdiction_code text not null references policy.jurisdictions(code),

  -- the policy version under which consent was taken (rule 45)
  policy_id         uuid not null,
  policy_version    integer not null,

  -- reference to the versioned notice text, never the text itself
  notice_ref        text not null,
  notice_locale     text not null,

  granted_at        timestamptz not null default now(),
  withdrawn_at      timestamptz,

  constraint consent_locale_supported check (notice_locale in ('en-CA', 'en-US', 'fr-CA')),
  constraint consent_withdrawal_after_grant
    check (withdrawn_at is null or withdrawn_at >= granted_at)
);

comment on table app.assurance_consents is
  'BIPA and CUBI require notice and consent; Law 25 requires express consent for
   biometrics. Consent is recorded BEFORE capture, never alongside it (rule 12).';
comment on column app.assurance_consents.notice_ref is
  'Identifier of the versioned notice presented. The notice text lives in the localized
   content catalogue, so that what the user actually saw is reconstructable.';

create index assurance_consents_user_idx on app.assurance_consents (user_id, granted_at desc);

-- A live consent for a biometric method class, or nothing.
create or replace function app.has_live_biometric_consent(
  p_user_id      uuid,
  p_method_class policy.av_method_class
)
returns boolean
language sql
stable
security definer
set search_path = app, pg_temp
as $$
  select exists (
    select 1 from app.assurance_consents c
     where c.user_id = p_user_id
       and c.method_class = p_method_class
       and c.withdrawn_at is null
  )
$$;

-- ---------------------------------------------------------------- results
create table app.assurance_results (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references app.users(id) on delete cascade,

  method_class      policy.av_method_class not null,
  outcome           app.assurance_outcome not null,
  jurisdiction_code text not null references policy.jurisdictions(code),

  policy_id         uuid not null,
  policy_version    integer not null,

  -- Where the artefact lives, and the handle for requesting its destruction.
  artefact_custody  app.artefact_custody not null,
  provider_ref      text,          -- opaque provider-side identifier, not an artefact
  artefact_destroy_due_at timestamptz,
  artefact_destroyed_at   timestamptz,

  consent_id        uuid references app.assurance_consents(id),

  created_at        timestamptz not null default now(),
  expires_at        timestamptz,

  -- A biometric method must name the consent it was taken under (rule 12).
  constraint results_biometric_requires_consent
    check (method_class not in ('biometric_estimation', 'biometric_match')
           or consent_id is not null),
  -- Artefact-producing methods must declare custody and a destruction due date.
  constraint results_artefact_custody_coherent
    check (artefact_custody = 'none_captured' or artefact_destroy_due_at is not null),
  constraint results_destroyed_after_created
    check (artefact_destroyed_at is null or artefact_destroyed_at >= created_at)
);

comment on table app.assurance_results is
  'RESULT ONLY (FDD E5). There is deliberately no column here, and there must never be
   one, that holds a biometric template, facial image, liveness capture, identity
   document image or any comparable artefact. Enforced by review and by
   tests/sql/050_assurance_no_artefacts.sql, which fails on any column whose name or
   type suggests artefact storage.';
comment on column app.assurance_results.provider_ref is
  'Opaque provider-side reference used to request destruction and to reconcile. Not an
   artefact and not reversible to one. Never logged (rule 50).';

create index assurance_results_user_idx on app.assurance_results (user_id, created_at desc);
create index assurance_results_destroy_due_idx
  on app.assurance_results (artefact_destroy_due_at)
  where artefact_destroyed_at is null and artefact_custody <> 'none_captured';

-- ---------------------------------------------------------------- domain functions
-- Record a result and advance verification state together, in one function body.
create or replace function app.record_assurance_result(
  p_user_id          uuid,
  p_method_class     policy.av_method_class,
  p_outcome          app.assurance_outcome,
  p_artefact_custody app.artefact_custody,
  p_provider_ref     text default null,
  p_destroy_due_at   timestamptz default null,
  p_correlation_id   uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = app, policy, audit, pg_temp
as $$
declare
  v_user     app.users;
  v_policy   policy.resolved;
  v_consent  uuid;
  v_result   uuid;
begin
  select * into v_user from app.users where id = p_user_id for update;
  if v_user.id is null then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;

  v_policy := policy.resolve(v_user.jurisdiction_code);

  -- The method must be permitted in this jurisdiction. Fail closed.
  if not exists (
    select 1 from policy.av_methods m
     where m.version_id = v_policy.policy_id
       and m.method_class = p_method_class
       and m.requirement in ('required', 'permitted')
  ) then
    raise exception 'assurance method % is not permitted in %',
      p_method_class, v_user.jurisdiction_code
      using errcode = 'restrict_violation';
  end if;

  -- Biometric methods require a live consent recorded beforehand (rule 12).
  if p_method_class in ('biometric_estimation', 'biometric_match') then
    select c.id into v_consent
      from app.assurance_consents c
     where c.user_id = p_user_id
       and c.method_class = p_method_class
       and c.withdrawn_at is null
     order by c.granted_at desc
     limit 1;

    if v_consent is null then
      raise exception
        'no live consent for biometric method % (rule 12; BIPA/CUBI/Law 25)', p_method_class
        using errcode = 'restrict_violation';
    end if;
  end if;

  insert into app.assurance_results (
    user_id, method_class, outcome, jurisdiction_code,
    policy_id, policy_version, artefact_custody, provider_ref,
    artefact_destroy_due_at, consent_id
  ) values (
    p_user_id, p_method_class, p_outcome, v_user.jurisdiction_code,
    v_policy.policy_id, v_policy.policy_version, p_artefact_custody, p_provider_ref,
    p_destroy_due_at, v_consent
  )
  returning id into v_result;

  perform app.audit_write(
    p_event_type     => 'assurance.result_recorded',
    p_subject_type   => 'user',
    p_subject_id     => p_user_id::text,
    p_actor_type     => 'service',
    p_after          => jsonb_build_object(
                          'method_class', p_method_class,
                          'outcome', p_outcome,
                          'artefact_custody', p_artefact_custody),
    p_policy_id      => v_policy.policy_id,
    p_policy_version => v_policy.policy_version,
    p_correlation_id => p_correlation_id
  );

  -- Advance verification state in the same transaction.
  perform app.set_verification_state(
    p_user_id        => p_user_id,
    p_new_state      => case p_outcome
                          when 'passed' then 'verified'::app.verification_state
                          when 'failed' then 'rejected'::app.verification_state
                          else 'unverified'::app.verification_state
                        end,
    p_actor_type     => 'service',
    p_policy_id      => v_policy.policy_id,
    p_policy_version => v_policy.policy_version,
    p_reason         => 'assurance outcome: ' || p_outcome,
    p_correlation_id => p_correlation_id
  );

  return v_result;
end;
$$;

revoke all on function app.record_assurance_result from public, anon, authenticated;

-- Destruction is confirmable, and the confirmation is itself audited (FDD E5).
create or replace function app.confirm_artefact_destroyed(
  p_result_id uuid,
  p_actor_type audit.actor_type default 'service',
  p_actor_id   uuid default null,
  p_reason     text default null
)
returns void
language plpgsql
security definer
set search_path = app, audit, pg_temp
as $$
declare
  v app.assurance_results;
begin
  select * into v from app.assurance_results where id = p_result_id for update;
  if v.id is null then
    raise exception 'unknown assurance result' using errcode = 'no_data_found';
  end if;
  if v.artefact_custody = 'none_captured' then
    raise exception 'no artefact was captured for this result'
      using errcode = 'restrict_violation';
  end if;
  if v.artefact_destroyed_at is not null then
    return;  -- idempotent
  end if;

  update app.assurance_results
     set artefact_destroyed_at = now()
   where id = p_result_id;

  perform app.audit_write(
    p_event_type     => 'assurance.artefact_destroyed',
    p_subject_type   => 'assurance_result',
    p_subject_id     => p_result_id::text,
    p_actor_type     => p_actor_type,
    p_actor_id       => p_actor_id,
    p_before         => jsonb_build_object('artefact_destroyed_at', null,
                                           'custody', v.artefact_custody),
    p_after          => jsonb_build_object('artefact_destroyed_at', now(),
                                           'custody', v.artefact_custody),
    p_reason         => p_reason,
    p_policy_id      => v.policy_id,
    p_policy_version => v.policy_version
  );
end;
$$;

revoke all on function app.confirm_artefact_destroyed from public, anon, authenticated;

-- Artefacts past their destruction due date and not confirmed destroyed. This is the
-- compliance report that makes a destruction schedule evidenceable rather than asserted.
create or replace view app.assurance_destruction_overdue as
  select id, user_id, method_class, artefact_custody, provider_ref,
         artefact_destroy_due_at,
         now() - artefact_destroy_due_at as overdue_by
    from app.assurance_results
   where artefact_destroyed_at is null
     and artefact_custody <> 'none_captured'
     and artefact_destroy_due_at < now();

-- ---------------------------------------------------------------- RLS
alter table app.assurance_consents enable row level security;
alter table app.assurance_results  enable row level security;

-- A user may see that they consented and that a result exists. Nothing is client-writable:
-- consent is recorded by the domain layer so that it is audited and ordered correctly.
create policy consents_select_own on app.assurance_consents
  for select to authenticated using (user_id = app.current_user_id());
create policy results_select_own on app.assurance_results
  for select to authenticated using (user_id = app.current_user_id());

grant select on app.assurance_consents to authenticated;
grant select (id, user_id, method_class, outcome, created_at, expires_at)
  on app.assurance_results to authenticated;

-- provider_ref, policy columns and custody/destruction columns are NOT client-readable.
revoke all on app.assurance_destruction_overdue from anon, authenticated;

commit;
