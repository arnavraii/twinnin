-- 0027 — The game session lifecycle: invitation, readiness, completion, Keep Talking.
--
-- M7. 0026 built round construction, answer submission and reveal, but a round needs a
-- SESSION, and nothing created one: the M7 tests built session rows directly as fixtures.
-- This migration closes that gap with the authoritative path the API layer calls —
--
--     invite -> accept -> session -> both ready -> rounds -> complete -> Keep Talking
--
-- Three things here are governance, not convenience, and each is stated where it is
-- enforced:
--
--   * **Every new pairing starts at Icebreaker** (rule 15). Comfort is a ceiling, never a
--     starting level, so a session's intensity is `icebreaker` at creation regardless of
--     how high the reachable ceiling is. Only an established connection's replay may carry
--     a level forward, and that is M8.
--
--   * **Keep Talking is a PRIVATE mutual-consent decision.** The result is `mutual` only
--     when both participants said yes; every other state — the other declined, both
--     declined, the other has not decided — returns the SAME `closed`. There is no
--     pending state, no counterparty field and no timestamp, because the duration of a
--     wait leaks the answer (rule 29) and PL-30 is non-attributing (M1 state model).
--
--   * **A mutual Keep Talking creates NOTHING here.** A connection and its persistent
--     conversation are M8 (FDD B3, rule 16). This migration records the decision and
--     reports the outcome; it does not create a connection, and working ahead to do so
--     would be building the north-star metric's subject before its milestone.

begin;

-- ---------------------------------------------------------------- invitation
create type app.game_invitation_status as enum (
  'pending', 'accepted', 'declined', 'withdrawn'
);

create table app.game_invitations (
  id           uuid primary key default gen_random_uuid(),
  match_id     uuid not null references app.matches (id) on delete cascade,
  inviter_id   uuid not null references app.users (id) on delete cascade,
  invitee_id   uuid not null references app.users (id) on delete cascade,
  game_type    app.game_type not null,

  status       app.game_invitation_status not null default 'pending',
  created_at   timestamptz not null default now(),
  responded_at timestamptz null,

  -- Set only when accepted. The invitation is how the session came to exist, which keeps
  -- the session interpretable without inferring it from timestamps.
  session_id   uuid null references app.game_sessions (id) on delete set null,

  constraint game_invitations_distinct check (inviter_id <> invitee_id),
  constraint game_invitations_responded check ((status = 'pending') = (responded_at is null)),
  constraint game_invitations_session_only_accepted
    check (session_id is null or status = 'accepted')
);

-- One pending invitation per match. Two pending invitations on one pair is a race whose
-- resolution nobody would be able to explain to either user.
create unique index game_invitations_one_pending
  on app.game_invitations (match_id) where status = 'pending';

create index game_invitations_invitee_idx
  on app.game_invitations (invitee_id, created_at desc) where status = 'pending';

comment on table app.game_invitations is
  'An invitation to play a specific game on a live match. Personal data only in the sense
   that it links two user ids; it carries no profile content, no prompt text and no answer.

   Retention follows the match: `on delete cascade` from app.matches, so an ended and
   purged match takes its invitations with it rather than leaving orphaned rows naming two
   people.

   NO CLIENT WRITE PATH (rule 42): the status transitions are the domain layer''s, and a
   client that could set `accepted` itself could create a session at an intensity nobody
   validated.';

alter table app.game_invitations enable row level security;

create policy game_invitations_select_own on app.game_invitations
  for select to authenticated
  using (inviter_id = app.current_user_id() or invitee_id = app.current_user_id());

-- ---------------------------------------------------------------- readiness
-- A lobby, not a consent decision. Both participants confirm they are at the stage before
-- the first prompt is constructed, so that a prompt is never burned — the catalogue
-- excludes a source already served in the session (0026), so a round built before the
-- second player arrived would cost a prompt and sit in history as unanswered evidence.
alter table app.game_sessions
  add column ready_lo_at timestamptz null,
  add column ready_hi_at timestamptz null;

comment on column app.game_sessions.ready_lo_at is
  'When user_lo confirmed readiness. Readiness is a lobby state and is reported to the
   other participant as a boolean only — never as a timestamp, which would disclose who
   arrived first.';

-- ---------------------------------------------------------------- invite
create or replace function app.invite_to_game(
  p_actor_id  uuid,
  p_match_id  uuid,
  p_game_type app.game_type
)
returns table (invitation_id uuid)
language plpgsql
security definer
set search_path = app, policy, pg_temp
as $$
declare
  v_match app.matches;
  v_other uuid;
  v_id    uuid;
begin
  -- Participant and liveness in one condition. A non-participant and a nonexistent match
  -- get the SAME refusal: "exists but not yours" must not be distinguishable from "does
  -- not exist" (TDD E2 disclosure parity).
  select * into v_match from app.matches m
   where m.id = p_match_id
     and m.ended_at is null
     and (m.user_lo = p_actor_id or m.user_hi = p_actor_id);

  if v_match.id is null then
    raise exception 'no such live match' using errcode = 'no_data_found';
  end if;

  v_other := case when v_match.user_lo = p_actor_id
                  then v_match.user_hi else v_match.user_lo end;

  -- Both participants must be interactive (rule 63: age eligibility is the gate). ONE
  -- error for both cases on purpose — a distinguishable "they are not eligible" would
  -- disclose a counterparty's eligibility state, which is exactly what rule 64 keeps from
  -- being a readable property of another account.
  if not app.is_interactive(p_actor_id) or not app.is_interactive(v_other) then
    raise exception 'this match cannot start a game'
      using errcode = 'insufficient_privilege';
  end if;

  if exists (
    select 1 from app.game_sessions s
     where s.status = 'active'
       and s.user_lo = v_match.user_lo
       and s.user_hi = v_match.user_hi
  ) then
    raise exception 'a session is already active for this pair'
      using errcode = 'unique_violation';
  end if;

  insert into app.game_invitations (match_id, inviter_id, invitee_id, game_type)
  values (p_match_id, p_actor_id, v_other, p_game_type)
  returning id into v_id;

  return query select v_id;
end;
$$;

comment on function app.invite_to_game is
  'The only writer of app.game_invitations. Validates match liveness, participation, and
   that BOTH participants are age eligible — with one indistinguishable error for either,
   so a counterparty''s eligibility never becomes readable.

   Creates no session: a session exists when the invitee accepts, because a session that
   existed on one person''s intent would let an inviter consume prompts from the catalogue
   unilaterally.';

-- ---------------------------------------------------------------- respond
create or replace function app.respond_to_game_invitation(
  p_actor_id      uuid,
  p_invitation_id uuid,
  p_accept        boolean
)
returns table (
  status     app.game_invitation_status,
  session_id uuid
)
language plpgsql
security definer
set search_path = app, policy, pg_temp
as $$
declare
  v_inv       app.game_invitations;
  v_pc        record;
  v_reachable app.intensity_level;
  v_session   uuid;
  v_lo        uuid;
  v_hi        uuid;
begin
  select * into v_inv from app.game_invitations i
   where i.id = p_invitation_id
     and (i.inviter_id = p_actor_id or i.invitee_id = p_actor_id);

  if v_inv.id is null then
    raise exception 'no such invitation' using errcode = 'no_data_found';
  end if;

  -- The INVITEE accepts or declines. An inviter withdrawing is a different transition and
  -- is not this function's; it is refused rather than quietly reinterpreted.
  if v_inv.invitee_id <> p_actor_id then
    raise exception 'only the invitee may respond to an invitation'
      using errcode = 'insufficient_privilege';
  end if;

  if v_inv.status <> 'pending' then
    -- Idempotent on a REPEAT of the same outcome; a reversal is refused. Accepting twice
    -- must not create a second session, and declining something already accepted must not
    -- tear one down.
    if (v_inv.status = 'accepted') = p_accept then
      return query select v_inv.status, v_inv.session_id;
      return;
    end if;
    raise exception 'this invitation was already answered'
      using errcode = 'invalid_parameter_value';
  end if;

  if not p_accept then
    update app.game_invitations
       set status = 'declined', responded_at = now()
     where id = p_invitation_id;
    return query select 'declined'::app.game_invitation_status, null::uuid;
    return;
  end if;

  -- Re-checked at acceptance, not carried from the invitation. Eligibility can change
  -- between invite and accept, and the invitation is not evidence of a current state.
  if not app.is_interactive(v_inv.inviter_id) or not app.is_interactive(v_inv.invitee_id) then
    raise exception 'this match cannot start a game'
      using errcode = 'insufficient_privilege';
  end if;

  v_lo := least(v_inv.inviter_id, v_inv.invitee_id);
  v_hi := greatest(v_inv.inviter_id, v_inv.invitee_id);

  -- Per-pair rules take the stricter of the two jurisdictions (rule 11), resolved in the
  -- database, and both policy versions are persisted with the session (rule 45).
  select * into v_pc from policy.pair_ceiling(
    (select jurisdiction_code from app.users where id = v_lo),
    (select jurisdiction_code from app.users where id = v_hi)
  );

  if v_pc.effective_ceiling is null then
    raise exception 'no pair ceiling in force' using errcode = 'no_data_found';
  end if;

  select least(
           v_pc.effective_ceiling,
           (select comfort_ceiling from app.users where id = v_lo),
           (select comfort_ceiling from app.users where id = v_hi)
         )
    into v_reachable;

  -- RULE 15, and the reason this is not a parameter: comfort is a CEILING, never a
  -- starting level. Every new pairing starts at Icebreaker however high the ceiling is,
  -- and there is no argument through which a caller could ask for anything else.
  insert into app.game_sessions (
    game_type, user_lo, user_hi, match_id,
    intensity_level, reachable_ceiling,
    policy_a_id, policy_a_version, policy_b_id, policy_b_version
  ) values (
    v_inv.game_type, v_lo, v_hi, v_inv.match_id,
    'icebreaker', v_reachable,
    v_pc.policy_a_id, v_pc.policy_a_version, v_pc.policy_b_id, v_pc.policy_b_version
  )
  returning id into v_session;

  update app.game_invitations
     set status = 'accepted', responded_at = now(), session_id = v_session
   where id = p_invitation_id;

  return query select 'accepted'::app.game_invitation_status, v_session;
end;
$$;

comment on function app.respond_to_game_invitation is
  'Acceptance is what creates a session, and the session''s intensity is `icebreaker` with
   no parameter to say otherwise (rule 15). The reachable ceiling is
   least(pair jurisdiction ceiling, comfort A, comfort B), computed here and STORED, so the
   session stays interpretable after a comfort change — and re-checked again at every round
   construction (0026), because stored is not the same as current.

   Repeating a response is idempotent; reversing one is refused.';

-- ---------------------------------------------------------------- readiness
create or replace function app.set_session_ready(
  p_session_id uuid,
  p_user_id    uuid
)
returns table (both_ready boolean)
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare v_session app.game_sessions;
begin
  select * into v_session from app.game_sessions s
   where s.id = p_session_id
     and (s.user_lo = p_user_id or s.user_hi = p_user_id);

  if v_session.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;

  if v_session.status <> 'active' then
    raise exception 'session is %, not active', v_session.status
      using errcode = 'invalid_parameter_value';
  end if;

  -- Own readiness only. There is no parameter naming whose readiness is being set, so one
  -- participant cannot ready the other into a round they have not opened.
  if v_session.user_lo = p_user_id then
    update app.game_sessions set ready_lo_at = coalesce(ready_lo_at, now())
     where id = p_session_id;
  else
    update app.game_sessions set ready_hi_at = coalesce(ready_hi_at, now())
     where id = p_session_id;
  end if;

  return query
  select s.ready_lo_at is not null and s.ready_hi_at is not null
    from app.game_sessions s where s.id = p_session_id;
end;
$$;

comment on function app.set_session_ready is
  'Idempotent: `coalesce` keeps the first confirmation, so a retry does not move the
   timestamp. Returns a BOOLEAN and never the counterparty''s timestamp — who arrived
   first is not information either player needs, and rule 29 bans the progress indicator
   that would be built from it.';

-- ---------------------------------------------------------------- construction, gated on readiness
-- REPLACED, not edited (rule 53). 0026 stays as applied; this adds validation (2b): a
-- round is not constructed before both participants are ready. Without it the first
-- prompt is selected, recorded and EXCLUDED from the session's remaining catalogue while
-- one player is still on the lobby screen, and it would sit in history as a round neither
-- answered — unanswered evidence that no one chose to skip.
create or replace function app.construct_game_round(
  p_session_id uuid,
  p_actor_id   uuid
)
returns table (
  round_index    integer,
  source_id      uuid,
  source_version integer
)
language plpgsql
security definer
set search_path = app, policy, pg_temp
as $$
declare
  v_session       app.game_sessions;
  v_locales       text[];
  v_next          integer;
  v_open          integer;
  v_pick          record;
  v_reachable     app.intensity_level;
  v_pc            record;
begin
  -- (1) participants, with the same refusal for a non-participant as for a nonexistent
  -- session.
  select * into v_session from app.game_sessions s
   where s.id = p_session_id
     and (s.user_lo = p_actor_id or s.user_hi = p_actor_id);

  if v_session.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;

  -- (2) session state.
  if v_session.status <> 'active' then
    raise exception 'session is %, not active', v_session.status
      using errcode = 'invalid_parameter_value';
  end if;

  -- (1b) BOTH participants still interactive. Rule 14 as revised by CR-027: an account
  -- that is not age eligible is inert — no play — and eligibility is checked at invite AND
  -- here, because it can be removed mid-session and a stored check is not a current one.
  -- One message for either participant, so a counterparty's state stays unreadable.
  --
  -- Deliberately NOT added to app.submit_answer: a participant who lost eligibility with a
  -- round open would then be unable to answer, the round could never close, and the OTHER
  -- participant could neither complete the session nor reach the Keep Talking decision.
  -- Blocking new rounds stops the play; blocking an answer already asked for would punish
  -- the wrong person.
  if not app.is_interactive(v_session.user_lo)
     or not app.is_interactive(v_session.user_hi) then
    raise exception 'this session cannot continue'
      using errcode = 'insufficient_privilege';
  end if;

  -- (2b) BOTH participants ready. New in 0027.
  if v_session.ready_lo_at is null or v_session.ready_hi_at is null then
    raise exception 'both participants must be ready before a round is constructed'
      using errcode = 'invalid_parameter_value';
  end if;

  -- (2c) round state: a new round cannot be constructed while a previous one is open.
  select count(*) into v_open
    from app.game_rounds r
   where r.session_id = p_session_id
     and not (
       exists (select 1 from app.game_answers a where a.session_id = r.session_id
                and a.round_index = r.round_index and a.user_id = v_session.user_lo)
       and
       exists (select 1 from app.game_answers a where a.session_id = r.session_id
                and a.round_index = r.round_index and a.user_id = v_session.user_hi)
     );

  if v_open > 0 then
    raise exception 'a round is still open; both participants answer before the next round'
      using errcode = 'invalid_parameter_value';
  end if;

  -- (4) the mutually permitted intensity, RE-CHECKED at construction time.
  select * into v_pc from policy.pair_ceiling(
    (select jurisdiction_code from app.users where id = v_session.user_lo),
    (select jurisdiction_code from app.users where id = v_session.user_hi)
  );

  select least(
           v_pc.effective_ceiling,
           (select comfort_ceiling from app.users where id = v_session.user_lo),
           (select comfort_ceiling from app.users where id = v_session.user_hi)
         )
    into v_reachable;

  if v_session.intensity_level > v_reachable then
    raise exception
      'session intensity % now exceeds the reachable ceiling %; the ceiling is re-checked '
      'at every round construction and a session never serves above it (rule 15)',
      v_session.intensity_level, v_reachable
      using errcode = 'insufficient_privilege';
  end if;

  -- (6) required locales: each participant's own locale (rule 11).
  v_locales := app.session_required_locales(v_session.user_lo, v_session.user_hi);

  select coalesce(max(r.round_index) + 1, 0) into v_next
    from app.game_rounds r where r.session_id = p_session_id;

  -- (3)(5)(7)(8)(9) are the servability join; (10) excludes a prompt already served here.
  select s.source_id, s.source_version into v_pick
    from app.servable_prompt_sources(
           v_session.game_type, v_session.intensity_level, v_locales) s
   where not exists (
     select 1 from app.game_rounds r
      where r.session_id = p_session_id and r.source_id = s.source_id
   )
   order by random()
   limit 1;

  if v_pick.source_id is null then
    raise exception
      'no servable prompt for this session: game %, intensity %, locales %. A round is '
      'never built from an unservable prompt and never falls back to another locale.',
      v_session.game_type, v_session.intensity_level, v_locales
      using errcode = 'no_data_found';
  end if;

  insert into app.game_rounds (session_id, round_index, source_id, source_version)
  values (p_session_id, v_next, v_pick.source_id, v_pick.source_version);

  return query select v_next, v_pick.source_id, v_pick.source_version;
end;
$$;

comment on function app.construct_game_round is
  'The ONLY way a round comes into existence (rule 42). The client never chooses its own
   prompt: it names a session, and the server selects, validates and records.

   Validates participants · BOTH still age eligible (0027) · session status · BOTH
   participants ready (0027) · open-round
   state · game type · the mutually permitted intensity RE-CHECKED at construction · prompt
   lifecycle and version · both participants'' required locales · translation parity for
   prompt AND every option label · servability · safety and content eligibility · and
   within-session duplication.

   Cross-session replay is NOT implemented here. An established connection''s replay
   carrying a level forward is M8 (rule 15).';

-- ---------------------------------------------------------------- completion
create or replace function app.complete_game_session(
  p_session_id uuid,
  p_actor_id   uuid
)
returns table (
  status        app.game_session_status,
  rounds_played integer
)
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare
  v_session app.game_sessions;
  v_open    integer;
  v_rounds  integer;
begin
  select * into v_session from app.game_sessions s
   where s.id = p_session_id
     and (s.user_lo = p_actor_id or s.user_hi = p_actor_id);

  if v_session.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;

  select count(*) into v_rounds
    from app.game_rounds r where r.session_id = p_session_id;

  -- Idempotent. Either participant may close a finished session, and both may send it.
  if v_session.status = 'complete' then
    return query select v_session.status, v_rounds;
    return;
  end if;

  if v_session.status <> 'active' then
    raise exception 'session is %, not active', v_session.status
      using errcode = 'invalid_parameter_value';
  end if;

  select count(*) into v_open
    from app.game_rounds r
   where r.session_id = p_session_id
     and not (
       exists (select 1 from app.game_answers a where a.session_id = r.session_id
                and a.round_index = r.round_index and a.user_id = v_session.user_lo)
       and
       exists (select 1 from app.game_answers a where a.session_id = r.session_id
                and a.round_index = r.round_index and a.user_id = v_session.user_hi)
     );

  if v_open > 0 then
    -- Not reinterpreted as an abandonment. `abandoned` is a real status with its own
    -- rules about what happens to a half-answered round, and inventing them here to make
    -- one call succeed would decide them by accident.
    raise exception 'a round is still open; the session cannot be completed yet'
      using errcode = 'invalid_parameter_value';
  end if;

  update app.game_sessions
     set status = 'complete', completed_at = now()
   where id = p_session_id;

  return query select 'complete'::app.game_session_status, v_rounds;
end;
$$;

comment on function app.complete_game_session is
  'Completion is idempotent and either participant may cause it. A session with an open
   round is REFUSED rather than silently recorded as abandoned — `abandoned` carries
   unsettled questions about a half-answered round, and answering them here to make a call
   succeed would settle them by accident.';

-- ---------------------------------------------------------------- Keep Talking
create table app.keep_talking_decisions (
  session_id uuid not null references app.game_sessions (id) on delete cascade,
  user_id    uuid not null references app.users (id) on delete cascade,
  keep       boolean not null,
  decided_at timestamptz not null default now(),

  primary key (session_id, user_id)
);

comment on table app.keep_talking_decisions is
  'PL-27. A PRIVATE mutual-consent decision, and the privacy is the design: a participant
   may read their own row and never the other''s, at any time, whatever the outcome.

   Personal data. Retention follows the session (`on delete cascade`), and the decision
   never reaches an operational log — a logged `keep = false` would disclose exactly what
   the non-attributing outcome exists to withhold (rules 50, M1 PL-30).

   A mutual decision creates NOTHING here. The connection and its persistent conversation
   are M8 (FDD B3, rule 16).';

alter table app.keep_talking_decisions enable row level security;

create policy keep_talking_select_own on app.keep_talking_decisions
  for select to authenticated
  using (user_id = app.current_user_id());

create or replace function app.record_keep_talking(
  p_session_id uuid,
  p_user_id    uuid,
  p_keep       boolean
)
returns table (outcome text)
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare
  v_session  app.game_sessions;
  v_other    uuid;
  v_existing boolean;
  v_mutual   boolean;
begin
  select * into v_session from app.game_sessions s
   where s.id = p_session_id
     and (s.user_lo = p_user_id or s.user_hi = p_user_id);

  if v_session.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;

  if v_session.status <> 'complete' then
    raise exception 'Keep Talking is decided after a session completes'
      using errcode = 'invalid_parameter_value';
  end if;

  v_other := case when v_session.user_lo = p_user_id
                  then v_session.user_hi else v_session.user_lo end;

  select k.keep into v_existing
    from app.keep_talking_decisions k
   where k.session_id = p_session_id and k.user_id = p_user_id;

  if v_existing is not null then
    if v_existing <> p_keep then
      raise exception 'a Keep Talking decision is final once recorded'
        using errcode = 'invalid_parameter_value';
    end if;
  else
    insert into app.keep_talking_decisions (session_id, user_id, keep)
    values (p_session_id, p_user_id, p_keep);
  end if;

  select coalesce(
           (select k.keep from app.keep_talking_decisions k
             where k.session_id = p_session_id and k.user_id = p_user_id), false)
         and
         coalesce(
           (select k.keep from app.keep_talking_decisions k
             where k.session_id = p_session_id and k.user_id = v_other), false)
    into v_mutual;

  -- ONE return, TWO possible values, and `closed` covers four different realities: they
  -- declined, both declined, I declined, or they have not decided yet. They are
  -- deliberately indistinguishable. A `pending` value would make the wait observable, and
  -- the length of a wait on a private consent decision IS the answer (rule 29) — which is
  -- also why nothing here returns a counterparty field or a timestamp.
  return query select case when v_mutual then 'mutual' else 'closed' end;
end;
$$;

comment on function app.record_keep_talking is
  'Returns `mutual` only on an AUTHORITATIVE both-said-yes, and `closed` for every other
   state — the other declined, both declined, or the other has not decided. Those four are
   one value on purpose: PL-30 is non-attributing, and a `pending` state would make the
   wait observable, which on a private consent decision is the answer itself (rule 29).

   Rule 75 binds the copy to THIS result: "You''re both Twinnin!" may render only on
   `mutual` from this function, never inferred client-side from two local states that look
   positive; and "You''ve been buzzed off." must NEVER render on `closed`, because `closed`
   is the private non-mutual outcome and that string would disclose a declining participant.

   A decision is final once recorded. Reversal is refused rather than updated: a decision
   that could be flipped after seeing an outcome is not a private decision.';

-- ---------------------------------------------------------------- client paths
revoke all on function app.invite_to_game(uuid, uuid, app.game_type)
  from public, anon, authenticated;
revoke all on function app.respond_to_game_invitation(uuid, uuid, boolean)
  from public, anon, authenticated;
revoke all on function app.set_session_ready(uuid, uuid)
  from public, anon, authenticated;
revoke all on function app.complete_game_session(uuid, uuid)
  from public, anon, authenticated;
revoke all on function app.record_keep_talking(uuid, uuid, boolean)
  from public, anon, authenticated;
revoke all on function app.construct_game_round(uuid, uuid)
  from public, anon, authenticated;

commit;
