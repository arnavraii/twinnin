-- 0075_entitlement_foundations.sql — M10-A. Provider-independent entitlement foundations.
--
-- WHAT THIS IS: the server-side machinery that will one day answer "may this person use this
-- capability?" — and, today, the structure that makes the answer ALWAYS YES for safety.
--
-- WHAT THIS IS NOT (product owner, 2026-11-18): no SKU, no package, no price, no currency, no
-- App Store / Google Play integration, no paywall decision. The entitlement catalogue ships
-- EMPTY and nothing is gated. Packaging and pricing are a separate gate before any storefront
-- integration; the `store` grant source is LOCKED by a constraint until then.
--
-- THE NON-NEGOTIABLE (FDD 5.15, A6; rules 5, 6; M10 scope): safety, block, report, account
-- access and basic connection communication are NEVER paywalled. That is enforced here as
-- data plus a trigger — a protected capability cannot be attached to any entitlement — so it
-- cannot be lost "by generalisation" when a premium tier arrives (the reasoning of
-- tests/ci/safety_never_paywalled.sh).
--
-- Entitlement is decided SERVER-SIDE ONLY (rule 6, TDD B1): no client write path, and the
-- resolver is not callable by any client role.

begin;

-- ---------------------------------------------------------------- the capability catalogue
create table policy.capabilities (
  key         text primary key,
  description text not null,
  -- PROTECTED: may never be attached to an entitlement, in any jurisdiction.
  never_gated boolean not null default false,
  created_at  timestamptz not null default now(),
  constraint capabilities_key_fmt check (key ~ '^[a-z][a-z_]*(\.[a-z][a-z_]*)+$')
);

comment on table policy.capabilities is
  'M10-A. Capabilities an entitlement could one day unlock, and the ones it never may. No
   personal data. Retention: permanent policy configuration.';

-- The protected set — the product owner''s "safety/block/report/account-access essentials"
-- and FDD 5.15''s "basic connection communication". Nothing else is seeded: which other
-- capabilities exist, and whether any is ever gated, belong to the pricing/packaging gate.
insert into policy.capabilities (key, description, never_gated) values
  ('safety.block',            'Block a person (M8-A)', true),
  ('safety.report',           'Report a person (M8-A)', true),
  ('safety.resources',        'Per-jurisdiction safety resources (M9-D, M0 C10)', true),
  ('safety.checkin',          'Date safety check-in and trusted contact (M9-C/D)', true),
  ('safety.trusted_share',    'Share date details with someone you trust (M9-C)', true),
  ('account.access',          'Sign in, use and leave the account', true),
  ('account.data_rights',     'Access, correction, deletion and consent withdrawal', true),
  ('connection.basic_messaging', 'Message an established connection (FDD 5.15)', true);

-- A protected capability can never be UN-protected in place.
create or replace function policy.capabilities_protected_stays() returns trigger
language plpgsql as $fn$
begin
  if tg_op = 'DELETE' and old.never_gated then
    raise exception 'protected capability % cannot be removed', old.key
      using errcode = 'insufficient_privilege';
  end if;
  if tg_op = 'UPDATE' and old.never_gated and not new.never_gated then
    raise exception 'protected capability % cannot be made gatable', old.key
      using errcode = 'insufficient_privilege';
  end if;
  return coalesce(new, old);
end;
$fn$;

create trigger capabilities_protected_stays
  before update or delete on policy.capabilities
  for each row execute function policy.capabilities_protected_stays();

-- ---------------------------------------------------------------- the entitlement catalogue
-- SHIPS EMPTY. An entitlement is an opaque key; what it is called, sold as and costs is the
-- pricing/packaging gate's decision, not this migration's.
create table policy.entitlements (
  key         text primary key,
  description text not null,
  created_at  timestamptz not null default now(),
  constraint entitlements_key_fmt check (key ~ '^[a-z][a-z0-9_]*$')
);

create table policy.entitlement_capabilities (
  entitlement_key text not null references policy.entitlements(key),
  capability_key  text not null references policy.capabilities(key),
  created_at      timestamptz not null default now(),
  primary key (entitlement_key, capability_key)
);

comment on table policy.entitlements is
  'M10-A. Abstract entitlements — SHIPPED EMPTY. No SKU, package or price lives here.';
comment on table policy.entitlement_capabilities is
  'M10-A. Which capabilities an entitlement unlocks. A protected (never_gated) capability can
   never appear here — enforced by trigger.';

-- THE STRUCTURAL GUARANTEE.
create or replace function policy.entitlement_capabilities_unprotected() returns trigger
language plpgsql as $fn$
begin
  if exists (select 1 from policy.capabilities c
              where c.key = new.capability_key and c.never_gated) then
    raise exception 'capability % is protected and can never be gated by an entitlement',
      new.capability_key using errcode = 'insufficient_privilege';
  end if;
  return new;
end;
$fn$;

create trigger entitlement_capabilities_unprotected
  before insert or update on policy.entitlement_capabilities
  for each row execute function policy.entitlement_capabilities_unprotected();

alter table policy.capabilities enable row level security;
alter table policy.entitlements enable row level security;
alter table policy.entitlement_capabilities enable row level security;
revoke all on policy.capabilities, policy.entitlements, policy.entitlement_capabilities
  from public, anon, authenticated;

-- ---------------------------------------------------------------- grants
create type app.entitlement_source as enum ('store', 'promotion', 'support', 'dev_fixture');

create table app.entitlement_grants (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references app.users(id) on delete cascade,
  entitlement_key  text not null references policy.entitlements(key),
  source           app.entitlement_source not null,
  -- A store grant's provider and its reference: SERVER-HELD, never returned to a client
  -- (the rule-56 shape). Null for every other source.
  provider         text,
  provider_ref     text,
  starts_at        timestamptz not null default now(),
  ends_at          timestamptz,
  revoked_at       timestamptz,
  revoke_reason    text,
  created_at       timestamptz not null default now(),

  constraint grants_window check (ends_at is null or ends_at > starts_at),
  constraint grants_revocation_reasoned
    check ((revoked_at is null) = (revoke_reason is null)),
  constraint grants_provider_only_for_store
    check ((source = 'store') = (provider is not null and provider_ref is not null)),
  -- THE STOREFRONT GATE, in the schema. No storefront is integrated and none may be until the
  -- pricing/packaging gate approves it; the migration that integrates one removes this.
  constraint grants_store_gated check (source <> 'store')
);

comment on table app.entitlement_grants is
  'PERSONAL DATA: what a person is entitled to and why. Purpose: deciding entitlement
   server-side (rule 6). Retention: kept for the life of the account (deleted with it) —
   purchase-record retention beyond that is a C16 question for the storefront gate. Every
   change is audited in the same transaction (rule 44, entitlement.changed). Owner-readable
   only through app.my_entitlements; never client-writable.';

create index entitlement_grants_user on app.entitlement_grants (user_id);

alter table app.entitlement_grants enable row level security;
revoke all on app.entitlement_grants from public, anon, authenticated;

-- ---------------------------------------------------------------- granting and revoking
-- Service or operator only — never a user, never a client. An OPERATOR grant needs a reason
-- (audit_write enforces it for sensitive events). Audited in the same transaction.
create or replace function app.grant_entitlement(
  p_user        uuid,
  p_key         text,
  p_source      app.entitlement_source,
  p_actor_type  audit.actor_type,
  p_actor_id    uuid default null,
  p_reason      text default null,
  p_starts_at   timestamptz default now(),
  p_ends_at     timestamptz default null
)
returns uuid
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare v_id uuid;
begin
  if p_actor_type = 'user' then
    raise exception 'a user cannot grant an entitlement' using errcode = 'insufficient_privilege';
  end if;
  insert into app.entitlement_grants (user_id, entitlement_key, source, starts_at, ends_at)
  values (p_user, p_key, p_source, coalesce(p_starts_at, now()), p_ends_at)
  returning id into v_id;

  perform app.audit_write(
    p_event_type   => 'entitlement.changed',
    p_subject_type => 'entitlement_grant',
    p_subject_id   => v_id::text,
    p_actor_type   => p_actor_type,
    p_actor_id     => p_actor_id,
    p_after        => jsonb_build_object('change', 'granted', 'user_id', p_user,
                                         'entitlement', p_key, 'source', p_source,
                                         'ends_at', p_ends_at),
    p_reason       => p_reason);
  return v_id;
end;
$fn$;

revoke all on function app.grant_entitlement(uuid, text, app.entitlement_source, audit.actor_type,
  uuid, text, timestamptz, timestamptz) from public, anon, authenticated;

create or replace function app.revoke_entitlement(
  p_grant_id   uuid,
  p_reason     text,
  p_actor_type audit.actor_type,
  p_actor_id   uuid default null
)
returns void
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare g app.entitlement_grants;
begin
  if p_actor_type = 'user' then
    raise exception 'a user cannot revoke an entitlement' using errcode = 'insufficient_privilege';
  end if;
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  select * into g from app.entitlement_grants where id = p_grant_id for update;
  if g.id is null then
    raise exception 'unknown grant' using errcode = 'no_data_found';
  end if;
  if g.revoked_at is not null then
    return;                                  -- idempotent
  end if;
  update app.entitlement_grants set revoked_at = now(), revoke_reason = btrim(p_reason)
   where id = p_grant_id;

  perform app.audit_write(
    p_event_type   => 'entitlement.changed',
    p_subject_type => 'entitlement_grant',
    p_subject_id   => g.id::text,
    p_actor_type   => p_actor_type,
    p_actor_id     => p_actor_id,
    p_before       => jsonb_build_object('revoked', false),
    p_after        => jsonb_build_object('change', 'revoked', 'user_id', g.user_id,
                                         'entitlement', g.entitlement_key),
    p_reason       => btrim(p_reason));
end;
$fn$;

revoke all on function app.revoke_entitlement(uuid, text, audit.actor_type, uuid)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- resolution
create or replace function app.active_entitlements(p_user uuid, p_at timestamptz default now())
returns table (entitlement_key text, ends_at timestamptz)
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  -- An open-ended grant (NULL end) outlasts every dated one; max() alone would drop it.
  select g.entitlement_key,
         case when bool_or(g.ends_at is null) then null else max(g.ends_at) end
    from app.entitlement_grants g
   where g.user_id = p_user and g.revoked_at is null
     and g.starts_at <= p_at and (g.ends_at is null or g.ends_at > p_at)
   group by g.entitlement_key
$fn$;

revoke all on function app.active_entitlements(uuid, timestamptz) from public, anon, authenticated;

-- THE QUESTION EVERY FUTURE GATE ASKS, with its reason. A PROTECTED capability is allowed
-- before anything else is looked at; an UNKNOWN one is an error, never a silent allow; a
-- known one no entitlement unlocks is not gated.
create or replace function app.capability_allowed(
  p_user       uuid,
  p_capability text,
  p_at         timestamptz default now()
)
returns table (allowed boolean, reason text)
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
declare c policy.capabilities;
begin
  select * into c from policy.capabilities where key = p_capability;
  if c.key is null then
    raise exception 'unknown capability %', p_capability using errcode = 'invalid_parameter_value';
  end if;
  if c.never_gated then
    return query select true, 'never_gated'::text;
    return;
  end if;
  if not exists (select 1 from policy.entitlement_capabilities ec where ec.capability_key = c.key) then
    return query select true, 'not_gated'::text;
    return;
  end if;
  if exists (select 1 from policy.entitlement_capabilities ec
               join app.active_entitlements(p_user, p_at) a on a.entitlement_key = ec.entitlement_key
              where ec.capability_key = c.key) then
    return query select true, 'entitled'::text;
  else
    return query select false, 'not_entitled'::text;
  end if;
end;
$fn$;

revoke all on function app.capability_allowed(uuid, text, timestamptz) from public, anon, authenticated;

-- The person's own view: keys and end dates — never the source's provider reference.
create or replace function app.my_entitlements(p_actor uuid)
returns table (entitlement_key text, ends_at timestamptz)
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  select a.entitlement_key, a.ends_at from app.active_entitlements(p_actor) a
   order by a.entitlement_key
$fn$;

revoke all on function app.my_entitlements(uuid) from public, anon, authenticated;

commit;
