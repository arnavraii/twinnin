-- 0116 — CR-061 (approved by the product owner 2026-11-27): remove server-side beta invitations. PART 1 of 2: SWITCH.
--
-- The closed beta is controlled by store distribution (Play closed testing, TestFlight) — M11-G G-E1 option A.
-- This migration turns the CR-057 machinery OFF without dropping anything (rule 53, expand/contract); 0117 drops it
-- after the functions that call it are redeployed.
--
--   * provisioning no longer reads an invitation: app.provision_user_core is 0101's body minus the CR-057 refusal;
--   * the invitation_required / invitation_only policy columns are no longer read by anything once the functions are
--     redeployed; 0117 drops them (no policy row is edited here);
--   * nobody holds a beta_invitations.* permission, and the least-privilege trigger now refuses that permission to
--     EVERY role and refuses ANY permission to the retired beta_operations role, so neither can come back by an edit.
--     (PostgreSQL cannot drop an enum value safely, so `beta_operations` stays in app.operator_role, inert.)
begin;

-- ---------------------------------------------------------------- 2. provisioning, without the invitation refusal
create or replace function app.provision_user_core(
  p_user_id           uuid,
  p_jurisdiction_code text,
  p_locale            text    default 'en-CA',
  p_correlation_id    uuid    default null
)
returns table (
  user_id            uuid,
  jurisdiction_code  text,
  locale             text,
  age_eligibility_state app.age_eligibility_state,
  created             boolean
)
language plpgsql
security definer
set search_path = app, policy, audit, pg_temp
as $$
declare
  v_existing app.users%rowtype;
  v_open     boolean;
begin
  if p_user_id is null then
    raise exception 'user_id_required' using errcode = '22023';
  end if;

  -- IDEMPOTENCE FIRST (0029): an existing account reconciles before any validation.
  select * into v_existing from app.users u where u.id = p_user_id;
  if found then
    if v_existing.deleted_at is not null then
      raise exception 'account_deleted' using errcode = '23505';
    end if;
    return query
      select v_existing.id, v_existing.jurisdiction_code, v_existing.locale,
             v_existing.age_eligibility_state, false;
    return;
  end if;

  v_open := policy.registration_permitted(p_jurisdiction_code);
  if v_open is null then
    raise exception 'jurisdiction_unknown' using errcode = '23503';
  end if;
  if not v_open then
    raise exception 'registration_closed' using errcode = '23514';
  end if;

  if p_locale not in ('en-CA', 'en-US', 'fr-CA') then
    raise exception 'locale_unsupported' using errcode = '23514';
  end if;

  insert into app.users (id, jurisdiction_code, locale)
  values (p_user_id, p_jurisdiction_code, p_locale);

  perform app.audit_write(
    p_event_type     => 'user.provisioned',
    p_subject_type   => 'user',
    p_subject_id     => p_user_id::text,
    p_actor_type     => 'service',
    p_on_behalf_of   => p_user_id,
    p_after          => jsonb_build_object(
                          'jurisdiction_code', p_jurisdiction_code,
                          'locale', p_locale,
                          'age_eligibility_state', 'unknown',
                          'retention_class', 'abandoned_unverified_account'),
    p_reason         => 'account provisioned on first authenticated request',
    p_correlation_id => p_correlation_id
  );

  return query
    select u.id, u.jurisdiction_code, u.locale, u.age_eligibility_state, true
      from app.users u where u.id = p_user_id;
end;
$$;
comment on function app.provision_user_core is
  'CR-043 / CR-055 / CR-061. Provisioning logic: idempotent reconcile, registration_permitted, locale, audit.
   CR-057''s invitation refusal was removed by CR-061 (store distribution controls the closed beta). Called only by
   app.provision_user.';
revoke all on function app.provision_user_core from public, anon, authenticated;

-- ---------------------------------------------------------------- 3. the permissions, retired
delete from policy.operator_permissions where permission like 'beta_invitations.%';

create or replace function policy.beta_operations_least_privilege() returns trigger
language plpgsql as $$
begin
  -- CR-061: beta invitations no longer exist. Their permissions are held by NO role, and the retired
  -- beta_operations role holds NOTHING.
  if new.permission like 'beta_invitations.%' then
    raise exception 'beta_invitations permissions were retired by CR-061' using errcode = 'insufficient_privilege';
  end if;
  if new.role::text = 'beta_operations' then
    raise exception 'the beta_operations role was retired by CR-061 and holds no permission'
      using errcode = 'insufficient_privilege';
  end if;
  return new;
end $$;
revoke all on function policy.beta_operations_least_privilege() from public, anon, authenticated;
comment on trigger operator_permissions_beta_operations on policy.operator_permissions is
  'CR-061. beta_invitations.* is held by no role, and the retired beta_operations role holds nothing.';

commit;
