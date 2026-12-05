-- 0029_account_provisioning.sql — CR-035, an M6 defect repair.
--
-- THE DEFECT. `_shared/domain.ts::authenticate()` resolves identity from the JWT and then
-- requires a row in `app.users`, throwing `unauthenticated` where there is none. Nothing
-- created that row: no trigger on auth.users, no function, and not
-- `age-eligibility-submit`, which takes a Caller and so authenticates first. The gate
-- preceded the only endpoint that could pass it. An account created through the app held
-- a valid session and could reach no domain endpoint at all. That is not rule 14's "inert
-- and invisible" — which describes an account that exists and is withheld from others —
-- but an account the domain does not know exists.
--
-- It stayed hidden because every device run used a review token for a pre-provisioned
-- fixture and every hosted suite seeds `app.users` directly in SQL. Rule 74's shape: the
-- path was never exercised, so nothing that passed proved it worked.
--
-- WHY A FUNCTION AND NOT A TRIGGER. A trigger on `auth.users` would make account creation
-- an unattended database side effect: no actor type (rule 67 permits service, not user,
-- not job — a trigger is none of the three), no jurisdiction input, and an audit row that
-- is a consequence rather than a precondition. Three rules at once. The lifecycle is
--
--   jurisdiction resolution -> authentication -> account-provision -> domain user exists
--     -> age eligibility -> interaction eligibility
--
-- and authentication alone establishes none of the later steps.
--
-- ACTOR. 'service'. The authenticated user REQUESTS provisioning, and the authoritative
-- service performs it after validating a jurisdiction the user did not get to assert
-- freely. Rule 67's shape is preserved: only the service may create the row, and the
-- request's identity comes from the verified JWT context, never from a request body
-- (rule 56). `p_requested_by` is recorded as `on_behalf_of` so the ledger says who asked
-- without implying the user performed it.
--
-- RETENTION. `abandoned_unverified_account`, which already exists in the taxonomy and is
-- exactly this state: authenticated, not yet eligible, not yet onboarded. No new period
-- is introduced and none is hardcoded — `policy.retention` holds it per jurisdiction, and
-- a null period still means the job refuses to run rather than assume one (rule 52).

begin;

-- ---------------------------------------------------------------- registration gate
--
-- Release state has four values — dev, internal, closed_beta, public — and none of them
-- can express "registration is closed here". `policy.set_release_state` already promises
-- that moving a jurisdiction backward "suspends registration and discovery", but there
-- was no field carrying that. This is it: operator-settable, audited through the same
-- path, and DATA rather than a conditional on country or state in application code
-- (rule 7).
--
-- Default true preserves today's behaviour exactly. Closing a jurisdiction is a
-- deliberate act, not a side effect of where it sits in the release progression.
alter table policy.jurisdiction_release
  add column registration_open boolean not null default true;

comment on column policy.jurisdiction_release.registration_open is
  'Whether a NEW account may be provisioned in this jurisdiction. Independent of the
   four-state release progression, which cannot express a closed registration. Read by
   app.provision_user and by the public jurisdiction-resolve endpoint, which exposes this
   as a boolean and never the release state itself.';

-- ---------------------------------------------------------------- audit registry
--
-- Account creation gates everything downstream, so it is written with the same structural
-- atomicity as the other sensitive classes: one composite function performs the insert
-- and the audit write in a single body, and a caller cannot have the first without the
-- second (rule 44).
insert into audit.sensitive_event_types (event_type, rationale) values
  ('user.provisioned',
   'Creates the domain identity that every later authorization decision is made against')
on conflict (event_type) do nothing;

-- ---------------------------------------------------------------- provisioning
create or replace function app.provision_user(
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

  -- IDEMPOTENCE FIRST, and deliberately before any validation.
  --
  -- A retry after an uncertain network result must reconcile to the account that already
  -- exists, not re-validate the conditions that applied when it was created. Re-running
  -- the jurisdiction check here would mean an account provisioned yesterday stops being
  -- retrievable the day its jurisdiction closes to NEW registrations — a closed
  -- jurisdiction suspends registration, it does not retract accounts.
  select * into v_existing from app.users u where u.id = p_user_id;
  if found then
    if v_existing.deleted_at is not null then
      -- A deleted account is not re-provisioned into existence. Deletion is a right that
      -- was exercised (rule 44); quietly resurrecting the row would undo it.
      raise exception 'account_deleted' using errcode = '23505';
    end if;
    return query
      select v_existing.id, v_existing.jurisdiction_code, v_existing.locale,
             v_existing.age_eligibility_state, false;
    return;
  end if;

  -- The jurisdiction is validated HERE, server-side, against the registry. The caller's
  -- claim reaches this function only after the API layer has verified the
  -- jurisdiction-resolution result it was issued, so this is the second check of two and
  -- neither is the client's word (CR-035).
  select r.registration_open into v_open
    from policy.jurisdiction_release r
   where r.jurisdiction_code = p_jurisdiction_code;

  if not found then
    -- Unknown jurisdiction. Fails closed: an unrecognised code never becomes a default
    -- (rule 67).
    raise exception 'jurisdiction_unknown' using errcode = '23503';
  end if;

  if not v_open then
    raise exception 'registration_closed' using errcode = '23514';
  end if;

  if p_locale not in ('en-CA', 'en-US', 'fr-CA') then
    raise exception 'locale_unsupported' using errcode = '23514';
  end if;

  -- The row. Every default is the conservative one: unverified, icebreaker ceiling, and
  -- an age eligibility of `unknown` — NOT eligible. Provisioning creates an identity, it
  -- does not grant interaction (rule 63).
  insert into app.users (id, jurisdiction_code, locale)
  values (p_user_id, p_jurisdiction_code, p_locale);

  -- Same body, therefore same transaction, by construction (rule 44). If this raises, the
  -- insert above does not happen — there is no path that creates an unaudited account.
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

revoke all on function app.provision_user(uuid, text, text, uuid)
  from public, anon, authenticated;

comment on function app.provision_user is
  'CR-035. Creates the domain identity for an authenticated Auth user, with its audit row
   in the same transaction. Idempotent: a retry returns the existing account with
   created=false rather than raising or duplicating. Purpose: account lifecycle. Retention
   class: abandoned_unverified_account, per policy.retention — no period is named here.
   The account is NON-INTERACTIVE on creation; age eligibility is a separate decision made
   by age-eligibility-submit (rule 63).';

-- ---------------------------------------------------------------- public registry read
--
-- What the PRE-AUTH jurisdiction-resolution endpoint may see, and nothing else.
--
-- `policy` is internal at any grant level (rule 73): release-state internals, assurance
-- rules and retention configuration are not client surface. This function exists so the
-- public endpoint reads an approved projection rather than a table — a display name and
-- two booleans. It does NOT return the release state, the gate count, the approver, the
-- policy version or anything from policy.versions.
create or replace function app.public_jurisdiction(p_code text)
returns table (
  code               text,
  display_name_en    text,
  display_name_fr    text,
  registration_open  boolean
)
language sql
stable
security definer
set search_path = app, policy, pg_temp
as $$
  select j.code, j.display_name_en, j.display_name_fr, r.registration_open
    from policy.jurisdictions j
    join policy.jurisdiction_release r on r.jurisdiction_code = j.code
   where j.code = p_code;
$$;

revoke all on function app.public_jurisdiction(text) from public, anon, authenticated;

comment on function app.public_jurisdiction is
  'CR-035. The approved public projection of the jurisdiction registry: a display name and
   whether registration is open. Deliberately NOT the release state — that is internal
   release configuration (rule 73), and a client that can read it learns our launch plan.
   Reached only through the server-side domain connection, never the Data API.';

commit;
