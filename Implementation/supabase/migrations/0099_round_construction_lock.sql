-- 0099 — M11-F: serialise round construction per session (a concrete defect, found 2026-11-20).
--
-- `games-round` serves an OPEN round to the second caller and constructs only when none is open (rule 78), but
-- nothing serialised two simultaneous constructions. tests/hosted/game_round_race.py made both players ask at the
-- same instant: of 15 simultaneous requests, two answered 500 (both built the same round_index), two answered 409, and
-- one gave the two players DIFFERENT rounds (0 and 1) — a session that can never complete (`round_still_open`), the
-- signature of the intermittent failure recorded in M11-F §9. The function below is 0085's, unchanged except that
-- the session row is taken FOR UPDATE. No table, grant or rule changes.
begin;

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
  -- 0099: THE SESSION ROW IS LOCKED, so two constructions for one session run one after the other. Without it,
  -- two players asking for the next round at the same moment could both see "no open round" and build round N and
  -- round N+1 — each then answers a different round and the session can never complete (measured on DEV by
  -- tests/hosted/game_round_race.py: 5 of 15 simultaneous requests went wrong). The second caller now waits, its
  -- open-round check sees the first caller's committed round, and it is refused as "a round is still open" — which
  -- games-round answers by serving that round (rule 78).
  select * into v_session from app.game_sessions s
   where s.id = p_session_id
     and (s.user_lo = p_actor_id or s.user_hi = p_actor_id)
     for update;

  if v_session.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;

  -- (2) session state.
  if v_session.status <> 'active' then
    raise exception 'session is %, not active', v_session.status
      using errcode = 'invalid_parameter_value';
  end if;

  -- (1b) BOTH participants still interactive (0027). One message for either participant,
  -- so a counterparty's state stays unreadable. Deliberately NOT in app.submit_answer:
  -- see 0027.
  if not app.is_interactive(v_session.user_lo)
     or not app.is_interactive(v_session.user_hi)
     or app.restricted_for(v_session.user_lo, 'play.participate')
     or app.restricted_for(v_session.user_hi, 'play.participate') then
    raise exception 'this session cannot continue'
      using errcode = 'insufficient_privilege';
  end if;

  -- (2b) BOTH participants ready (0027).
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

  -- (11) the SUBJECT, where the game has one. New in 0031. Assigned by the server from
  -- the session and its recorded history; the actor is not consulted, so it makes no
  -- difference which participant's request happened to construct the round.
  insert into app.game_rounds
         (session_id, round_index, source_id, source_version, subject_user_id)
  values (p_session_id, v_next, v_pick.source_id, v_pick.source_version,
          app.next_round_subject(p_session_id));

  return query select v_next, v_pick.source_id, v_pick.source_version;
end;
$$;

revoke all on function app.construct_game_round(uuid, uuid) from public, anon, authenticated;

commit;
