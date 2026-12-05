-- 0028 — Closing a session that can no longer be played.
--
-- M7, and it exists because 0027 created a condition with no exit. Stated plainly:
--
--   * every game endpoint is gated on age eligibility (rule 14), so a participant who
--     loses eligibility with a round OPEN cannot answer it;
--   * `app.complete_game_session` refuses a session with an open round, deliberately —
--     recording an unfinished session as `complete` would be a lie in the data;
--   * so the session stays `active` for ever, and because a pair may have only one active
--     session, the still-eligible participant is blocked from ever playing them again.
--
-- The same trap closes on a dropped ceiling: a comfort change or a policy edit can put the
-- session's level above what is now permitted, and `construct_game_round` then refuses
-- every further round (0026/0027) while the session stays active.
--
-- One function, and TWO things about it are deliberate:
--
-- **It does not say WHY.** A function that could only be called when the counterparty is
-- ineligible would make success a reliable test of another account's eligibility state —
-- rule 64 keeps that from being readable, and a side channel built to fix a deadlock is
-- still a side channel. So the permitting condition is "this session cannot continue",
-- which covers a lost eligibility AND a dropped ceiling, and the result names neither.
-- `construct_game_round` already refuses those two causes with one error for the same
-- reason, so this adds no channel that did not exist.
--
-- **It is not "quit this game".** A participant leaving a session that can still be played
-- is a product decision with its own screens and its own rules about a half-answered
-- round, and it is NOT settled here. A session that can continue is refused.

begin;

create or replace function app.abandon_unplayable_session(
  p_session_id uuid,
  p_actor_id   uuid
)
returns table (status app.game_session_status)
language plpgsql
security definer
set search_path = app, policy, pg_temp
as $$
declare
  v_session   app.game_sessions;
  v_pc        record;
  v_reachable app.intensity_level;
  v_playable  boolean;
begin
  select * into v_session from app.game_sessions s
   where s.id = p_session_id
     and (s.user_lo = p_actor_id or s.user_hi = p_actor_id);

  if v_session.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;

  -- Idempotent: a second call from either participant returns the state rather than
  -- failing, because both clients will reach the same dead end at the same moment.
  if v_session.status = 'abandoned' then
    return query select v_session.status;
    return;
  end if;

  -- A completed session has its own closure and its own Keep Talking decision. Re-opening
  -- that to mark it abandoned would destroy a real outcome.
  if v_session.status <> 'active' then
    raise exception 'session is %, not active', v_session.status
      using errcode = 'invalid_parameter_value';
  end if;

  -- The SAME two checks `construct_game_round` performs. If a round could still be built,
  -- the session is not stranded and this is not the function for it.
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

  v_playable :=
    app.is_interactive(v_session.user_lo)
    and app.is_interactive(v_session.user_hi)
    and v_session.intensity_level <= v_reachable;

  if v_playable then
    -- Not an authorization failure and not a disclosure: the caller learns only that their
    -- own session is fine, which calling games-round would have told them anyway.
    raise exception
      'this session can still be played; leaving a playable session is a separate product '
      'decision and is not implemented here'
      using errcode = 'invalid_parameter_value';
  end if;

  update app.game_sessions
     set status = 'abandoned'
   where id = p_session_id;

  return query select 'abandoned'::app.game_session_status;
end;
$$;

comment on function app.abandon_unplayable_session is
  'The exit from a session that can no longer be played — a participant who is no longer
   age eligible, or a reachable ceiling that has fallen below the session''s level. Without
   it, an open round that cannot be answered keeps the session `active` for ever and blocks
   the pair from starting another (0027).

   WHAT IT DOES NOT DO, each for a reason:
     * it does not say WHICH cause applies, so success is not a test of a counterparty''s
       eligibility (rule 64);
     * it does not close a session that can still be played — leaving a playable game is a
       separate product decision with its own rules about a half-answered round;
     * it does not mark the session `complete`, because it is not. An abandoned session
       therefore does NOT reach the Keep Talking decision, which is correct: an account
       that is not age eligible is inert, and a connection to it is exactly what rule 14
       forbids.

   The half-answered round is left exactly as it is. It is not chemistry evidence and never
   was: a round counts as evidence only when BOTH participants answered it (rule 77), so
   nothing has to be cleaned up for the evidence model to stay honest.

   KNOWN AND ACCEPTED LIMIT: if BOTH participants are inert, neither can call this, because
   every game endpoint is eligibility-gated. The session stays active — and nobody is
   blocked by it, because neither account may play at all.';

revoke all on function app.abandon_unplayable_session(uuid, uuid)
  from public, anon, authenticated;

commit;
