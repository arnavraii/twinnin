-- 0042_provision_preferences.sql
--
-- An account with no preferences row has an empty feed forever, and nothing
-- said so.
--
-- CR-043. FDD B1 / rule 6. Forward-only (rule 53): 0029 is not edited.
--
-- THE DEFECT. `app.provision_user` creates `app.users` and nothing else.
-- `app.profile_preferences` carries the search defaults — no gender filter,
-- 18-99, 25 km — **as column defaults on a row that was never inserted.**
--
-- `app.discovery_candidates` reads the actor's preferences and returns early
-- when there is no row:
--
--     select * into actor_prefs from app.profile_preferences where ...
--     if actor_prefs.user_id is null then return; end if;
--
-- which is the right instinct — an actor whose filters are unknown should not
-- be served strangers — but it meant **a brand-new account's own discovery feed
-- was permanently empty**, with every other signal saying it was fine.
--
-- It was worse than that, because `preferences-update` issued
--
--     update app.profile_preferences set ... where user_id = $1
--
-- An UPDATE matching no rows is a success. The endpoint returned 200 and the
-- list of fields it had "changed", having changed nothing, so the one action a
-- user could take to fix an empty feed reported that it had worked.
--
-- `fixtures.seed_user` inserted the row explicitly, so every suite and every
-- hosted test had preferences — the same blind spot as CR-040 and CR-042: no
-- test built an account the way the product does.
--
-- THE FIX. Provisioning creates the row, so "an account has preferences" is an
-- invariant rather than a thing each caller remembers. The defaults stay in the
-- column definitions; this inserts no values of its own, so there is exactly one
-- place that decides what a new user's defaults are.
--
-- Existing accounts are backfilled below. There is no personal data in a
-- defaults row, so a backfill cannot invent anybody's preference — it can only
-- give them the default they should have had.

begin;

-- ---------------------------------------------------------------- the original, renamed
-- 0029's `app.provision_user`, under a new name and otherwise byte-for-byte:
-- the text below was copied mechanically, not retyped. It becomes the core that
-- the wrapper further down delegates to, so the idempotence, jurisdiction,
-- locale and audit rules exist in exactly one place.
--
-- 0029's own function is left in place and is simply replaced by the wrapper.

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

comment on function app.provision_user_core is
  'CR-043. 0029''s provisioning logic, unchanged. Called only by
   app.provision_user, which adds the preferences invariant.';

revoke all on function app.provision_user_core from public, anon, authenticated;

-- ---------------------------------------------------------------- provisioning
create or replace function app.ensure_profile_preferences(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = app, pg_temp
as $$
begin
  -- NO VALUES. Every default lives on the table, so this cannot drift from it.
  insert into app.profile_preferences (user_id)
  values (p_user_id)
  on conflict (user_id) do nothing;
end;
$$;

comment on function app.ensure_profile_preferences is
  'CR-043. Guarantees the invariant "an account has a preferences row". Inserts
   no values: the defaults are the table''s, so there is one place that decides
   what a new user starts with.';

revoke all on function app.ensure_profile_preferences from public, anon, authenticated;

-- Called from provisioning, in provisioning's own transaction. An account that
-- exists without preferences is the state this removes, so it must not be
-- reachable by a failure between two statements.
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
  v_row record;
begin
  -- The whole of 0029's behaviour is unchanged and is not restated here: this
  -- wrapper delegates to it and then establishes the invariant. Reproducing
  -- that body would mean two copies of the idempotence, jurisdiction and
  -- locale rules, and the next correction would land in one of them.
  for v_row in select * from app.provision_user_core(
                 p_user_id, p_jurisdiction_code, p_locale, p_correlation_id)
  loop
    perform app.ensure_profile_preferences(p_user_id);
    return query select v_row.user_id, v_row.jurisdiction_code, v_row.locale,
                        v_row.age_eligibility_state, v_row.created;
  end loop;
end;
$$;

comment on function app.provision_user is
  'CR-043. app.provision_user_core, plus the guarantee that the account has a
   preferences row — without which its own discovery feed is empty forever.';

revoke all on function app.provision_user from public, anon, authenticated;

-- ---------------------------------------------------------------- backfill
-- Accounts that already exist and have no preferences row. A defaults row
-- contains no personal data, so this gives them what they should have had and
-- cannot invent a preference for anybody.
insert into app.profile_preferences (user_id)
select u.id from app.users u
 where not exists (select 1 from app.profile_preferences p where p.user_id = u.id)
on conflict (user_id) do nothing;

commit;
