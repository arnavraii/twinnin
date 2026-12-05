-- 0098 — CR-055 (approved 2026-11-20): a jurisdiction kill switch that actually closes the jurisdiction.
--
-- The E-3 drill (suite 480) found that closing a jurisdiction refused new registration but hid nobody and stopped no
-- interaction, and that two registration switches could disagree. The approved correction, DEV only:
--
--  1. `suspended` (0097) is a release state whose capabilities are POLICY DATA: no discovery, no registration and
--     `interaction_permitted = false` (a new column; every existing state keeps `true`). A state absent from the table
--     permits nothing — fail closed, as before.
--  2. `app.restricted_for` — the ONE checkpoint every interaction already asks about BOTH participants (calls,
--     discovery, games, chat, dates) — now also answers true for a restrictable capability when the person's
--     jurisdiction does not permit interaction. Protected (`never_restricted`) capabilities are answered first and
--     stay false: block, report, safety resources, check-in, trusted share, Help, appeals, data rights and account
--     access are never switched off. Because the counterparty checks already return the SAME neutral refusal for a
--     restricted or ineligible counterparty (CR-050), the unaffected participant learns neither the jurisdiction nor
--     the reason. `app.is_interactive()` is NOT changed (rule 63).
--  3. `app.jurisdiction_interaction_permitted` lets `serve()` refuse the affected person's OWN request as
--     `jurisdiction_unavailable` BEFORE the restriction gate, so a suspension is never presented as an account
--     restriction (no SF-09, no appeal of something that was not a moderation decision).
--  4. Entering a state that does not permit interaction ends live calls, abandons active game sessions and withdraws
--     pending invitations involving that jurisdiction's people — the same treatment CR-047 gives a restriction.
--     Conversations, messages, reports, connections, date plans (confirmed ones included) and the audit ledger are
--     PRESERVED: nothing is deleted. Leaving such a state needs a stated reason, restores CAPABILITY only, and
--     restores nothing that was ended, abandoned or withdrawn.
--  5. ONE registration decision: `policy.registration_permitted(code)` = the release state permits registration AND
--     the jurisdiction's `registration_open` lever is on. Provisioning and the public projection both read it, so the
--     lever can only ever CLOSE registration further — it can no longer open what the release state forbids.
begin;

-- ---------------------------------------------------------------- 1. the state's capabilities, as data
alter table policy.release_state_capabilities
  add column interaction_permitted boolean not null default true;

comment on column policy.release_state_capabilities.interaction_permitted is
  'CR-055. False: the jurisdiction''s people can take no restrictable action and no one can take one with them
   (app.restricted_for). Protected safety, support, appeal and data-rights capabilities are never affected.';

insert into policy.release_state_capabilities
  (release_state, discovery_permitted, registration_permitted, interaction_permitted, note) values
  ('suspended', false, false, false,
   'CR-055 kill switch. The jurisdiction is closed: nobody registers, nobody in it is discoverable, and no
    interaction with or by its people proceeds. Safety, support, appeals and data rights stay available; history and
    evidence are preserved. Leaving it needs a named approver and a stated reason (legal reopening).');

-- ---------------------------------------------------------------- 5. one registration decision
create or replace function policy.registration_permitted(p_jurisdiction text)
returns boolean
language sql
stable
security definer
set search_path = policy, pg_temp
as $$
  -- NULL for an unknown jurisdiction (the caller refuses it as unknown). A state missing from the capability table
  -- permits nothing.
  select r.registration_open
         and coalesce((select c.registration_permitted from policy.release_state_capabilities c
                        where c.release_state = r.state), false)
    from policy.jurisdiction_release r
   where r.jurisdiction_code = p_jurisdiction
$$;

revoke all on function policy.registration_permitted(text) from public, anon, authenticated;

comment on function policy.registration_permitted is
  'CR-055. THE registration decision: the release state permits it AND the registration_open lever is on. Read by
   app.provision_user_core and app.public_jurisdiction; nothing else decides whether someone may register.';

comment on column policy.jurisdiction_release.registration_open is
  'CR-055. A lever that can only CLOSE registration further than the release state does; it never opens a state
   that forbids registration. Read only through policy.registration_permitted.';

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
  -- CR-055: ONE registration decision, the same function the public projection reads.
  v_open := policy.registration_permitted(p_jurisdiction_code);

  if v_open is null then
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
  'CR-043. 0029''s provisioning logic; CR-055 replaced only the registration lookup with
   policy.registration_permitted. Called only by app.provision_user.';

revoke all on function app.provision_user_core from public, anon, authenticated;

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
  select j.code, j.display_name_en, j.display_name_fr, policy.registration_permitted(j.code)
    from policy.jurisdictions j
   where j.code = p_code
     and exists (select 1 from policy.jurisdiction_release r where r.jurisdiction_code = j.code);
$$;

revoke all on function app.public_jurisdiction(text) from public, anon, authenticated;

comment on function app.public_jurisdiction is
  'CR-035. The approved public projection of the jurisdiction registry: a display name and whether registration is
   open — the SAME decision provisioning makes (CR-055). Deliberately NOT the release state (rule 73).';

-- ---------------------------------------------------------------- 2/3. the jurisdiction answer
create or replace function app.jurisdiction_interaction_permitted(p_user uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
declare v_code text; v_state app.release_state; v_ok boolean;
begin
  select u.jurisdiction_code into v_code from app.users u where u.id = p_user;
  if v_code is null then
    return true;   -- no domain user: the other gates (authentication, eligibility) answer for it
  end if;
  select r.state into v_state from policy.jurisdiction_release r where r.jurisdiction_code = v_code;
  select c.interaction_permitted into v_ok from policy.release_state_capabilities c where c.release_state = v_state;
  return coalesce(v_ok, false);   -- an unknown jurisdiction or an unlisted state permits nothing
end;
$fn$;

revoke all on function app.jurisdiction_interaction_permitted(uuid) from public, anon, authenticated;

comment on function app.jurisdiction_interaction_permitted is
  'CR-055. Whether the person''s jurisdiction currently permits interaction. serve() asks it for the caller''s own
   request (jurisdiction_unavailable); app.restricted_for asks it for both participants. Never a reason a
   counterparty is told.';

-- 0085's restricted_for, with ONE addition: the jurisdiction answer, asked after the never_restricted check.
create or replace function app.restricted_for(p_user uuid, p_capability text)
returns boolean
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
declare c policy.enforcement_capabilities; r app.account_restrictions;
begin
  select * into c from policy.enforcement_capabilities where key = p_capability;
  if c.key is null then
    raise exception 'unknown capability %', p_capability using errcode = 'invalid_parameter_value';
  end if;
  if c.never_restricted then
    return false;
  end if;
  -- CR-055. A suspended jurisdiction refuses every restrictable capability, for its own people and — because every
  -- interaction asks this of both participants — for anyone acting with them.
  if not app.jurisdiction_interaction_permitted(p_user) then
    return true;
  end if;
  r := app.active_restriction(p_user);
  return r.id is not null
     and exists (select 1 from policy.restriction_capabilities m
                  where m.kind = r.kind and m.capability_key = c.key);
end;
$fn$;

revoke all on function app.restricted_for(uuid, text) from public, anon, authenticated;

-- 0086's list_matches with ONE added condition (marked CR-055).
create or replace function app.list_matches(p_user uuid, p_at timestamptz default now())
returns table (
  match_id          uuid,
  counterparty_id   uuid,
  display_name      text,
  matched_at        timestamptz,
  distance_band     text,
  effective_ceiling app.intensity_level,
  connected         boolean
)
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
begin
  if not exists (select 1 from app.users u
                  where u.id = p_user
                    and u.age_eligibility_state = 'eligible'
                    and u.deleted_at is null) then
    return;  -- empty, not an error
  end if;

  return query
  select m.id,
         other.id,
         p.display_name,
         m.matched_at,
         case when sp.hide_distance then null
              else app.distance_band_between(p_user, other.id) end,
         -- Re-derived, not read from the match row: a policy edit after the match must
         -- apply (FDD A4). The stored column is evidence of what was decided then.
         pc.effective_ceiling,
         -- M8-A. Was `false` by construction; now a live connection for this pair. The
         -- change is this migration's whole point, and 0020's comment predicted it.
         exists (
           select 1 from app.connections c
            where c.user_a = least(p_user, other.id)
              and c.user_b = greatest(p_user, other.id)
              and c.ended_at is null)
    from app.matches m
    join app.users other
      on other.id = case when m.user_lo = p_user then m.user_hi else m.user_lo end
    join app.profiles p on p.user_id = other.id
    left join app.profile_preferences sp on sp.user_id = other.id
    cross join lateral policy.pair_ceiling(
      (select jurisdiction_code from app.users where id = p_user),
      other.jurisdiction_code, 'spicy', p_at) pc
   where (m.user_lo = p_user or m.user_hi = p_user)
     and m.ended_at is null
     and other.deleted_at is null
     -- A counterparty who has become ineligible disappears from the list rather than
     -- appearing as an unusable row. Rule 63 is a visibility rule, not only a gate.
     and other.age_eligibility_state = 'eligible'
     -- CR-050. A restricted counterparty is hidden exactly as an ineligible one is.
     and not app.is_restricted(other.id)
     -- CR-055: a suspended jurisdiction's people leave the list exactly as a restricted person does (CR-050).
     and app.jurisdiction_interaction_permitted(other.id)
   order by m.matched_at desc;
end;
$fn$;

revoke all on function app.list_matches(uuid, timestamptz) from public, anon, authenticated;

-- ---------------------------------------------------------------- 4. entering and leaving a closed state
create or replace function app.suspend_jurisdiction_interactions(p_jurisdiction text)
returns jsonb
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
declare v_calls integer; v_sessions integer; v_invitations integer;
begin
  -- Live calls end exactly as a restriction ends them: no attribution, the key destroyed.
  update app.calls c
     set state = 'ended', ended_at = now(), end_reason = 'unavailable', ended_by = null, e2ee_key = null
   where c.state <> 'ended'
     and exists (select 1 from app.users u where u.jurisdiction_code = p_jurisdiction
                    and u.id in (c.initiator_id, c.recipient_id));
  get diagnostics v_calls = row_count;
  -- Unfinished games are ABANDONED, never completed: no Keep Talking decision follows (rule 78).
  update app.game_sessions s
     set status = 'abandoned'
   where s.status = 'active'
     and exists (select 1 from app.users u where u.jurisdiction_code = p_jurisdiction
                    and u.id in (s.user_lo, s.user_hi));
  get diagnostics v_sessions = row_count;
  -- Pending invitations are withdrawn; nobody can accept one into a closed jurisdiction.
  update app.game_invitations i
     set status = 'withdrawn', responded_at = now()
   where i.status = 'pending'
     and exists (select 1 from app.users u where u.jurisdiction_code = p_jurisdiction
                    and u.id in (i.inviter_id, i.invitee_id));
  get diagnostics v_invitations = row_count;
  -- NOTHING is deleted: conversations, messages, connections, reports, date plans and the ledger stay.
  return jsonb_build_object('calls_ended', v_calls, 'sessions_abandoned', v_sessions,
                            'invitations_withdrawn', v_invitations);
end;
$fn$;

revoke all on function app.suspend_jurisdiction_interactions(text) from public, anon, authenticated;

-- 0095's set_release_state, with the CR-055 additions marked.
create or replace function policy.set_release_state(
  p_jurisdiction text,
  p_state        app.release_state,
  p_approver     text,
  p_reason       text default null,
  p_actor_id     uuid default null
)
returns app.release_state
language plpgsql
security definer
set search_path = policy, app, audit, pg_temp
as $$
declare
  v_old     app.release_state;
  v_valid   integer;
  v_old_ok  boolean;
  v_new_ok  boolean;
  v_effects jsonb := null;
begin
  if coalesce(p_approver, '') = '' then
    raise exception 'a release-state change requires a named approver (M0 7.3)'
      using errcode = 'restrict_violation';
  end if;
  select state into v_old from policy.jurisdiction_release where jurisdiction_code = p_jurisdiction for update;
  if v_old is null then
    raise exception 'unknown jurisdiction %', p_jurisdiction using errcode = 'no_data_found';
  end if;
  if v_old = p_state then
    return v_old;
  end if;
  v_valid := policy.valid_gate_count(p_jurisdiction);
  if p_state = 'public' and v_valid < 10 then
    raise exception
      'jurisdiction % has %/10 VALID readiness gates; public requires all ten (missing, stale or unauthorized gates do not count)',
      p_jurisdiction, v_valid
      using errcode = 'restrict_violation';
  end if;
  -- CR-055. Whether interaction is permitted before and after is policy data (rule 7); an unlisted state permits none.
  v_old_ok := coalesce((select interaction_permitted from policy.release_state_capabilities where release_state = v_old), false);
  v_new_ok := coalesce((select interaction_permitted from policy.release_state_capabilities where release_state = p_state), false);
  if not v_old_ok and v_new_ok and coalesce(btrim(p_reason), '') = '' then
    raise exception 'reopening a closed jurisdiction requires a stated reason (the legal reopening it rests on)'
      using errcode = 'restrict_violation';
  end if;
  update policy.jurisdiction_release
     set state = p_state, approver = p_approver, changed_at = now()
   where jurisdiction_code = p_jurisdiction;
  if v_old_ok and not v_new_ok then
    v_effects := app.suspend_jurisdiction_interactions(p_jurisdiction);
  end if;
  perform app.audit_write(
    p_event_type   => 'release_state.changed',
    p_subject_type => 'jurisdiction',
    p_subject_id   => p_jurisdiction,
    p_actor_type   => 'operator',
    p_actor_id     => p_actor_id,
    p_before       => jsonb_build_object('state', v_old),
    p_after        => jsonb_build_object('state', p_state, 'approver', p_approver, 'valid_gates', v_valid)
                      || case when v_effects is null then '{}'::jsonb else jsonb_build_object('suspension_effects', v_effects) end,
    p_reason       => coalesce(p_reason, 'release-state change')
  );
  return p_state;
end;
$$;

revoke all on function policy.set_release_state from public, anon, authenticated;

commit;
