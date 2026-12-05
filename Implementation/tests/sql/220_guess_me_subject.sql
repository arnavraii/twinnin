-- 220_guess_me_subject.sql
-- M7 · G3. Guess Me's round model: one authoritative SUBJECT per round, assigned by the
-- server; answer meaning from the round role; evidence PROVENANCE and nothing more
-- (`Milestones/M7/M7-G3-Guess-Me-Decisions.md`, decisions 1-3; migrations 0031, 0032).
--
-- The invariants this suite is built around:
--
--     THE SERVER ASSIGNS THE SUBJECT, ONCE. No caller can nominate, change or re-roll it.
--     A PREDICTION IS NEVER THE PREDICTOR'S OWN PREFERENCE.
--
-- Paired throughout (rule 74). Every "the predictor's key is not a preference" sits
-- beside "the subject's key IS", and beside a symmetric game where BOTH keys are — a
-- classifier that called everything a prediction, or nothing, would otherwise pass.

\set ON_ERROR_STOP on

begin;

create temporary table fx (k text primary key, v uuid);

-- ---------------------------------------------------------------- a pair, a match, a catalogue
do $$
declare
  v_ver uuid; a uuid := gen_random_uuid(); b uuid := gen_random_uuid();
  c uuid := gen_random_uuid();
  lo uuid; hi uuid; pc record; s uuid; i integer; m uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'chemistry');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted');

  insert into auth.users (id) values (a), (b), (c);
  -- A MIXED-LOCALE pair on purpose: a is en-CA, b is fr-CA. Guess Me's options are text,
  -- so every round this suite builds is also a round that needed full option parity.
  insert into app.users (id, jurisdiction_code, locale, comfort_ceiling,
                         age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version)
  values (a, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (b, 'CA-ON', 'fr-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (c, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1);

  lo := least(a, b); hi := greatest(a, b);
  select * into pc from policy.pair_ceiling('CA-ON', 'CA-ON');

  insert into app.matches (user_lo, user_hi, policy_a_id, policy_a_version,
                           policy_b_id, policy_b_version, effective_ceiling)
  values (lo, hi, pc.policy_a_id, pc.policy_a_version,
          pc.policy_b_id, pc.policy_b_version, pc.effective_ceiling)
  returning id into m;

  insert into fx (k, v) values ('a', a), ('b', b), ('c', c),
                               ('lo', lo), ('hi', hi), ('match', m);

  -- Six parity-complete Guess Me prompts (prompt AND both option labels, both locales),
  -- and two Would You Rather prompts for the symmetric positive control.
  for i in 1..6 loop
    insert into app.prompt_sources
      (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
    values ('guess_me', 'icebreaker', 'binary', 'general', 'approved', now(), 'test')
    returning id into s;
    insert into app.prompt_option_slots (source_id, slot_index, option_key)
    values (s, 0, 'first'), (s, 1, 'second');
    insert into app.prompt_renderings
      (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
    values (s, 1, 'en-CA', 'Guess ' || i || '?', 'reviewed', 'test', now()),
           (s, 1, 'fr-CA', 'Devine ' || i || ' ?', 'reviewed', 'test', now());
    insert into app.prompt_option_renderings
      (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
    values (s, 1, 0, 'en-CA', 'Coffee', 'reviewed', 'test', now()),
           (s, 1, 1, 'en-CA', 'Tea',    'reviewed', 'test', now()),
           (s, 1, 0, 'fr-CA', 'Café',   'reviewed', 'test', now()),
           (s, 1, 1, 'fr-CA', 'Thé',    'reviewed', 'test', now());
    insert into app.prompt_dimension_relevance (source_id, dimension_code, weight)
    values (s, 'communication', 'high');
  end loop;

  for i in 1..2 loop
    insert into app.prompt_sources
      (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
    values ('would_you_rather', 'icebreaker', 'binary', 'general', 'approved', now(), 'test')
    returning id into s;
    insert into app.prompt_option_slots (source_id, slot_index, option_key)
    values (s, 0, 'early'), (s, 1, 'late');
    insert into app.prompt_renderings
      (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
    values (s, 1, 'en-CA', 'Rather ' || i || '?', 'reviewed', 'test', now()),
           (s, 1, 'fr-CA', 'Plutôt ' || i || ' ?', 'reviewed', 'test', now());
    insert into app.prompt_option_renderings
      (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
    values (s, 1, 0, 'en-CA', 'Early', 'reviewed', 'test', now()),
           (s, 1, 1, 'en-CA', 'Late',  'reviewed', 'test', now()),
           (s, 1, 0, 'fr-CA', 'Tôt',   'reviewed', 'test', now()),
           (s, 1, 1, 'fr-CA', 'Tard',  'reviewed', 'test', now());
  end loop;
end;
$$;

-- A helper for this suite only: invite, accept, both ready. Returns the session.
create function pg_temp.start_session(p_game app.game_type) returns uuid
language plpgsql as $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  m uuid := (select v from fx where k = 'match');
  inv uuid; resp record;
begin
  select invitation_id into inv from app.invite_to_game(a, m, p_game);
  select * into resp from app.respond_to_game_invitation(b, inv, true);
  perform app.set_session_ready(resp.session_id, a);
  perform app.set_session_ready(resp.session_id, b);
  return resp.session_id;
end;
$$;

-- ================================================================ A. THE SERVER ASSIGNS
-- THE SUBJECT — a participant, recorded on the round, the same on every read.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c');
  sess uuid; r record; subj uuid; ra app.round_role; rb app.round_role; i integer;
begin
  sess := pg_temp.start_session('guess_me');
  insert into fx (k, v) values ('gm', sess);

  select * into r from app.construct_game_round(sess, a);
  if r.round_index <> 0 then
    raise exception 'POSITIVE CONTROL FAILED: no first Guess Me round (%)', r;
  end if;

  select subject_user_id into subj from app.game_rounds
   where session_id = sess and round_index = 0;
  if subj is null then
    raise exception 'a Guess Me round was constructed with no subject';
  end if;
  if subj <> a and subj <> b then
    raise exception 'the subject is not a participant in the session';
  end if;

  -- Exactly one subject and one predictor, and each caller is told their OWN role.
  ra := app.round_role_for_user(sess, 0, a);
  rb := app.round_role_for_user(sess, 0, b);
  if ra is null or rb is null or ra = rb then
    raise exception 'roles are not one subject and one predictor (% / %)', ra, rb;
  end if;
  if (ra = 'subject') <> (subj = a) then
    raise exception 'the role reported to a participant disagrees with the stored subject';
  end if;

  -- DETERMINISTIC for an already-created round: retry, reconnect and resume are all just
  -- another read of the same row.
  for i in 1..5 loop
    if app.round_role_for_user(sess, 0, a) <> ra
       or app.round_role_for_user(sess, 0, b) <> rb then
      raise exception 'a role changed between reads of the same round';
    end if;
  end loop;

  -- A third party learns nothing — the same refusal as for a nonexistent round.
  begin
    perform app.round_role_for_user(sess, 0, c);
    raise exception 'a non-participant was told a role';
  exception when no_data_found then null;
  end;
  begin
    perform app.round_role_for_user(sess, 99, a);
    raise exception 'a role was reported for a round that does not exist';
  exception when no_data_found then null;
  end;

  raise notice 'PASS: the server assigns one participant as subject, each caller reads their own role, and repeated reads never change it';
end;
$$;

-- ================================================================ B. NO CALLER CAN CHOOSE
-- OR CHANGE THE SUBJECT.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c');
  sess uuid := (select v from fx where k = 'gm');
  subj uuid; other uuid; n integer; src uuid;
begin
  select subject_user_id into subj from app.game_rounds
   where session_id = sess and round_index = 0;
  other := case when subj = a then b else a end;

  -- (1) the stored subject cannot be REASSIGNED, to the other participant or to null.
  begin
    update app.game_rounds set subject_user_id = other
     where session_id = sess and round_index = 0;
    raise exception 'a round''s subject was reassigned';
  exception when check_violation then null;
  end;
  begin
    update app.game_rounds set subject_user_id = null
     where session_id = sess and round_index = 0;
    raise exception 'a round''s subject was cleared';
  exception when check_violation then null;
  end;

  -- (2) a second construction while the round is open is REFUSED, so re-requesting a
  -- round is not a way to re-roll the subject.
  begin
    perform app.construct_game_round(sess, other);
    raise exception 'a second round was constructed while the first was open';
  exception when invalid_parameter_value then null;
  end;
  if (select subject_user_id from app.game_rounds
       where session_id = sess and round_index = 0) <> subj then
    raise exception 'the refused construction changed the subject';
  end if;

  -- (3) no domain function that builds or reads a round takes a subject: the signatures
  -- are the control (rule 6).
  select count(*) into n
    from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
   where ns.nspname = 'app'
     and p.proname in ('construct_game_round', 'submit_answer', 'round_reveal',
                       'round_prompt_for_user', 'round_role_for_user',
                       'next_round_subject')
     and pg_get_function_arguments(p.oid) ilike '%subject%';
  if n <> 0 then
    raise exception 'a round function accepts a subject parameter (%)', n;
  end if;

  -- (4) a direct insert naming a NON-PARTICIPANT as subject is refused by the table, as
  -- is a Guess Me round with no subject at all. Defence in depth behind (3).
  select s.source_id into src
    from app.servable_prompt_sources('guess_me', 'icebreaker', array['en-CA', 'fr-CA']) s
   where not exists (select 1 from app.game_rounds r
                      where r.session_id = sess and r.source_id = s.source_id)
   limit 1;
  begin
    insert into app.game_rounds (session_id, round_index, source_id, source_version, subject_user_id)
    values (sess, 50, src, 1, c);
    raise exception 'a non-participant was recorded as a round''s subject';
  exception when check_violation then null;
  end;
  begin
    insert into app.game_rounds (session_id, round_index, source_id, source_version)
    values (sess, 51, src, 1);
    raise exception 'a Guess Me round was recorded with no subject';
  exception when check_violation then null;
  end;

  -- (5) no client role holds any privilege on the round table or the new functions.
  if has_table_privilege('authenticated', 'app.game_rounds', 'insert')
     or has_table_privilege('authenticated', 'app.game_rounds', 'update')
     or has_function_privilege('authenticated', 'app.round_role_for_user(uuid, integer, uuid)', 'execute')
     or has_function_privilege('authenticated', 'app.next_round_subject(uuid)', 'execute')
     or has_function_privilege('anon', 'app.round_role_for_user(uuid, integer, uuid)', 'execute') then
    raise exception 'a client role can write a round or call a subject function directly';
  end if;

  raise notice 'PASS: the subject cannot be nominated, reassigned, cleared or re-rolled by any caller';
end;
$$;

-- ================================================================ C. THE ROLE DECIDES WHAT
-- A KEY MEANS, and privacy before reveal is unchanged.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  sess uuid := (select v from fx where k = 'gm');
  subj uuid; pred uuid; rev record; sub record;
begin
  select subject_user_id into subj from app.game_rounds
   where session_id = sess and round_index = 0;
  pred := case when subj = a then b else a end;

  -- The PREDICTOR commits first. Nothing about the subject is readable by them...
  select * into sub from app.submit_answer(sess, 0, pred, 'first');
  if sub.revealed then raise exception 'one answer produced a reveal'; end if;
  select * into rev from app.round_reveal(sess, 0, pred);
  if rev.revealed or rev.other_option_key is not null then
    raise exception 'the predictor could read the subject before the reveal';
  end if;
  -- ...and the SUBJECT cannot read the prediction that already exists.
  select * into rev from app.round_reveal(sess, 0, subj);
  if rev.revealed or rev.other_option_key is not null or rev.own_option_key is not null then
    raise exception 'the subject could read a prediction, or an answer they have not given (%)', rev;
  end if;

  -- IDEMPOTENT retry; a DIFFERENT prediction after commit is refused.
  perform app.submit_answer(sess, 0, pred, 'first');
  begin
    perform app.submit_answer(sess, 0, pred, 'second');
    raise exception 'a committed prediction was changed';
  exception when invalid_parameter_value then null;
  end;

  -- The subject answers truthfully with a DIFFERENT option: an INACCURATE guess.
  select * into sub from app.submit_answer(sess, 0, subj, 'second');
  if not sub.revealed then raise exception 'both answered and no reveal'; end if;

  select * into rev from app.round_reveal(sess, 0, pred);
  if not rev.revealed or rev.own_option_key <> 'first' or rev.other_option_key <> 'second' then
    raise exception 'the predictor''s reveal is wrong (%)', rev;
  end if;
  select * into rev from app.round_reveal(sess, 0, subj);
  if not rev.revealed or rev.own_option_key <> 'second' or rev.other_option_key <> 'first' then
    raise exception 'the subject''s reveal is wrong (%)', rev;
  end if;

  -- The outcome, read with the roles: prediction key vs the subject's truthful key.
  if (select p.option_key from app.game_answer_provenance p
       where p.session_id = sess and p.round_index = 0 and p.provenance = 'prediction')
     = (select p.option_key from app.game_answer_provenance p
         where p.session_id = sess and p.round_index = 0 and p.provenance = 'own_answer') then
    raise exception 'an inaccurate guess read as accurate';
  end if;

  -- And the role is still what it was, after answers and after reveal.
  if app.round_role_for_user(sess, 0, subj) <> 'subject'
     or app.round_role_for_user(sess, 0, pred) <> 'predictor' then
    raise exception 'answering or revealing changed a role';
  end if;

  raise notice 'PASS: neither role can read the other before the reveal; a prediction locks on commit; an inaccurate guess is two keys and no verdict';
end;
$$;

-- ================================================================ D. ALTERNATION — the
-- role reverses on the next round, and reversing it does not change the semantics.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  sess uuid := (select v from fx where k = 'gm');
  r record; prev uuid; subj uuid; pred uuid; i integer; n_a integer; n_b integer;
begin
  select subject_user_id into prev from app.game_rounds
   where session_id = sess and round_index = 0;

  for i in 1..5 loop
    -- Constructed by a DIFFERENT actor each time: who asks must not matter.
    select * into r from app.construct_game_round(sess, case when i % 2 = 0 then a else b end);
    select subject_user_id into subj from app.game_rounds
     where session_id = sess and round_index = r.round_index;
    if subj is null or subj = prev then
      raise exception 'round % did not alternate the subject', r.round_index;
    end if;
    pred := case when subj = a then b else a end;

    -- Round 1 is an ACCURATE guess with the roles reversed from round 0: the predictor
    -- chooses the subject's own option. Same arithmetic, other person.
    perform app.submit_answer(sess, r.round_index, subj, 'second');
    perform app.submit_answer(sess, r.round_index, pred, 'second');
    if (select count(distinct p.option_key) from app.game_answer_provenance p
         where p.session_id = sess and p.round_index = r.round_index) <> 1 then
      raise exception 'an accurate guess did not read as accurate on round %', r.round_index;
    end if;
    prev := subj;
  end loop;

  -- FAIR across the session: six rounds, three each.
  select count(*) filter (where subject_user_id = a),
         count(*) filter (where subject_user_id = b)
    into n_a, n_b
    from app.game_rounds where session_id = sess;
  if n_a <> 3 or n_b <> 3 then
    raise exception 'six rounds were not split three and three (% / %)', n_a, n_b;
  end if;

  raise notice 'PASS: the subject alternates every round whoever constructs it, six rounds split three and three, and accuracy reads the same with the roles reversed';
end;
$$;

-- ================================================================ E. THE FIRST SUBJECT is
-- a function of the session, not of who invited or whose id sorts lower.
do $$
declare
  lo uuid := (select v from fx where k = 'lo'); hi uuid := (select v from fx where k = 'hi');
  pc record; s uuid; i integer; n_lo integer := 0; n_hi integer := 0; first uuid;
begin
  select * into pc from policy.pair_ceiling('CA-ON', 'CA-ON');
  for i in 1..40 loop
    insert into app.game_sessions
      (game_type, user_lo, user_hi, intensity_level, reachable_ceiling,
       policy_a_id, policy_a_version, policy_b_id, policy_b_version, status, completed_at)
    values ('guess_me', lo, hi, 'icebreaker', 'icebreaker',
            pc.policy_a_id, pc.policy_a_version, pc.policy_b_id, pc.policy_b_version,
            'complete', now())
    returning id into s;
    first := app.next_round_subject(s);
    -- Deterministic: asking again gives the same answer.
    if app.next_round_subject(s) <> first then
      raise exception 'the first subject of a session is not deterministic';
    end if;
    if first = lo then n_lo := n_lo + 1; else n_hi := n_hi + 1; end if;
  end loop;

  -- Not a statistical test of the hash — only that NEITHER participant is systematically
  -- first. 40 sessions all landing on one side has probability 2^-39.
  if n_lo = 0 or n_hi = 0 then
    raise exception 'the first subject is always the same side of the pair (% / %)', n_lo, n_hi;
  end if;

  raise notice 'PASS: the first subject is deterministic per session and is not always the same side of the pair (% lo / % hi of 40)', n_lo, n_hi;
end;
$$;

-- ================================================================ F. SYMMETRIC GAMES HAVE
-- NO SUBJECT — the paired control for A and for G.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  gm uuid := (select v from fx where k = 'gm');
  sess uuid; r record; src uuid;
begin
  -- One active session per pair at a time: close the Guess Me one first.
  perform app.complete_game_session(gm, a);

  sess := pg_temp.start_session('would_you_rather');
  insert into fx (k, v) values ('wyr', sess);
  select * into r from app.construct_game_round(sess, a);

  if (select subject_user_id from app.game_rounds
       where session_id = sess and round_index = 0) is not null then
    raise exception 'a Would You Rather round was given a subject';
  end if;
  if app.round_role_for_user(sess, 0, a) is not null
     or app.round_role_for_user(sess, 0, b) is not null then
    raise exception 'a role was reported for a game with no subject model';
  end if;
  if app.next_round_subject(sess) is not null then
    raise exception 'a next subject was computed for a game with no subject model';
  end if;

  -- And the table refuses one, should anything ever try.
  select s.source_id into src
    from app.servable_prompt_sources('would_you_rather', 'icebreaker', array['en-CA', 'fr-CA']) s
   where not exists (select 1 from app.game_rounds x
                      where x.session_id = sess and x.source_id = s.source_id)
   limit 1;
  begin
    insert into app.game_rounds (session_id, round_index, source_id, source_version, subject_user_id)
    values (sess, 50, src, 1, a);
    raise exception 'a subject was recorded on a symmetric game''s round';
  exception when check_violation then null;
  end;

  perform app.submit_answer(sess, 0, a, 'early');
  perform app.submit_answer(sess, 0, b, 'late');

  -- Every game declares its model; an undeclared one cannot build a round at all.
  if (select count(*) from app.game_round_models)
     <> (select count(*) from unnest(enum_range(null::app.game_type))) then
    raise exception 'a game type has no declared round model';
  end if;
  if (select count(*) from app.game_round_models where has_subject) <> 1
     or not (select has_subject from app.game_round_models where game_type = 'guess_me') then
    raise exception 'the subject model is declared for something other than exactly guess_me';
  end if;

  raise notice 'PASS: a symmetric game''s round has no subject and no role, the table refuses one, and every game type declares its round model';
end;
$$;

-- ================================================================ G. EVIDENCE PROVENANCE —
-- a prediction is never the predictor's own preference.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  gm uuid := (select v from fx where k = 'gm'); wyr uuid := (select v from fx where k = 'wyr');
  n integer; n_pred integer; n_own integer; unexpected text;
begin
  -- (1) NEGATIVE: across six Guess Me rounds, no predictor answer is `own_answer`.
  select count(*) into n
    from app.game_answer_provenance p
    join app.game_rounds r on r.session_id = p.session_id and r.round_index = p.round_index
   where p.session_id = gm
     and p.user_id <> r.subject_user_id
     and p.provenance = 'own_answer';
  if n <> 0 then
    raise exception '% predictions are classified as the predictor''s own answer', n;
  end if;

  -- (2) PAIRED POSITIVE: every SUBJECT answer in those same rounds IS `own_answer`, and
  -- there are exactly six of each — so the classifier is not simply saying "prediction".
  select count(*) filter (where p.provenance = 'prediction'),
         count(*) filter (where p.provenance = 'own_answer')
    into n_pred, n_own
    from app.game_answer_provenance p where p.session_id = gm;
  if n_pred <> 6 or n_own <> 6 then
    raise exception 'six Guess Me rounds are not six predictions and six own answers (% / %)',
      n_pred, n_own;
  end if;
  select count(*) into n
    from app.game_answer_provenance p
    join app.game_rounds r on r.session_id = p.session_id and r.round_index = p.round_index
   where p.session_id = gm and p.user_id = r.subject_user_id and p.provenance <> 'own_answer';
  if n <> 0 then
    raise exception 'a subject''s truthful answer was not classified as their own';
  end if;

  -- (3) PAIRED POSITIVE, the other way: in a symmetric game BOTH answers are the
  -- participants' own, so the classifier is not simply saying "one of each" either.
  select count(*) filter (where p.provenance = 'own_answer'),
         count(*) filter (where p.provenance = 'prediction')
    into n_own, n_pred
    from app.game_answer_provenance p where p.session_id = wyr;
  if n_own <> 2 or n_pred <> 0 then
    raise exception 'a symmetric round is not two own answers (% own / % prediction)',
      n_own, n_pred;
  end if;

  -- (4) each participant was the predictor in three rounds: three of EACH person's six
  -- Guess Me keys are not their preference. A reader that took app.game_answers at face
  -- value would have counted all six.
  select count(*) into n from app.game_answer_provenance p
   where p.session_id = gm and p.user_id = a and p.provenance = 'own_answer';
  if n <> 3 then
    raise exception 'participant a has % own answers in six alternating rounds, expected 3', n;
  end if;
  if (select count(*) from app.game_answers where session_id = gm and user_id = a) <> 6 then
    raise exception 'POSITIVE CONTROL FAILED: participant a did not answer six rounds';
  end if;

  -- (5) NOTHING reads an answer key except the functions that are meant to. A new
  -- function touching `option_key` on `game_answers` fails here until it is examined for
  -- provenance and added deliberately — that is how a guess is kept from "accidentally"
  -- becoming a preference.
  select string_agg(p.proname, ', ' order by p.proname) into unexpected
    from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
   where ns.nspname in ('app', 'policy', 'public')
     and p.prokind = 'f'
     and p.prosrc ilike '%game_answers%'
     and p.prosrc ilike '%option_key%'
     and p.proname not in ('submit_answer', 'round_reveal', 'enforce_answer_option_exists');
  if unexpected is not null then
    raise exception 'a function reads answer keys without a provenance review: %', unexpected;
  end if;
  -- ...and the allowlist is not vacuous: the three named functions really do match.
  select count(*) into n
    from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
   where ns.nspname = 'app'
     and p.prosrc ilike '%game_answers%' and p.prosrc ilike '%option_key%'
     and p.proname in ('submit_answer', 'round_reveal');
  if n <> 2 then
    raise exception 'POSITIVE CONTROL FAILED: the answer-key scan matches nothing (%)', n;
  end if;

  -- (6) PROVENANCE ONLY. No rule, no band, and the gate is still closed — with answers
  -- on a `communication`-relevant prompt actually present, so `unavailable` is a decision
  -- and not an empty table.
  if exists (select 1 from app.chemistry_rules)
     or exists (select 1 from app.chemistry_dimension_bands) then
    raise exception 'a scoring rule or band exists; D-M4-12 is open and 0031 must add none';
  end if;
  select count(*) into n
    from app.chemistry_presentation(least(a, b), greatest(a, b)) cp
   where cp.presentation <> 'unavailable';
  if n <> 0 then
    raise exception '% dimensions render something with no approved rule', n;
  end if;

  -- (7) the view is the domain layer's. No client role can read it.
  if has_table_privilege('authenticated', 'app.game_answer_provenance', 'select')
     or has_table_privilege('anon', 'app.game_answer_provenance', 'select') then
    raise exception 'a client role can read answer provenance';
  end if;

  raise notice 'PASS: no prediction is ever classified as the predictor''s own answer; subject answers and symmetric answers are; no function reads answer keys unexamined; D-M4-12 is still open and every dimension is still unavailable';
end;
$$;

-- ================================================================ H. FULL OPTION PARITY
-- STILL BINDS GUESS ME — 0030's exception is not available to it.
do $$
declare s uuid; n integer;
begin
  if (select option_budget from app.game_char_budgets where game_type = 'guess_me') is null then
    raise exception 'guess_me has lost its option budget; its options are text and need parity';
  end if;

  insert into app.prompt_sources
    (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
  values ('guess_me', 'icebreaker', 'binary', 'general', 'approved', now(), 'test')
  returning id into s;
  insert into app.prompt_option_slots (source_id, slot_index, option_key)
  values (s, 0, 'first'), (s, 1, 'second');
  insert into app.prompt_renderings
    (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
  values (s, 1, 'en-CA', 'Half translated?', 'reviewed', 'test', now()),
         (s, 1, 'fr-CA', 'À moitié traduit ?', 'reviewed', 'test', now());
  -- The prompt is in both locales; ONE fr-CA option label is missing.
  insert into app.prompt_option_renderings
    (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
  values (s, 1, 0, 'en-CA', 'Coffee', 'reviewed', 'test', now()),
         (s, 1, 1, 'en-CA', 'Tea',    'reviewed', 'test', now()),
         (s, 1, 0, 'fr-CA', 'Café',   'reviewed', 'test', now());

  select count(*) into n
    from app.servable_prompt_sources('guess_me', 'icebreaker', array['en-CA', 'fr-CA']) sp
   where sp.source_id = s;
  if n <> 0 then
    raise exception 'a Guess Me prompt with an untranslated option was servable to a mixed pair';
  end if;

  -- PAIRED POSITIVE CONTROLS: servable to en-CA alone now, and to the mixed pair once
  -- the one missing label exists. No fallback in between.
  select count(*) into n
    from app.servable_prompt_sources('guess_me', 'icebreaker', array['en-CA']) sp
   where sp.source_id = s;
  if n <> 1 then
    raise exception 'the positive control failed: unservable even to en-CA (%)', n;
  end if;
  insert into app.prompt_option_renderings
    (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
  values (s, 1, 1, 'fr-CA', 'Thé', 'reviewed', 'test', now());
  select count(*) into n
    from app.servable_prompt_sources('guess_me', 'icebreaker', array['en-CA', 'fr-CA']) sp
   where sp.source_id = s;
  if n <> 1 then
    raise exception 'still unservable after the missing option label exists';
  end if;

  raise notice 'PASS: Guess Me keeps full option-label parity — one missing fr-CA option blocks the mixed pair, not the en-CA pair, and clears when it exists';
end;
$$;

-- ================================================================ I. `is_correct_for` IS
-- GONE, and nothing depended on it.
do $$
declare n integer;
begin
  select count(*) into n
    from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
   where ns.nspname in ('app', 'policy', 'public', 'audit')
     and p.prosrc ilike '%is_correct_for%';
  if n <> 0 then
    raise exception '% functions still mention is_correct_for', n;
  end if;

  if exists (select 1 from information_schema.columns
              where table_schema = 'app' and table_name = 'prompt_option_slots'
                and column_name = 'is_correct_for') then
    raise exception 'prompt_option_slots.is_correct_for still exists';
  end if;

  -- POSITIVE CONTROL: the column scan can see this table at all.
  if not exists (select 1 from information_schema.columns
                  where table_schema = 'app' and table_name = 'prompt_option_slots'
                    and column_name = 'option_key') then
    raise exception 'POSITIVE CONTROL FAILED: the column scan cannot see prompt_option_slots';
  end if;

  raise notice 'PASS: prompt_option_slots.is_correct_for is removed and no function references it';
end;
$$;

rollback;
