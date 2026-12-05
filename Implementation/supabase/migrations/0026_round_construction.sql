-- 0026 — Authoritative round construction, answer submission and reveal.
--
-- M7. The domain layer is the only writer of game state (rule 42, FDD E1 / TDD E1), and
-- the client never chooses its own prompt. Three functions, each `security definer` so the
-- domain layer can enforce a transition the caller could not perform directly, and each
-- revoked from every client role.
--
-- The reveal invariant, stated once because everything else here serves it:
--
--     A PARTICIPANT'S ANSWER IS NOT READABLE BY THE OTHER UNTIL THE SERVER SAYS SO.
--
-- Enforced in three independent places, so that no single mistake exposes it:
--   1. `app.game_answers` RLS restricts SELECT to `user_id = app.current_user_id()` —
--      a direct read cannot see a counterparty's answer at any time (0025).
--   2. `app.round_reveal()` returns the counterparty's option key as NULL until both
--      answers are committed, and the response SHAPE does not change on reveal — the same
--      columns come back either way, so the shape itself is not a side channel.
--   3. No function returns a counterparty's `answered_at`. A timestamp would disclose who
--      answered first, and "no progress indicator while waiting on another player"
--      (rule 29) exists precisely because that duration leaks.

begin;

-- ---------------------------------------------------------------- round construction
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
  -- (1) participants. A non-participant gets the same refusal as a nonexistent session:
  -- "exists but not yours" must not be distinguishable from "does not exist".
  select * into v_session from app.game_sessions s
   where s.id = p_session_id
     and (s.user_lo = p_actor_id or s.user_hi = p_actor_id);

  if v_session.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;

  -- (2) session and round state. A new round cannot be constructed while a previous one
  -- is still open: that would let a participant skip a prompt they did not like, and the
  -- skipped round would sit in history as unanswered evidence.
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
    raise exception 'a round is still open; both participants answer before the next round'
      using errcode = 'invalid_parameter_value';
  end if;

  -- (4) the mutually permitted intensity, RE-CHECKED at construction time. A ceiling can
  -- fall between sessions — a comfort change or a policy edit — and a session must never
  -- serve above what is permitted NOW. Fails closed: if the ceiling has dropped below the
  -- session's level, no round is built.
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

  -- (3)(5)(7)(8)(9) are all the servability join: game type, approved and not superseded,
  -- intensity within the source's level and its safety class, and a `reviewed` rendering
  -- plus reviewed option labels at THIS source version for EVERY required locale.
  --
  -- (10) duplication: a prompt already served in this session is excluded. Cross-session
  -- replay is a different rule — an established connection's replay carrying a level
  -- forward is M8 (rule 15) — and is deliberately NOT implemented here rather than
  -- guessed at.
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
    -- No fallback, no relaxation, no reaching for another locale. An exhausted or
    -- parity-blocked catalogue stops the round (rule 35).
    raise exception
      'no servable prompt for this session: game %, intensity %, locales %. A round is '
      'never built from an unservable prompt and never falls back to another locale.',
      v_session.game_type, v_session.intensity_level, v_locales
      using errcode = 'no_data_found';
  end if;

  -- Recorded BEFORE either participant receives it. The insert and the rendering read are
  -- in the same transaction, in this order, so there is no window in which a prompt has
  -- been shown but not recorded.
  insert into app.game_rounds (session_id, round_index, source_id, source_version)
  values (p_session_id, v_next, v_pick.source_id, v_pick.source_version);

  return query select v_next, v_pick.source_id, v_pick.source_version;
end;
$$;

comment on function app.construct_game_round is
  'The ONLY way a round comes into existence (rule 42). The client never chooses its own
   prompt: it names a session, and the server selects, validates and records.

   Validates participants · session and round state · game type · the mutually permitted
   intensity RE-CHECKED at construction · prompt lifecycle and version · both participants''
   required locales · translation parity for prompt AND every option label · servability ·
   safety and content eligibility · and within-session duplication.

   Cross-session replay is NOT implemented here. An established connection''s replay
   carrying a level forward is M8 (rule 15), and guessing at it would be working ahead.';

-- ---------------------------------------------------------------- localized rendering
create or replace function app.round_prompt_for_user(
  p_session_id  uuid,
  p_round_index integer,
  p_user_id     uuid
)
returns table (
  source_id      uuid,
  source_version integer,
  locale         text,
  prompt_text    text,
  options        jsonb
)
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare v_round record; v_locale text;
begin
  select r.source_id, r.source_version into v_round
    from app.game_rounds r
    join app.game_sessions s on s.id = r.session_id
   where r.session_id = p_session_id
     and r.round_index = p_round_index
     and (s.user_lo = p_user_id or s.user_hi = p_user_id);

  if v_round.source_id is null then
    raise exception 'no such round' using errcode = 'no_data_found';
  end if;

  select u.locale into v_locale from app.users u where u.id = p_user_id;

  return query
  select v_round.source_id,
         v_round.source_version,
         v_locale,
         pr.prompt_text,
         (select jsonb_agg(jsonb_build_object('option_key', o.option_key, 'label', orr.label)
                   order by o.slot_index)
            from app.prompt_option_slots o
            join app.prompt_option_renderings orr
              on orr.source_id = o.source_id
             and orr.slot_index = o.slot_index
             and orr.source_version = v_round.source_version
             and orr.locale = v_locale
             and orr.status = 'reviewed'
           where o.source_id = v_round.source_id)
    from app.prompt_renderings pr
   where pr.source_id = v_round.source_id
     and pr.source_version = v_round.source_version
     and pr.locale = v_locale
     and pr.status = 'reviewed';
end;
$$;

comment on function app.round_prompt_for_user is
  'Both participants receive the SAME source and version, each in their OWN reviewed
   locale. The identity of the prompt is shared; only the rendering differs — which is the
   whole reason a source carries no text (rule 35).

   Returns no row if the caller''s locale has no reviewed rendering at this version. That
   cannot happen for a round built by app.construct_game_round(), because parity was a
   precondition of selecting the prompt; it returning nothing would mean a rendering was
   un-reviewed mid-session, and an empty result is the correct response to that — never a
   fallback to the other locale.';

-- ---------------------------------------------------------------- answer submission
create or replace function app.submit_answer(
  p_session_id  uuid,
  p_round_index integer,
  p_user_id     uuid,
  p_option_key  text
)
returns table (
  accepted boolean,
  revealed boolean
)
language plpgsql
security definer
set search_path = app, policy, pg_temp
as $$
declare
  v_session app.game_sessions;
  v_round   record;
  v_existing text;
  v_both    boolean;
begin
  -- The authenticated participant must belong to this session, and may only submit for
  -- THEMSELVES: the user id is the actor, and there is no "on behalf of" parameter.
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

  select r.source_id, r.source_version into v_round
    from app.game_rounds r
   where r.session_id = p_session_id and r.round_index = p_round_index;

  if v_round.source_id is null then
    raise exception 'no such round' using errcode = 'no_data_found';
  end if;

  -- The option key must exist on the prompt that was actually served. Also enforced by
  -- trigger on the table, deliberately: a validation in one place is a validation one
  -- refactor away from gone.
  if not exists (
    select 1 from app.prompt_option_slots o
     where o.source_id = v_round.source_id and o.option_key = p_option_key
  ) then
    raise exception 'option key % is not an option on the prompt served in this round',
      p_option_key using errcode = 'check_violation';
  end if;

  -- IDEMPOTENT, not "upsert". A retry of the same answer is accepted and changes nothing;
  -- a DIFFERENT answer is refused, because an answer locks once committed. The two cases
  -- must not be collapsed: an upsert would let a participant who saw a reveal change
  -- their answer afterwards.
  select a.option_key into v_existing
    from app.game_answers a
   where a.session_id = p_session_id
     and a.round_index = p_round_index
     and a.user_id = p_user_id;

  if v_existing is not null then
    if v_existing <> p_option_key then
      raise exception
        'an answer is locked once committed; this round was already answered differently'
        using errcode = 'invalid_parameter_value';
    end if;
    -- Same key: a duplicate delivery. No second row exists to create, so no duplicate
    -- evidence can exist either — the primary key is (session, round, user).
  else
    insert into app.game_answers (session_id, round_index, user_id, option_key)
    values (p_session_id, p_round_index, p_user_id, p_option_key);
  end if;

  select exists (select 1 from app.game_answers a where a.session_id = p_session_id
                  and a.round_index = p_round_index and a.user_id = v_session.user_lo)
         and
         exists (select 1 from app.game_answers a where a.session_id = p_session_id
                  and a.round_index = p_round_index and a.user_id = v_session.user_hi)
    into v_both;

  return query select true, v_both;
end;
$$;

comment on function app.submit_answer is
  'Authoritative and idempotent. A retry of the SAME option key is accepted and creates
   nothing; a DIFFERENT key is refused, because an answer locks on commit — otherwise a
   participant who had seen a reveal could change their answer.

   Note what this function does NOT take: no score, no relevance, no dimension, no
   presentation, no reveal flag. There is no parameter through which a client could supply
   one, so "client-provided scoring values are ignored" is a property of the signature
   rather than a validation that could be forgotten (rule 6).

   `revealed` is the only bit returned about the counterparty, and it is never their
   answer.';

-- ---------------------------------------------------------------- reveal
create or replace function app.round_reveal(
  p_session_id  uuid,
  p_round_index integer,
  p_user_id     uuid
)
returns table (
  revealed           boolean,
  own_option_key     text,
  other_option_key   text
)
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare
  v_session app.game_sessions;
  v_other   uuid;
  v_both    boolean;
begin
  select * into v_session from app.game_sessions s
   where s.id = p_session_id
     and (s.user_lo = p_user_id or s.user_hi = p_user_id);

  if v_session.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;

  v_other := case when v_session.user_lo = p_user_id
                  then v_session.user_hi else v_session.user_lo end;

  select exists (select 1 from app.game_answers a where a.session_id = p_session_id
                  and a.round_index = p_round_index and a.user_id = p_user_id)
         and
         exists (select 1 from app.game_answers a where a.session_id = p_session_id
                  and a.round_index = p_round_index and a.user_id = v_other)
    into v_both;

  -- ONE return statement, ONE shape, both branches. The counterparty's key is null until
  -- the condition is met. Two separate returns would be two shapes, and a difference in
  -- shape — a missing column, a different row count — is itself a disclosure.
  return query
  select v_both,
         (select a.option_key from app.game_answers a
           where a.session_id = p_session_id and a.round_index = p_round_index
             and a.user_id = p_user_id),
         case when v_both then
           (select a.option_key from app.game_answers a
             where a.session_id = p_session_id and a.round_index = p_round_index
               and a.user_id = v_other)
         else null end;
end;
$$;

comment on function app.round_reveal is
  'The SERVER controls reveal eligibility. In Live mode both valid answers must be
   committed before either is released; Turn-Based uses the same function and therefore the
   same invariant, so the waiting behaviour differs in presentation only and never in what
   is readable.

   What is deliberately NOT returned: the counterparty''s `answered_at`. A timestamp
   discloses who answered first, and rule 29''s ban on a progress indicator while waiting
   on another player exists because that duration leaks. The response shape is identical
   before and after reveal, so the shape is not a side channel either.

   A mismatch is CONTENT, not failure (rule 24): this function reports two option keys and
   makes no judgement about whether they agree. Nothing here returns a notion of
   correctness for a preference game, because there is none.';

-- No client may call any of these directly: they are the domain layer's, reached through
-- the authenticated API (rules 42 and 73).
revoke all on function app.construct_game_round(uuid, uuid) from public, anon, authenticated;
revoke all on function app.round_prompt_for_user(uuid, integer, uuid) from public, anon, authenticated;
revoke all on function app.submit_answer(uuid, integer, uuid, text) from public, anon, authenticated;
revoke all on function app.round_reveal(uuid, integer, uuid) from public, anon, authenticated;

commit;
