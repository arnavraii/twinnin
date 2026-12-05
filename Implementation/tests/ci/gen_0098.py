"""Generate 0098 — CR-055. provision_user_core is copied from 0042 with ONLY the registration lookup replaced."""
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
M = Path(r"D:\Narrate D & C\Implementation\supabase\migrations")
src = (M / "0042_provision_preferences.sql").read_text(encoding="utf-8").splitlines(keepends=True)
fn = "".join(src[52:147])
assert fn.startswith("create or replace function app.provision_user_core(") and fn.rstrip().endswith("$$;"), fn[-40:]
old = """  select r.registration_open into v_open
    from policy.jurisdiction_release r
   where r.jurisdiction_code = p_jurisdiction_code;

  if not found then"""
new = """  -- CR-055: ONE registration decision, the same function the public projection reads.
  v_open := policy.registration_permitted(p_jurisdiction_code);

  if v_open is null then"""
assert fn.count(old) == 1
fn = fn.replace(old, new)



m86 = (M / "0086_counterparty_parity.sql").read_text(encoding="utf-8")
i = m86.index("create or replace function app.list_matches(")
j = m86.index("$fn$;", i) + len("$fn$;")
lm = m86[i:j]
old_lm = "     and not app.is_restricted(other.id)" + chr(10)
assert lm.count(old_lm) == 1
lm = lm.replace(old_lm, old_lm
    + "     -- CR-055: a suspended jurisdiction's people leave the list exactly as a restricted person does (CR-050)." + chr(10)
    + "     and app.jurisdiction_interaction_permitted(other.id)" + chr(10))

sql = r"""-- 0098 — CR-055 (approved 2026-11-20): a jurisdiction kill switch that actually closes the jurisdiction.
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

""" + fn.replace("as $$", "as $$", 1) + r"""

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
""" + lm + r"""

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
"""
(M / "0098_jurisdiction_kill_switch.sql").write_text(sql, encoding="utf-8", newline="\n")
print("written", len(sql))
