-- 180_round_construction.sql
-- M7. Authoritative round construction, idempotent answer submission, and the reveal
-- privacy invariant (rules 6, 24, 29, 35, 42).
--
-- The invariant the whole suite is built around:
--
--     A PARTICIPANT'S ANSWER IS NOT READABLE BY THE OTHER UNTIL THE SERVER SAYS SO
--
-- and the harder half of it: **the client must not be able to infer the other answer from
-- response SHAPE, from an alternate endpoint, or from prematurely readable database
-- state.** §F tests all three, because "we don't return it" is not the same claim as
-- "it cannot be obtained".
--
-- Paired throughout (rule 74): the positive control runs first, and each negative removes
-- exactly one prerequisite from a configuration already proven to work.

\set ON_ERROR_STOP on

begin;

create temporary table fx (k text primary key, v uuid);
create temporary table fxn (k text primary key, v integer);

-- ---------------------------------------------------------------- a pair and a catalogue
do $$
declare
  v_ver uuid; a uuid := gen_random_uuid(); b uuid := gen_random_uuid();
  lo uuid; hi uuid; sess uuid; pc record; s uuid; i integer;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'chemistry');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted');

  insert into auth.users (id) values (a), (b);
  -- A MIXED-LOCALE pair: en-CA and fr-CA. The harder case is the default here on purpose.
  -- Age eligible, because 0027 re-checks it at every construction: an account that is not
  -- eligible is inert and cannot play (rule 14). Left at the `unknown` default, this
  -- fixture would be testing round construction for a pair that may not play at all.
  insert into app.users (id, jurisdiction_code, locale, comfort_ceiling,
                         age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version)
  values (a, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (b, 'CA-ON', 'fr-CA', 'flirty', 'eligible', now(), v_ver, 1);

  lo := least(a, b); hi := greatest(a, b);
  select * into pc from policy.pair_ceiling('CA-ON', 'CA-ON');

  insert into app.game_sessions
    (game_type, user_lo, user_hi, intensity_level, reachable_ceiling,
     policy_a_id, policy_a_version, policy_b_id, policy_b_version)
  values ('would_you_rather', lo, hi, 'icebreaker', pc.effective_ceiling,
          pc.policy_a_id, pc.policy_a_version, pc.policy_b_id, pc.policy_b_version)
  returning id into sess;

  -- 0027 added readiness as a construction precondition, so this fixture confirms it for
  -- both participants through the domain function rather than writing the columns. The
  -- readiness gate itself is tested in 190, where it belongs; here it is a prerequisite,
  -- and satisfying it through the real function means this suite would notice if the
  -- function stopped satisfying it.
  perform app.set_session_ready(sess, lo);
  perform app.set_session_ready(sess, hi);

  -- lo/hi are ordered by UUID, so which of them is the English speaker is random.
  -- The locale-specific checks name the user by LOCALE, never by lo/hi: an earlier
  -- version used `lo` as "the English user" and failed about half the time.
  insert into fx (k, v) values ('lo', lo), ('hi', hi), ('session', sess),
                               ('en_user', a), ('fr_user', b);

  -- Three fully parity-complete prompts, in both locales.
  for i in 1..3 loop
    insert into app.prompt_sources
      (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
    values ('would_you_rather', 'icebreaker', 'binary', 'general', 'approved', now(), 'test')
    returning id into s;
    insert into app.prompt_option_slots (source_id, slot_index, option_key)
    values (s, 0, 'early'), (s, 1, 'late');
    insert into app.prompt_renderings
      (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
    values (s, 1, 'en-CA', 'Prompt ' || i || ' in English?', 'reviewed', 'test', now()),
           (s, 1, 'fr-CA', 'Prompt ' || i || ' en français?', 'reviewed', 'test', now());
    insert into app.prompt_option_renderings
      (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
    values (s, 1, 0, 'en-CA', 'Early riser', 'reviewed', 'test', now()),
           (s, 1, 1, 'en-CA', 'Night owl',   'reviewed', 'test', now()),
           (s, 1, 0, 'fr-CA', 'Lève-tôt',    'reviewed', 'test', now()),
           (s, 1, 1, 'fr-CA', 'Couche-tard', 'reviewed', 'test', now());
    insert into app.prompt_dimension_relevance (source_id, dimension_code, weight)
    values (s, 'humour', 'high'), (s, 'alignment', 'high');
    insert into fx (k, v) values ('p' || i, s);
  end loop;
end;
$$;

-- ================================================================ A. POSITIVE CONTROL —
-- the server constructs a round, records it, and both participants get the SAME source in
-- their OWN locale
do $$
declare
  lo uuid := (select v from fx where k = 'lo'); hi uuid := (select v from fx where k = 'hi');
  sess uuid := (select v from fx where k = 'session');
  r record; en record; fr record; v_lo_locale text; v_hi_locale text;
begin
  select * into r from app.construct_game_round(sess, lo);
  if r.round_index <> 0 or r.source_id is null then
    raise exception 'POSITIVE CONTROL FAILED: no round was constructed (%)', r;
  end if;

  -- Recorded before anyone can read a rendering: the row exists already.
  if not exists (select 1 from app.game_rounds
                  where session_id = sess and round_index = 0
                    and source_id = r.source_id and source_version = r.source_version) then
    raise exception 'the selected prompt was not recorded before it could be served';
  end if;

  insert into fxn (k, v) values ('round0', r.round_index);
  insert into fx (k, v) values ('round0_source', r.source_id);

  select * into en from app.round_prompt_for_user(sess, 0, lo);
  select * into fr from app.round_prompt_for_user(sess, 0, hi);

  select locale into v_lo_locale from app.users where id = lo;
  select locale into v_hi_locale from app.users where id = hi;

  if en.source_id <> fr.source_id or en.source_version <> fr.source_version then
    raise exception
      'the two participants were served DIFFERENT prompts (% v %). Prompt parity is the '
      'one thing the source/rendering split exists to guarantee (FDD A2.1).',
      en.source_id, fr.source_id;
  end if;

  if en.locale <> v_lo_locale or fr.locale <> v_hi_locale then
    raise exception 'a participant was served the wrong locale (% / %)', en.locale, fr.locale;
  end if;

  if en.prompt_text = fr.prompt_text then
    raise exception 'both participants got identical text in a mixed en-CA / fr-CA session';
  end if;

  if jsonb_array_length(en.options) <> 2 or jsonb_array_length(fr.options) <> 2 then
    raise exception 'an option label was missing from a rendering';
  end if;

  -- The option KEYS are shared; only the labels differ. This is what lets scoring compare
  -- answers across locales (D-M4-15).
  if (select jsonb_agg(o ->> 'option_key' order by o ->> 'option_key') from jsonb_array_elements(en.options) o)
     is distinct from
     (select jsonb_agg(o ->> 'option_key' order by o ->> 'option_key') from jsonb_array_elements(fr.options) o) then
    raise exception 'the two renderings expose different option keys';
  end if;

  raise notice 'PASS: POSITIVE CONTROL — one round, one source/version recorded first, each participant in their own locale with shared option keys';
end;
$$;

-- ================================================================ B. the client cannot
-- choose its own prompt, and cannot write game state
do $$
declare v_args text;
begin
  -- There is no prompt parameter. "The client must not choose its own prompt" is a
  -- property of the signature, not a validation that can be forgotten.
  select pg_get_function_arguments(p.oid) into v_args
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'app' and p.proname = 'construct_game_round';

  if v_args ~* 'source|prompt' then
    raise exception 'app.construct_game_round takes a caller-supplied prompt: %', v_args;
  end if;

  -- Likewise submit_answer takes no score, relevance, dimension, presentation or reveal.
  select pg_get_function_arguments(p.oid) into v_args
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'app' and p.proname = 'submit_answer';

  if v_args ~* 'score|relevance|dimension|presentation|reveal|weight' then
    raise exception 'app.submit_answer accepts a client-supplied scoring value: %', v_args;
  end if;

  if has_function_privilege('authenticated', 'app.construct_game_round(uuid,uuid)', 'execute')
     or has_function_privilege('authenticated', 'app.submit_answer(uuid,integer,uuid,text)', 'execute')
     or has_function_privilege('authenticated', 'app.round_reveal(uuid,integer,uuid)', 'execute') then
    raise exception 'a client role can call the round domain functions directly';
  end if;

  raise notice 'PASS: no prompt, score or relevance parameter exists, and no client role can call the domain functions';
end;
$$;

-- ================================================================ C. construction
-- negatives, each one prerequisite removed from the working state
do $$
declare
  lo uuid := (select v from fx where k = 'lo'); hi uuid := (select v from fx where k = 'hi');
  sess uuid := (select v from fx where k = 'session');
  stranger uuid := gen_random_uuid();
  v_blocked boolean; r record;
begin
  -- C1. a non-participant. The refusal must be indistinguishable from "no such session".
  v_blocked := false;
  begin perform app.construct_game_round(sess, stranger);
  exception when no_data_found then v_blocked := true; end;
  if not v_blocked then raise exception 'a non-participant constructed a round'; end if;

  -- C2. a round is still open — round 0 is unanswered.
  v_blocked := false;
  begin perform app.construct_game_round(sess, lo);
  exception when invalid_parameter_value then v_blocked := true; end;
  if not v_blocked then
    raise exception 'a second round was constructed while the first was unanswered';
  end if;

  -- Close round 0 so construction is possible again, and prove it: the blocks above were
  -- about state, not about a permanently broken function.
  perform app.submit_answer(sess, 0, lo, 'early');
  perform app.submit_answer(sess, 0, hi, 'late');
  select * into r from app.construct_game_round(sess, hi);
  if r.round_index <> 1 then raise exception 'the next round index is %, expected 1', r.round_index; end if;

  -- C3. duplication: round 1 must not repeat round 0's prompt.
  if r.source_id = (select v from fx where k = 'round0_source') then
    raise exception 'round 1 served the same prompt as round 0';
  end if;

  -- C4. the ceiling is re-checked at construction. Drop a comfort ceiling below the
  -- session's level and construction must refuse — not serve, not downgrade silently.
  perform app.submit_answer(sess, 1, lo, 'early');
  perform app.submit_answer(sess, 1, hi, 'early');
  update app.game_sessions set intensity_level = 'flirty' where id = sess;
  update app.users set comfort_ceiling = 'icebreaker' where id = lo;

  v_blocked := false;
  begin perform app.construct_game_round(sess, lo);
  exception when insufficient_privilege then v_blocked := true; end;
  if not v_blocked then
    raise exception
      'a round was constructed above the reachable ceiling after a comfort change. The '
      'ceiling is re-checked at every construction (rule 15).';
  end if;

  update app.users set comfort_ceiling = 'flirty' where id = lo;
  update app.game_sessions set intensity_level = 'icebreaker' where id = sess;

  -- C5. an inactive session.
  update app.game_sessions set status = 'abandoned' where id = sess;
  v_blocked := false;
  begin perform app.construct_game_round(sess, lo);
  exception when invalid_parameter_value then v_blocked := true; end;
  if not v_blocked then raise exception 'a round was constructed in an abandoned session'; end if;
  update app.game_sessions set status = 'active' where id = sess;

  raise notice 'PASS: construction refuses a non-participant, an open round, a repeat prompt, a dropped ceiling and an inactive session';
end;
$$;

-- ================================================================ D. mixed-locale parity
-- blocks selection, while English-only play continues
do $$
declare
  lo uuid := (select v from fx where k = 'lo'); hi uuid := (select v from fx where k = 'hi');
  sess uuid := (select v from fx where k = 'session');
  mixed text[] := app.session_required_locales(lo, hi);
  en_only text[] := app.session_required_locales(
                      (select v from fx where k = 'en_user'),
                      (select v from fx where k = 'en_user'));
  spare uuid;
  v_blocked boolean := false; n integer; r record;
begin
  -- Which prompts remain unused is decided by the server's own random selection, so this
  -- asks the session rather than assuming. An earlier version hard-coded "the third
  -- prompt" and passed or failed depending on which two rounds 0 and 1 happened to draw.
  -- The inner alias is `gr`, not `r`: `r` is a declared record variable here, and the
  -- collision made PL/pgSQL resolve the column reference against the variable instead.
  select s.id into spare
    from app.prompt_sources s
   where s.game_type = 'would_you_rather'
     and not exists (select 1 from app.game_rounds gr
                      where gr.session_id = sess and gr.source_id = s.id)
   limit 1;

  if spare is null then
    raise exception 'no unused prompt remains, so this check would prove nothing';
  end if;

  -- Un-review fr-CA on EVERY prompt still available to this session. Leaving one reviewed
  -- would let construction succeed from it and the negative would silently pass.
  update app.prompt_renderings set status = 'in_review'
   where locale = 'fr-CA'
     and source_id in (
       select s.id from app.prompt_sources s
        where not exists (select 1 from app.game_rounds gr
                           where gr.session_id = sess and gr.source_id = s.id)
     );

  -- NEGATIVE: the mixed session can no longer build a round at all — no fallback to
  -- en-CA for the French participant, no serving a half-translated prompt.
  begin perform app.construct_game_round(sess, lo);
  exception when no_data_found then v_blocked := true; end;
  if not v_blocked then
    raise exception
      'a round was constructed for a mixed-locale session from a prompt with no reviewed '
      'fr-CA rendering. There is no locale fallback mid-round (rule 35).';
  end if;

  -- POSITIVE: the same prompt is still selectable for an English-only session (D-M4-19).
  select count(*) into n
    from app.servable_prompt_sources('would_you_rather', 'icebreaker', en_only)
   where source_id = spare;
  if n <> 1 then
    raise exception
      'the prompt with a pending fr-CA rendering is not servable to an English-only '
      'session (% rows); French reviewer throughput must not block English play', n;
  end if;

  -- Restore and prove the mixed session recovers — the block was parity, not breakage.
  update app.prompt_renderings set status = 'reviewed',
         reviewed_by = 'test', reviewed_at = now()
   where locale = 'fr-CA' and status = 'in_review';
  select * into r from app.construct_game_round(sess, lo);
  if r.source_id is null then raise exception 'the mixed session did not recover after review'; end if;

  raise notice 'PASS: a pending fr-CA rendering blocks the MIXED session and not the English-only one, and the block lifts on review';
end;
$$;

-- ================================================================ E. answer submission:
-- authoritative, idempotent, locked
do $$
declare
  lo uuid := (select v from fx where k = 'lo'); hi uuid := (select v from fx where k = 'hi');
  sess uuid := (select v from fx where k = 'session');
  stranger uuid := gen_random_uuid();
  r record; v_blocked boolean; n integer;
begin
  -- Round 2 is open from §D.
  select * into r from app.submit_answer(sess, 2, lo, 'early');
  if not r.accepted or r.revealed then
    raise exception 'first answer: accepted=% revealed=% (revealed must be false)', r.accepted, r.revealed;
  end if;

  -- IDEMPOTENT: the same key again is accepted and creates no second row.
  select * into r from app.submit_answer(sess, 2, lo, 'early');
  select count(*) into n from app.game_answers
   where session_id = sess and round_index = 2 and user_id = lo;
  if n <> 1 then
    raise exception 'a retry created % answer rows; a retry must not create duplicate evidence', n;
  end if;

  -- LOCKED: a different key is refused, not upserted. Otherwise someone who had seen a
  -- reveal could change their answer afterwards.
  v_blocked := false;
  begin perform app.submit_answer(sess, 2, lo, 'late');
  exception when invalid_parameter_value then v_blocked := true; end;
  if not v_blocked then raise exception 'a committed answer was changed'; end if;

  -- A nonexistent option key.
  v_blocked := false;
  begin perform app.submit_answer(sess, 2, hi, 'not_an_option');
  exception when check_violation then v_blocked := true; end;
  if not v_blocked then raise exception 'an answer named an option that does not exist'; end if;

  -- A non-participant cannot submit, and cannot submit FOR someone.
  v_blocked := false;
  begin perform app.submit_answer(sess, 2, stranger, 'early');
  exception when no_data_found then v_blocked := true; end;
  if not v_blocked then raise exception 'a non-participant submitted an answer'; end if;

  if (select count(*) from app.game_answers where session_id = sess and round_index = 2) <> 1 then
    raise exception 'a refused submission still wrote a row';
  end if;

  raise notice 'PASS: submission is idempotent, an answer locks on commit, and no one submits for another participant';
end;
$$;

-- ================================================================ F. the reveal
-- invariant, including shape, alternate path and raw state
do $$
declare
  lo uuid := (select v from fx where k = 'lo'); hi uuid := (select v from fx where k = 'hi');
  sess uuid := (select v from fx where k = 'session');
  r record; v_before text; v_after text; n integer;
begin
  -- Only `lo` has answered round 2.
  select * into r from app.round_reveal(sess, 2, lo);
  if r.revealed then raise exception 'reveal was granted with one answer committed'; end if;
  if r.own_option_key is null then raise exception 'a participant cannot see their own answer'; end if;
  if r.other_option_key is not null then
    raise exception 'the counterparty answer was released before both answers were committed';
  end if;

  -- F1. SHAPE. The field set must be identical before and after reveal, so the shape is
  -- not itself a disclosure. Compared on the actual returned record rather than on the
  -- function's declared signature: the declaration cannot differ between two calls, so
  -- asserting on it would prove nothing.
  select string_agg(key, ',' order by key) into v_before
    from jsonb_each(to_jsonb(r));

  -- The counterparty answers; now reveal is due.
  perform app.submit_answer(sess, 2, hi, 'late');
  select * into r from app.round_reveal(sess, 2, lo);
  select string_agg(key, ',' order by key) into v_after
    from jsonb_each(to_jsonb(r));

  if v_before is distinct from v_after then
    raise exception
      'the reveal response SHAPE changed on reveal (% -> %). A client must not be able to '
      'infer the other answer from response shape.', v_before, v_after;
  end if;

  if not r.revealed or r.other_option_key is null then
    raise exception 'reveal was not granted with both answers committed (%, %)',
      r.revealed, r.other_option_key;
  end if;

  -- F2. ALTERNATE PATH. The reveal function is the only one that returns a counterparty
  -- answer; no other function in `app` may.
  select count(*) into n
    from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
   where ns.nspname = 'app'
     and p.proname <> 'round_reveal'
     -- Narrowly: a counterparty ANSWER. `counterparty_id` on app.list_matches is a
     -- legitimate field (a match list names who the match is with), and a pattern broad
     -- enough to catch it reports a true thing as a violation, which is how a check
     -- stops being believed.
     and pg_get_function_result(p.oid) ~* 'other_option|other_answer|counterparty_option|counterparty_answer|opponent_option';
  if n <> 0 then
    raise exception '% other function(s) return a counterparty answer field', n;
  end if;

  -- F3. RAW STATE. The reveal gate is worthless if the table is readable underneath it,
  -- so this becomes the authenticated role and tries — rather than reading the policy and
  -- believing it.
  --
  -- The path is closed TWICE, and the test accepts either refusal while recording which
  -- one fired: there is no SELECT grant to `authenticated` on app.game_answers at all
  -- (client reads of game state are not opened yet — rule 73), and behind that an own-row
  -- RLS policy is already in place for the milestone that does open them.
  perform set_config('request.jwt.claim.sub', lo::text, true);
  set local role authenticated;
  begin
    select count(*) into n from app.game_answers where session_id = sess and user_id = hi;
  exception when insufficient_privilege then
    n := -1;   -- refused at the grant layer, before RLS was even consulted
  end;
  reset role;

  if n > 0 then
    raise exception
      'as an authenticated participant, % counterparty answer rows were directly readable.', n;
  end if;

  -- Both layers must be present. A grant added later must still meet an own-row policy.
  if not exists (
    select 1 from pg_policies
     where schemaname = 'app' and tablename = 'game_answers'
       and qual ~ 'current_user_id'
  ) then
    raise exception 'app.game_answers has no own-row RLS policy behind the missing grant';
  end if;

  -- F4. No timestamp for the counterparty — a timestamp discloses who answered first, and
  -- rule 29 forbids a progress indicator while waiting on another player.
  if (select count(*) from jsonb_each(to_jsonb(r)) where key ~* 'time|at$') <> 0 then
    raise exception 'the reveal response carries a timestamp, which leaks answer order';
  end if;

  raise notice 'PASS: no reveal before both answers; identical shape either way; no alternate path; the raw row is unreadable (no grant, own-row policy behind it); no timestamp';
end;
$$;

-- ================================================================ G. a mismatch gets no
-- negative treatment anywhere in the data
do $$
declare
  lo uuid := (select v from fx where k = 'lo');
  sess uuid := (select v from fx where k = 'session');
  r record;
begin
  -- Round 2: `early` against `late` — a genuine mismatch.
  select * into r from app.round_reveal(sess, 2, lo);
  if r.own_option_key = r.other_option_key then
    raise exception 'the fixture no longer produces a mismatch, so this check proves nothing';
  end if;

  -- The reveal reports two option keys and makes no judgement. There is no correctness,
  -- agreement or failure field for a preference game (rule 24).
  if (select count(*) from jsonb_each(to_jsonb(r))
       where key ~* 'correct|wrong|fail|match|agree|score') <> 0 then
    raise exception
      'the reveal response carries a correctness or agreement verdict. Different answers '
      'are CONTENT, not failure: grading disagreement teaches strategic answering and '
      'destroys the chemistry signal (rule 24).';
  end if;

  raise notice 'PASS: a mismatch is reported as two option keys with no verdict, score or failure field';
end;
$$;

rollback;
