-- 0101 — CR-057 (approved in direction 2026-11-24, M11-G decision 2): invite-only access to a closed beta, enforced
-- on the server. DEV FOUNDATIONS ONLY: no jurisdiction is made invite-only here, no permission is granted to any
-- role, and no invitation is issued.
--
-- Measured first (M11-G G-E1): `closed_beta` permitted registration and discovery, and nothing anywhere knew what an
-- invitation was. Anyone who resolved to the jurisdiction and held a build could register.
--
-- THE SHAPE:
--   * WHEN an invitation is required is POLICY DATA (rule 7), never a conditional on a state's name:
--       policy.release_state_capabilities.invitation_required  — true for closed_beta (seed), false elsewhere;
--       policy.jurisdiction_release.invitation_only            — a lever that can only TIGHTEN;
--       policy.invitation_required(code)                       — the ONE decision.
--   * app.beta_invitations stores the SHA-256 of a token, NEVER the token. One jurisdiction, an expiry, revocable
--     with a reason, consumed EXACTLY ONCE and then bound to the account that redeemed it.
--   * Issue and revoke check a permission server-side on every call. NO ROLE HOLDS EITHER PERMISSION.
--   * Redemption happens inside provisioning, in the SAME transaction as the account it creates: if provisioning
--     fails, the invitation is not spent; if the invitation is not valid, no account exists.
--   * Unknown, expired, revoked, already-used and wrong-jurisdiction tokens are ONE refusal (`invitation_invalid`),
--     so the endpoint is not an oracle. A used token presented by a different account is refused (replay).
begin;

-- ---------------------------------------------------------------- 1. when an invitation is required (data)
alter table policy.release_state_capabilities
  add column invitation_required boolean not null default false;
update policy.release_state_capabilities set invitation_required = true where release_state = 'closed_beta';

alter table policy.jurisdiction_release
  add column invitation_only boolean not null default false;

comment on column policy.release_state_capabilities.invitation_required is
  'CR-057. Whether a NEW account in a jurisdiction in this state needs a valid beta invitation. Read only through
   policy.invitation_required.';
comment on column policy.jurisdiction_release.invitation_only is
  'CR-057. A lever that can only TIGHTEN: it requires an invitation where the release state would not, and never lifts
   one the state requires. Read only through policy.invitation_required.';

create or replace function policy.invitation_required(p_jurisdiction text)
returns boolean
language sql
stable
security definer
set search_path = policy, pg_temp
as $$
  -- NULL for an unknown jurisdiction (provisioning refuses it as unknown). A state missing from the capability table
  -- requires an invitation: fail closed.
  select r.invitation_only
         or coalesce((select c.invitation_required from policy.release_state_capabilities c
                       where c.release_state = r.state), true)
    from policy.jurisdiction_release r
   where r.jurisdiction_code = p_jurisdiction
$$;
revoke all on function policy.invitation_required(text) from public, anon, authenticated;
comment on function policy.invitation_required is
  'CR-057. THE invitation decision: the release state requires one OR the jurisdiction lever does.';

-- ---------------------------------------------------------------- 2. the invitations
create table app.beta_invitations (
  id                uuid primary key default gen_random_uuid(),
  token_hash        text not null unique check (token_hash ~ '^[0-9a-f]{64}$'),
  jurisdiction_code text not null references policy.jurisdictions(code),
  issued_by         uuid not null references app.operators(id),
  issued_at         timestamptz not null default now(),
  expires_at        timestamptz not null,
  decision_ref      text not null check (btrim(decision_ref) <> ''),
  revoked_at        timestamptz,
  revoked_by        uuid references app.operators(id),
  revoked_reason    text,
  -- Account-bound: set once, at redemption. Account deletion sets it to NULL and leaves redeemed_at, so the token
  -- stays SPENT — deletion never makes an invitation reusable.
  redeemed_by       uuid unique references app.users(id) on delete set null,
  redeemed_at       timestamptz,
  constraint invitation_expires_after_issue check (expires_at > issued_at),
  constraint invitation_revocation_complete check (
    (revoked_at is null and revoked_by is null and revoked_reason is null) or
    (revoked_at is not null and revoked_by is not null and btrim(coalesce(revoked_reason, '')) <> '')),
  constraint invitation_redeemer_has_time check (redeemed_by is null or redeemed_at is not null),
  constraint invitation_not_both check (revoked_at is null or redeemed_at is null)
);

comment on table app.beta_invitations is
  'CR-057. Closed-beta invitations. Personal data (who redeemed; who issued). Purpose: invite-only access to a closed
   beta. Retention class: pending_policy (C16) — no period is assumed (rule 52). The raw token is never stored.';

alter table app.beta_invitations enable row level security;
revoke all on app.beta_invitations from public, anon, authenticated;

-- What may change after issue: revocation once, redemption once, and the FK's set-null on account deletion.
create or replace function app.beta_invitation_guard() returns trigger
language plpgsql as $$
begin
  if new.token_hash <> old.token_hash or new.jurisdiction_code <> old.jurisdiction_code
     or new.issued_by <> old.issued_by or new.issued_at <> old.issued_at or new.expires_at <> old.expires_at
     or new.decision_ref <> old.decision_ref then
    raise exception 'beta_invitation_immutable' using errcode = 'insufficient_privilege';
  end if;
  if old.revoked_at is not null and new.revoked_at is distinct from old.revoked_at then
    raise exception 'beta_invitation_revocation_final' using errcode = 'insufficient_privilege';
  end if;
  if old.redeemed_at is not null and new.redeemed_at is distinct from old.redeemed_at then
    raise exception 'beta_invitation_redemption_final' using errcode = 'insufficient_privilege';
  end if;
  -- redeemed_by: NULL -> account (redemption), or account -> NULL (account deletion). Never account -> other account.
  if old.redeemed_by is not null and new.redeemed_by is not null and new.redeemed_by <> old.redeemed_by then
    raise exception 'beta_invitation_redemption_final' using errcode = 'insufficient_privilege';
  end if;
  return new;
end $$;
create trigger beta_invitation_guard before update on app.beta_invitations
  for each row execute function app.beta_invitation_guard();

-- ---------------------------------------------------------------- 3. issue and revoke (no role holds either)
create or replace function app.issue_beta_invitation(
  p_operator     uuid,
  p_jurisdiction text,
  p_expires_at   timestamptz,
  p_decision_ref text
)
returns table (invitation_id uuid, token text)
language plpgsql
security definer
set search_path = app, policy, audit, pg_temp
as $$
declare
  v_token text;
  v_id    uuid;
begin
  perform app.require_operator_permission(p_operator, 'beta_invitations.issue');
  if not exists (select 1 from policy.jurisdictions j where j.code = p_jurisdiction) then
    raise exception 'jurisdiction_unknown' using errcode = '23503';
  end if;
  if p_expires_at is null or p_expires_at <= now() then
    raise exception 'invitation_expiry_required' using errcode = '22023';
  end if;
  if btrim(coalesce(p_decision_ref, '')) = '' then
    raise exception 'invitation_decision_required' using errcode = '22023';
  end if;
  -- pg_catalog only (0053's reason): two random UUIDs through SHA-256 — 244 random bits, 64 hex characters.
  v_token := encode(sha256(convert_to(gen_random_uuid()::text || gen_random_uuid()::text, 'utf8')), 'hex');
  insert into app.beta_invitations (token_hash, jurisdiction_code, issued_by, expires_at, decision_ref)
  values (encode(sha256(convert_to(v_token, 'utf8')), 'hex'), p_jurisdiction, p_operator, p_expires_at, p_decision_ref)
  returning id into v_id;
  -- Never the token, never its hash.
  perform app.audit_write('beta_invitation.issued', 'beta_invitation', v_id::text, 'operator', p_operator, null,
                          jsonb_build_object('jurisdiction_code', p_jurisdiction, 'expires_at', p_expires_at,
                                             'decision_ref', p_decision_ref),
                          'closed-beta invitation issued');
  return query select v_id, v_token;
end $$;
revoke all on function app.issue_beta_invitation(uuid, text, timestamptz, text) from public, anon, authenticated;

create or replace function app.revoke_beta_invitation(p_operator uuid, p_invitation uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = app, policy, audit, pg_temp
as $$
declare i app.beta_invitations;
begin
  perform app.require_operator_permission(p_operator, 'beta_invitations.revoke');
  if btrim(coalesce(p_reason, '')) = '' then
    raise exception 'invitation_revocation_reason_required' using errcode = '22023';
  end if;
  select * into i from app.beta_invitations where id = p_invitation for update;
  if i.id is null then
    raise exception 'invitation_unknown' using errcode = 'P0002';
  end if;
  if i.redeemed_at is not null then
    -- Revoking a spent invitation would do nothing to the account it created; saying otherwise would mislead.
    raise exception 'invitation_already_redeemed' using errcode = '23514';
  end if;
  if i.revoked_at is not null then
    return;  -- idempotent
  end if;
  update app.beta_invitations set revoked_at = now(), revoked_by = p_operator, revoked_reason = p_reason
   where id = p_invitation;
  perform app.audit_write('beta_invitation.revoked', 'beta_invitation', p_invitation::text, 'operator', p_operator,
                          null, jsonb_build_object('jurisdiction_code', i.jurisdiction_code), p_reason);
end $$;
revoke all on function app.revoke_beta_invitation(uuid, uuid, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- 4. provisioning refuses without a redemption
-- app.provision_user_core keeps its signature; it now refuses a NEW account in a jurisdiction that requires an
-- invitation unless THIS transaction redeemed one for THIS user (set only by app.provision_user_invited below).
-- Body otherwise identical to 0098.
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

  -- CR-057. A jurisdiction that requires an invitation admits a new account only through a redemption made in this
  -- same transaction for this same user.
  if policy.invitation_required(p_jurisdiction_code)
     and coalesce(current_setting('twinnin.invitation_redeemed_for', true), '') <> p_user_id::text then
    raise exception 'invitation_invalid' using errcode = '28000';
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
  'CR-043 / CR-055 / CR-057. 0098''s provisioning logic plus one refusal: a new account in a jurisdiction that requires
   an invitation needs a redemption made in this transaction (app.provision_user_invited). Called only by
   app.provision_user.';
revoke all on function app.provision_user_core from public, anon, authenticated;

create or replace function app.provision_user_invited(
  p_user_id           uuid,
  p_jurisdiction_code text,
  p_locale            text    default 'en-CA',
  p_correlation_id    uuid    default null,
  p_invitation_token  text    default null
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
  v_inv app.beta_invitations;
  v_row record;
  v_redeemed boolean := false;
begin
  if p_user_id is null then
    raise exception 'user_id_required' using errcode = '22023';
  end if;

  -- An account that already exists reconciles exactly as before, and NO token is read or spent: a retry after an
  -- uncertain network result is idempotent, and an already-redeemed account never needs its token again.
  if not exists (select 1 from app.users u where u.id = p_user_id)
     and coalesce(policy.invitation_required(p_jurisdiction_code), false) then
    select * into v_inv from app.beta_invitations i
     where i.token_hash = encode(sha256(convert_to(coalesce(p_invitation_token, ''), 'utf8')), 'hex')
     for update;
    -- ONE refusal for unknown, wrong jurisdiction, revoked, expired and already used (replay).
    if v_inv.id is null or v_inv.jurisdiction_code <> p_jurisdiction_code or v_inv.revoked_at is not null
       or v_inv.expires_at <= now() or v_inv.redeemed_at is not null then
      raise exception 'invitation_invalid' using errcode = '28000';
    end if;
    perform set_config('twinnin.invitation_redeemed_for', p_user_id::text, true);
    v_redeemed := true;
  end if;

  for v_row in select * from app.provision_user(p_user_id, p_jurisdiction_code, p_locale, p_correlation_id) loop
    if v_redeemed then
      perform set_config('twinnin.invitation_redeemed_for', '', true);
      update app.beta_invitations set redeemed_by = p_user_id, redeemed_at = now() where id = v_inv.id;
      perform app.audit_write('beta_invitation.redeemed', 'beta_invitation', v_inv.id::text, 'service', null, null,
                              jsonb_build_object('jurisdiction_code', v_inv.jurisdiction_code),
                              'closed-beta invitation redeemed at account provisioning',
                              null, null, p_correlation_id, p_user_id);
    end if;
    return query select v_row.user_id, v_row.jurisdiction_code, v_row.locale,
                        v_row.age_eligibility_state, v_row.created;
  end loop;
end $$;
comment on function app.provision_user_invited is
  'CR-057. THE provisioning entry point for account-provision: redeems a beta invitation where one is required, in the
   same transaction as the account it creates, then delegates to app.provision_user.';
revoke all on function app.provision_user_invited(uuid, text, text, uuid, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- 5. audit registry, privacy inventory, export
insert into audit.sensitive_event_types (event_type, rationale) values
  ('beta_invitation.issued',   'Admits a real person to a closed beta (CR-057)'),
  ('beta_invitation.revoked',  'Withdraws an unused admission (CR-057)'),
  ('beta_invitation.redeemed', 'Binds an admission to one account (CR-057)');

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, on_user_delete, disposition)
values ('app.beta_invitations', true, 'user', 'account',
        'closed-beta invitations: which account redeemed which, and which operator issued or revoked it',
        'set_null', 'pending_policy');

insert into privacy.export_rules (table_name, mode, own_filter, columns, reason) values
  ('app.beta_invitations', 'own_rows', 't.redeemed_by = $1', array['jurisdiction_code', 'redeemed_at'],
   'their own redemption only; never the issuing operator, the token or its hash');

commit;
