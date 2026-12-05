-- 0031_round_subject_model.sql
--
-- M7 · G3. Guess Me's round model, as decided 2026-11-11
-- (`Milestones/M7/M7-G3-Guess-Me-Decisions.md`, decisions 1-3).
--
-- A renderer-required domain change under rule 78: Guess Me cannot be built on a round
-- that does not know whose answer is being guessed.
--
-- THE MODEL. A Guess Me round has ONE AUTHORITATIVE SUBJECT. The subject gives their own
-- truthful answer; the other participant PREDICTS it. Both stored answers stay ordinary
-- option keys, one per user per round, exactly as for every other game — the MEANING of a
-- key comes from the round role:
--
--     subject's key   -> their truthful answer
--     predictor's key -> a prediction of the subject
--
-- WHAT THE SERVER OWNS (rule 6). The subject is assigned here, at round construction, and
-- nowhere else. No function takes a subject as a parameter, so "the client must not
-- choose the subject" is a property of the signatures rather than a validation that could
-- be forgotten. Once written the subject is immutable: a retry, a reconnect and a resume
-- all read the same stored row.
--
-- ALTERNATION. The first subject is derived from the session id — so it is neither always
-- the inviter nor always the lower user id — and every later round takes the participant
-- who was NOT the previous round's STORED subject. Deterministic, and fair across a
-- session of any even length.
--
-- WHICH GAMES HAVE A SUBJECT is configuration, not a game name in a predicate (the same
-- discipline as 0030's `option_budget is not null`): `app.game_round_models`.
--
-- EVIDENCE PROVENANCE ONLY (decision 3). `app.game_answer_provenance` classifies each
-- stored answer as the participant's `own_answer` or as a `prediction`. That is ALL this
-- migration establishes about chemistry. It adds no weight, no band, no threshold, no
-- percentage and no formula; **D-M4-12 remains OPEN**, `app.chemistry_rules` stays empty
-- and `app.chemistry_presentation()` is untouched and still returns `unavailable`.
--
-- Forward-only (rule 53). This is the EXPAND step. The contract step — dropping
-- `prompt_option_slots.is_correct_for` — is 0032, on its own.

begin;

-- ---------------------------------------------------------------- which games have a subject
create table app.game_round_models (
  game_type   app.game_type primary key,
  has_subject boolean not null,
  note        text not null
);

comment on table app.game_round_models is
  'Structural configuration: whether a game''s round has ONE authoritative subject whose
   answer the other participant predicts (M7 G3 decision 1). Not personal data and not
   jurisdictional. Read by app.construct_game_round() so that the subject model is a row
   rather than a game name compiled into a function.';

insert into app.game_round_models (game_type, has_subject, note) values
  ('would_you_rather',   false, 'Symmetric: both answer for themselves'),
  ('red_green_flag',     false, 'Symmetric: both answer for themselves'),
  ('chemistry_cards',    false, 'Symmetric: both answer for themselves'),
  ('who_is_more_likely', false, 'Symmetric: both name a participant (self / counterparty)'),
  ('guess_me',           true,  'One subject answers truthfully; the other predicts (M7 G3)');

alter table app.game_round_models enable row level security;
revoke all on app.game_round_models from anon, authenticated;

-- ---------------------------------------------------------------- the subject, on the round
alter table app.game_rounds
  add column subject_user_id uuid null references app.users (id) on delete cascade;

comment on column app.game_rounds.subject_user_id is
  'M7 G3 decision 1. The participant whose TRUTHFUL answer this round is about; the other
   participant predicts it. NULL for every game without a subject model
   (app.game_round_models). Assigned server-side by app.construct_game_round() and
   IMMUTABLE afterwards — a retry, reconnect or resume never reassigns it. Not a secret:
   both participants know who the subject of a round is.';

create or replace function app.enforce_round_subject()
returns trigger
language plpgsql
set search_path = app, pg_temp
as $$
declare
  v_session     app.game_sessions;
  v_has_subject boolean;
begin
  if tg_op = 'UPDATE' then
    if new.subject_user_id is distinct from old.subject_user_id then
      raise exception 'a round''s subject is assigned once and never reassigned'
        using errcode = 'check_violation';
    end if;
    return new;
  end if;

  select * into v_session from app.game_sessions s where s.id = new.session_id;

  select m.has_subject into v_has_subject
    from app.game_round_models m where m.game_type = v_session.game_type;

  -- Fail closed: a game with no declared round model cannot have a round built at all,
  -- rather than quietly being treated as symmetric.
  if v_has_subject is null then
    raise exception 'game % has no round model configured', v_session.game_type
      using errcode = 'check_violation';
  end if;

  if v_has_subject then
    if new.subject_user_id is null then
      raise exception 'a % round requires a subject', v_session.game_type
        using errcode = 'check_violation';
    end if;
    if new.subject_user_id <> v_session.user_lo
       and new.subject_user_id <> v_session.user_hi then
      raise exception 'a round''s subject must be a participant in its session'
        using errcode = 'check_violation';
    end if;
  elsif new.subject_user_id is not null then
    raise exception 'a % round has no subject', v_session.game_type
      using errcode = 'check_violation';
  end if;

  return new;
end;
$$;

comment on function app.enforce_round_subject is
  'A subject exists exactly where the game''s round model says one does, is always one of
   the two participants, and is never reassigned. Enforced on the table as well as in
   app.construct_game_round(), deliberately: a validation in one place is a validation one
   refactor away from gone.';

create trigger game_rounds_subject
  before insert or update on app.game_rounds
  for each row execute function app.enforce_round_subject();

-- ---------------------------------------------------------------- subject assignment
create or replace function app.next_round_subject(
  p_session_id uuid
)
returns uuid
language plpgsql
stable
set search_path = app, pg_temp
as $$
declare
  v_session     app.game_sessions;
  v_has_subject boolean;
  v_previous    uuid;
begin
  select * into v_session from app.game_sessions s where s.id = p_session_id;
  if v_session.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;

  select m.has_subject into v_has_subject
    from app.game_round_models m where m.game_type = v_session.game_type;

  if v_has_subject is null then
    raise exception 'game % has no round model configured', v_session.game_type
      using errcode = 'check_violation';
  end if;
  if not v_has_subject then
    return null;
  end if;

  -- ALTERNATE from what was actually recorded, not from a parity that assumes it.
  select r.subject_user_id into v_previous
    from app.game_rounds r
   where r.session_id = p_session_id
   order by r.round_index desc
   limit 1;

  if v_previous is not null then
    return case when v_previous = v_session.user_lo
                then v_session.user_hi else v_session.user_lo end;
  end if;

  -- The FIRST subject: one bit of a hash of the session id. Deterministic for the
  -- session, and independent of who invited whom and of which user id sorts lower, so
  -- neither is systematically made to go first.
  return case when (get_byte(decode(md5(p_session_id::text), 'hex'), 0) & 1) = 0
              then v_session.user_lo else v_session.user_hi end;
end;
$$;

comment on function app.next_round_subject is
  'Who the subject of the NEXT round of this session is, or NULL for a game with no
   subject model. Takes a session and nothing else: there is no parameter through which a
   caller could nominate a subject (rule 6). Internal to app.construct_game_round().';

-- ---------------------------------------------------------------- construction, with a subject
-- REPLACED, not edited (rule 53). Identical to 0027's definition except that the insert
-- now records the server-assigned subject. Every validation is carried over unchanged.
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

  -- (1b) BOTH participants still interactive (0027). One message for either participant,
  -- so a counterparty's state stays unreadable. Deliberately NOT in app.submit_answer:
  -- see 0027.
  if not app.is_interactive(v_session.user_lo)
     or not app.is_interactive(v_session.user_hi) then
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

comment on function app.construct_game_round is
  'The ONLY way a round comes into existence (rule 42). The client never chooses its own
   prompt: it names a session, and the server selects, validates and records.

   Validates participants · BOTH still age eligible (0027) · session status · BOTH
   participants ready (0027) · open-round state · game type · the mutually permitted
   intensity RE-CHECKED at construction · prompt lifecycle and version · both
   participants'' required locales · translation parity for prompt AND every option label
   · servability · safety and content eligibility · and within-session duplication.

   0031: where the game has a subject model (app.game_round_models), the round''s SUBJECT
   is assigned here, server-side, alternating across the session. There is no parameter
   naming a subject, and the constructing actor has no influence on who it is.

   Cross-session replay is NOT implemented here. An established connection''s replay
   carrying a level forward is M8 (rule 15), and guessing at it would be working ahead.';

-- ---------------------------------------------------------------- the caller's role
create type app.round_role as enum ('subject', 'predictor');

create or replace function app.round_role_for_user(
  p_session_id  uuid,
  p_round_index integer,
  p_user_id     uuid
)
returns app.round_role
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $$
declare
  v_found   boolean;
  v_subject uuid;
begin
  select true, r.subject_user_id into v_found, v_subject
    from app.game_rounds r
    join app.game_sessions s on s.id = r.session_id
   where r.session_id = p_session_id
     and r.round_index = p_round_index
     and (s.user_lo = p_user_id or s.user_hi = p_user_id);

  -- The same refusal for a non-participant as for a nonexistent round.
  if v_found is null then
    raise exception 'no such round' using errcode = 'no_data_found';
  end if;

  if v_subject is null then
    return null;
  end if;

  return case when v_subject = p_user_id
              then 'subject'::app.round_role else 'predictor'::app.round_role end;
end;
$$;

comment on function app.round_role_for_user is
  'The caller''s role in a round: `subject` (their answer is their own truthful one),
   `predictor` (their answer is a prediction of the subject), or NULL for a game with no
   subject model. Read from the stored round, so it is the same on every call.

   It returns a ROLE and never a user id, and it says nothing about whether either
   participant has answered: the role is public to both participants, the answers are not
   (app.round_reveal() is unchanged and still the only path to a counterparty''s key).';

-- ---------------------------------------------------------------- evidence provenance
create type app.answer_provenance as enum ('own_answer', 'prediction');

create view app.game_answer_provenance as
  select a.session_id,
         a.round_index,
         a.user_id,
         a.option_key,
         case when r.subject_user_id is not null and r.subject_user_id <> a.user_id
              then 'prediction'::app.answer_provenance
              else 'own_answer'::app.answer_provenance
         end as provenance
    from app.game_answers a
    join app.game_rounds r
      on r.session_id = a.session_id and r.round_index = a.round_index;

comment on view app.game_answer_provenance is
  'M7 G3 decision 3 — EVIDENCE PROVENANCE ONLY. Every stored answer, classified:

     own_answer  the participant answering for themselves — every answer in a symmetric
                 game, and the SUBJECT''s answer in a subject-model round. May provide
                 preference / dimension evidence per the prompt''s relevance metadata.
     prediction  the PREDICTOR''s answer in a subject-model round. It is a statement about
                 the subject and is NEVER the predictor''s own preference.

   Any rule that reads an answer key as a preference reads it THROUGH THIS VIEW with
   `provenance = ''own_answer''`; reading app.game_answers directly would let a guess count
   as the guesser''s own taste. tests/sql/220 holds an allowlist of the functions that may
   touch answer keys at all, so a new reader cannot arrive unexamined.

   This establishes NO scoring weight, band, threshold, percentage or formula. Whether
   and how prediction accuracy contributes to an evidence model is D-M4-12, which remains
   OPEN; nothing reads this view yet, and app.chemistry_presentation() is unchanged.

   Personal data: it exposes answer keys. Domain layer only — no client grant (rules 42
   and 73), and never logged (rule 50).';

revoke all on app.game_answer_provenance from public, anon, authenticated;

-- No client may call any of these directly (rules 42 and 73).
revoke all on function app.enforce_round_subject() from public, anon, authenticated;
revoke all on function app.next_round_subject(uuid) from public, anon, authenticated;
revoke all on function app.round_role_for_user(uuid, integer, uuid)
  from public, anon, authenticated;
revoke all on function app.construct_game_round(uuid, uuid)
  from public, anon, authenticated;

commit;
