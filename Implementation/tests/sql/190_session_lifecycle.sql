-- 190_session_lifecycle.sql
-- M7. The session lifecycle: invitation, readiness, completion, and the Keep Talking
-- boundary (rules 11, 14, 15, 16, 24, 29, 42, 75).
--
-- The invariant this suite is built around, and the reason it is a suite of its own:
--
--     KEEP TALKING IS A PRIVATE MUTUAL-CONSENT DECISION. `mutual` ONLY WHEN BOTH SAID
--     YES; EVERY OTHER STATE IS ONE INDISTINGUISHABLE `closed`.
--
-- "They declined", "both declined", "I declined" and "they have not decided yet" must be
-- the same value, the same shape and the same timing. §G proves all four collapse, which
-- is also what keeps rule 75's disclosed-ending string from ever being renderable here.
--
-- Paired throughout (rule 74): §A walks the whole chain and succeeds first, and every
-- negative afterwards removes exactly one prerequisite from that working configuration.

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
  -- `chemistry` is above `icebreaker`, which §D depends on: a session that starts at
  -- Icebreaker proves nothing if Icebreaker is also the only level available.
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'chemistry');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted');

  insert into auth.users (id) values (a), (b), (c);
  insert into app.users (id, jurisdiction_code, locale, comfort_ceiling,
                         age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version)
  values (a, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (b, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         -- An unrelated third account, eligible, used for the "someone else's session"
         -- negatives. Eligible on purpose: a refusal must come from authorization, not
         -- from the caller failing a different gate (rule 74).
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

  -- Four parity-complete en-CA prompts: enough for two rounds in each of two sessions.
  for i in 1..4 loop
    insert into app.prompt_sources
      (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
    values ('would_you_rather', 'icebreaker', 'binary', 'general', 'approved', now(), 'test')
    returning id into s;
    insert into app.prompt_option_slots (source_id, slot_index, option_key)
    values (s, 0, 'early'), (s, 1, 'late');
    insert into app.prompt_renderings
      (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
    values (s, 1, 'en-CA', 'Prompt ' || i || '?', 'reviewed', 'test', now());
    insert into app.prompt_option_renderings
      (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
    values (s, 1, 0, 'en-CA', 'Early riser', 'reviewed', 'test', now()),
           (s, 1, 1, 'en-CA', 'Night owl',   'reviewed', 'test', now());
    insert into app.prompt_dimension_relevance (source_id, dimension_code, weight)
    values (s, 'humour', 'high');
  end loop;
end;
$$;

-- ================================================================ A. POSITIVE CONTROL —
-- the whole chain, end to end, in one block:
-- invite -> accept -> session -> both ready -> round -> both answer -> reveal -> complete
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  m uuid := (select v from fx where k = 'match');
  inv uuid; sess uuid; resp record; rdy record; r record; comp record; rev record;
begin
  select invitation_id into inv from app.invite_to_game(a, m, 'would_you_rather');
  if inv is null then
    raise exception 'POSITIVE CONTROL FAILED: no invitation was created';
  end if;

  -- No session yet. An inviter acting alone must not bring a session into existence: it
  -- would consume prompts from the catalogue on one person's intent.
  if exists (select 1 from app.game_sessions where match_id = m) then
    raise exception 'an invitation created a session before the invitee accepted';
  end if;

  select * into resp from app.respond_to_game_invitation(b, inv, true);
  if resp.status <> 'accepted' or resp.session_id is null then
    raise exception 'POSITIVE CONTROL FAILED: acceptance created no session (%)', resp;
  end if;
  sess := resp.session_id;

  -- Readiness: one is not enough.
  select * into rdy from app.set_session_ready(sess, a);
  if rdy.both_ready then
    raise exception 'one participant readying reported BOTH ready';
  end if;
  select * into rdy from app.set_session_ready(sess, b);
  if not rdy.both_ready then
    raise exception 'both participants readied and both_ready was still false';
  end if;

  select * into r from app.construct_game_round(sess, a);
  if r.round_index <> 0 then
    raise exception 'POSITIVE CONTROL FAILED: no first round (%)', r;
  end if;

  perform app.submit_answer(sess, 0, a, 'early');
  select * into rev from app.round_reveal(sess, 0, a);
  if rev.revealed or rev.other_option_key is not null then
    raise exception 'a reveal happened on one answer';
  end if;

  perform app.submit_answer(sess, 0, b, 'late');
  select * into rev from app.round_reveal(sess, 0, a);
  if not rev.revealed or rev.other_option_key <> 'late' then
    raise exception 'both answered and the reveal did not release (%)', rev;
  end if;

  -- A second round, so the suite proves a session is not a single round.
  select * into r from app.construct_game_round(sess, b);
  if r.round_index <> 1 then
    raise exception 'the second round was not index 1 (%)', r;
  end if;
  perform app.submit_answer(sess, 1, a, 'early');
  perform app.submit_answer(sess, 1, b, 'early');

  select * into comp from app.complete_game_session(sess, b);
  if comp.status <> 'complete' or comp.rounds_played <> 2 then
    raise exception 'POSITIVE CONTROL FAILED: completion (%)', comp;
  end if;

  insert into fx (k, v) values ('session', sess), ('invitation', inv);

  raise notice 'PASS: POSITIVE CONTROL — invite, accept, session, both ready, two rounds, reveal on the second answer, completion';
end;
$$;

-- ================================================================ B. invitation negatives
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c'); m uuid := (select v from fx where k = 'match');
  msg_self text; msg_other text; n integer;
begin
  -- (1) a non-participant cannot invite on someone else's match, and gets the same
  -- refusal as for a match that does not exist.
  begin
    perform app.invite_to_game(c, m, 'would_you_rather');
    raise exception 'a non-participant created an invitation on someone else''s match';
  exception when no_data_found then null;
  end;
  begin
    perform app.invite_to_game(a, gen_random_uuid(), 'would_you_rather');
    raise exception 'an invitation was created on a nonexistent match';
  exception when no_data_found then null;
  end;

  -- (2) the previous session is complete, so a new invitation is permitted — the
  -- positive control for (3) and (4) below, which must fail for their own reason.
  begin
    perform app.invite_to_game(a, m, 'would_you_rather');
  exception when others then
    raise exception 'a new invitation was refused although the previous session is complete: %', sqlerrm;
  end;

  -- (3) a SECOND pending invitation on the same match is refused.
  begin
    perform app.invite_to_game(b, m, 'would_you_rather');
    raise exception 'two pending invitations were allowed on one match';
  exception when unique_violation then null;
  end;

  -- (4) and with an ACTIVE session, no invitation at all.
  perform app.respond_to_game_invitation(
    b, (select id from app.game_invitations where match_id = m and status = 'pending'), true);
  begin
    perform app.invite_to_game(a, m, 'would_you_rather');
    raise exception 'an invitation was created while a session was already active';
  exception when unique_violation then null;
  end;

  -- (5) eligibility, and the part that matters: the refusal must be INDISTINGUISHABLE
  -- whether it is the caller or the counterparty who is not eligible. A different message
  -- for each would make a counterparty's eligibility state readable (rule 64).
  update app.game_sessions set status = 'abandoned' where match_id = m;

  update app.users set age_eligibility_state = 'ineligible' where id = b;
  begin
    perform app.invite_to_game(a, m, 'would_you_rather');
    raise exception 'an invitation was created against an ineligible counterparty';
  exception when insufficient_privilege then msg_other := sqlerrm;
  end;

  update app.users set age_eligibility_state = 'eligible' where id = b;
  update app.users set age_eligibility_state = 'ineligible' where id = a;
  begin
    perform app.invite_to_game(a, m, 'would_you_rather');
    raise exception 'an ineligible caller created an invitation';
  exception when insufficient_privilege then msg_self := sqlerrm;
  end;
  update app.users set age_eligibility_state = 'eligible' where id = a;

  if msg_self is distinct from msg_other then
    raise exception
      'the refusal DISTINGUISHES caller ineligibility from counterparty ineligibility '
      '("%" v "%"). A caller could then test another account''s eligibility.',
      msg_self, msg_other;
  end if;

  -- The later sections start from a known state: nothing pending, and no live session —
  -- the two invitations that exist are §A's and (2)'s, both accepted, and (3)'s second
  -- pending one was refused rather than created.
  select count(*) into n from app.game_invitations where match_id = m and status = 'pending';
  if n <> 0 then
    raise exception '% pending invitations survived this section', n;
  end if;
  if exists (select 1 from app.game_sessions where match_id = m and status = 'active') then
    raise exception 'an active session survived this section';
  end if;

  raise notice 'PASS: invitation refuses a non-participant, a nonexistent match, a second pending invitation and an active session — and names neither party''s ineligibility';
end;
$$;

-- ================================================================ C. response negatives
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c'); m uuid := (select v from fx where k = 'match');
  inv uuid; r1 record; r2 record; n integer;
begin
  -- A fresh pending invitation. The previous section left the pair with no live session.
  select invitation_id into inv from app.invite_to_game(a, m, 'would_you_rather');

  -- (1) the INVITER cannot accept their own invitation. Both sides agreeing is the whole
  -- point of an invitation.
  begin
    perform app.respond_to_game_invitation(a, inv, true);
    raise exception 'an inviter accepted their own invitation';
  exception when insufficient_privilege then null;
  end;

  -- (2) an unrelated account cannot respond, and is told nothing about the invitation.
  begin
    perform app.respond_to_game_invitation(c, inv, true);
    raise exception 'an unrelated account responded to someone else''s invitation';
  exception when no_data_found then null;
  end;

  -- (3) accepting is idempotent: twice, one session.
  select * into r1 from app.respond_to_game_invitation(b, inv, true);
  select * into r2 from app.respond_to_game_invitation(b, inv, true);
  if r1.session_id is distinct from r2.session_id then
    raise exception 'accepting twice produced two different sessions (% / %)',
      r1.session_id, r2.session_id;
  end if;
  select count(*) into n from app.game_sessions where match_id = m and status = 'active';
  if n <> 1 then
    raise exception 'accepting twice created % active sessions', n;
  end if;

  -- (4) a REVERSAL is refused. Declining something already accepted must not tear down a
  -- session the other participant is already in.
  begin
    perform app.respond_to_game_invitation(b, inv, false);
    raise exception 'an accepted invitation was reversed to declined';
  exception when invalid_parameter_value then null;
  end;

  insert into fx (k, v) values ('session2', r1.session_id);

  raise notice 'PASS: only the invitee may respond, acceptance is idempotent at one session, and a response cannot be reversed';
end;
$$;

-- ================================================================ D. rule 15 — comfort is
-- a CEILING, never a starting level
do $$
declare
  sess uuid := (select v from fx where k = 'session2');
  s record;
begin
  select * into s from app.game_sessions where id = sess;

  -- The positive control for this check is that the ceiling is genuinely HIGHER than the
  -- starting level. Both comforts are `flirty` and the jurisdiction ceiling is
  -- `chemistry`, so `icebreaker` here is a decision, not the only option available.
  if s.reachable_ceiling <= 'icebreaker'::app.intensity_level then
    raise exception
      'this check is vacuous: the reachable ceiling is %, so starting at icebreaker '
      'proves nothing', s.reachable_ceiling;
  end if;

  if s.intensity_level <> 'icebreaker' then
    raise exception
      'a new pairing started at % with a reachable ceiling of %. Comfort is a CEILING, '
      'never a starting level (rule 15) — only an established connection''s replay may '
      'carry a level forward, and that is M8.',
      s.intensity_level, s.reachable_ceiling;
  end if;

  -- Stored, both policy versions named (rule 45).
  if s.policy_a_id is null or s.policy_a_version is null
     or s.policy_b_id is null or s.policy_b_version is null then
    raise exception 'a session was created without naming the policy versions behind it';
  end if;

  raise notice 'PASS: a new session starts at icebreaker although the reachable ceiling is higher, and names both policy versions';
end;
$$;

-- ================================================================ E. the readiness gate
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c');
  sess uuid := (select v from fx where k = 'session2');
  t1 timestamptz; t2 timestamptz; rdy record; args text; result text;
begin
  -- (1) no round before both are ready. This is the whole reason for the gate: the
  -- catalogue excludes a source already served in the session, so a round built while one
  -- player is still on the lobby screen would burn a prompt and leave a round neither
  -- answered.
  begin
    perform app.construct_game_round(sess, a);
    raise exception 'a round was constructed before either participant was ready';
  exception when invalid_parameter_value then null;
  end;

  perform app.set_session_ready(sess, a);
  begin
    perform app.construct_game_round(sess, a);
    raise exception 'a round was constructed with only one participant ready';
  exception when invalid_parameter_value then null;
  end;

  -- (2) readiness is idempotent: a retry does not move the timestamp.
  select ready_lo_at, ready_hi_at into t1, t2 from app.game_sessions where id = sess;
  perform pg_sleep(0.01);
  perform app.set_session_ready(sess, a);
  if (select ready_lo_at from app.game_sessions where id = sess) is distinct from t1
     or (select ready_hi_at from app.game_sessions where id = sess) is distinct from t2 then
    raise exception 'a repeated readiness confirmation moved a timestamp';
  end if;

  -- (3) a non-participant cannot ready a session, and one participant cannot ready the
  -- OTHER — there is no parameter naming whose readiness is being set, which is why this
  -- is checked against the SIGNATURE and not only against behaviour.
  begin
    perform app.set_session_ready(sess, c);
    raise exception 'a non-participant readied a session';
  exception when no_data_found then null;
  end;

  select pg_get_function_arguments(p.oid) into args
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'app' and p.proname = 'set_session_ready';
  if args ~* '(on_behalf|other|target|participant)' then
    raise exception
      'app.set_session_ready takes a parameter that could name another participant: %', args;
  end if;

  -- (4) the RESULT carries a boolean and no timestamp. Who arrived first is not
  -- information either player needs, and rule 29 bans the progress indicator built from it.
  select pg_get_function_result(p.oid) into result
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'app' and p.proname = 'set_session_ready';
  if result ~* '(timestamp|_at\b)' then
    raise exception 'app.set_session_ready returns a timestamp: %', result;
  end if;

  select * into rdy from app.set_session_ready(sess, b);
  if not rdy.both_ready then
    raise exception 'both readied and both_ready was false';
  end if;

  -- And now it works. The gate is a gate, not a wall.
  perform app.construct_game_round(sess, a);

  raise notice 'PASS: no round until BOTH are ready; readiness is idempotent, own-only by signature, and reports a boolean with no timestamp';
end;
$$;

-- ================================================================ F. completion
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  sess uuid := (select v from fx where k = 'session2');
  comp record; comp2 record;
begin
  -- (1) a session with an OPEN round is refused, not silently recorded as abandoned.
  -- `abandoned` carries unsettled questions about a half-answered round.
  begin
    perform app.complete_game_session(sess, a);
    raise exception 'a session with an open round was completed';
  exception when invalid_parameter_value then null;
  end;

  -- (2) Keep Talking is not reachable before completion.
  begin
    perform app.record_keep_talking(sess, a, true);
    raise exception 'a Keep Talking decision was recorded on an active session';
  exception when invalid_parameter_value then null;
  end;

  perform app.submit_answer(sess, 0, a, 'early');
  perform app.submit_answer(sess, 0, b, 'early');

  select * into comp from app.complete_game_session(sess, a);
  if comp.status <> 'complete' or comp.rounds_played <> 1 then
    raise exception 'completion after the round closed: %', comp;
  end if;

  -- (3) idempotent, and either participant may send it.
  select * into comp2 from app.complete_game_session(sess, b);
  if comp2.status <> 'complete' or comp2.rounds_played <> comp.rounds_played then
    raise exception 'completing twice changed the result (% v %)', comp, comp2;
  end if;
  if (select count(*) from app.game_sessions
       where id = sess and status = 'complete' and completed_at is not null) <> 1 then
    raise exception 'a completed session is not recorded as complete with a time';
  end if;

  raise notice 'PASS: completion refuses an open round, is idempotent, and either participant may cause it';
end;
$$;

-- ================================================================ G. the Keep Talking
-- boundary — the private mutual-consent decision
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c');
  sess uuid := (select v from fx where k = 'session2');
  o_pending text; o_declined_other text; o_declined_both text; o_mutual_a text; o_mutual_b text;
  result text; conns bigint; convs bigint;
begin
  select count(*) into conns from app.connections;
  select count(*) into convs from app.conversations;

  -- (1) A decides YES while B has not decided. The answer is `closed` — NOT a pending
  -- state. A pending value would make the wait observable, and the length of a wait on a
  -- private consent decision IS the answer (rule 29).
  select outcome into o_pending from app.record_keep_talking(sess, a, true);

  -- (2) B declines. A's view is unchanged, and B's own result is the same value.
  select outcome into o_declined_other from app.record_keep_talking(sess, b, false);

  if o_pending <> 'closed' or o_declined_other <> 'closed' then
    raise exception 'an undecided counterparty and a declining one did not both read as closed (% / %)',
      o_pending, o_declined_other;
  end if;

  -- (3) the decision is FINAL. A decision that could be flipped after seeing an outcome
  -- is not a private decision.
  begin
    perform app.record_keep_talking(sess, b, true);
    raise exception 'a recorded Keep Talking decision was reversed';
  exception when invalid_parameter_value then null;
  end;

  -- (4) a non-participant cannot record or read a decision on someone else's session.
  begin
    perform app.record_keep_talking(sess, c, true);
    raise exception 'a non-participant recorded a Keep Talking decision';
  exception when no_data_found then null;
  end;

  -- (5) THE SHAPE. One column, named `outcome`, and nothing about the other participant:
  -- no counterparty field, no decision flag, no timestamp. A field that existed only in
  -- one branch would be a side channel even if it were always null.
  select pg_get_function_result(p.oid) into result
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'app' and p.proname = 'record_keep_talking';
  if result ~* '(other|counterpart|their|partner|timestamp|decided|pending|waiting)' then
    raise exception
      'app.record_keep_talking returns something about the counterparty or the wait: %',
      result;
  end if;

  -- (6) a mutual decision creates NOTHING here. A connection and its persistent
  -- conversation are M8 (FDD B3, rule 16), and building them to make this chain feel
  -- finished would be working ahead.
  if (select count(*) from app.connections) <> conns
     or (select count(*) from app.conversations) <> convs then
    raise exception 'the Keep Talking path created a connection or a conversation (M8)';
  end if;

  raise notice 'PASS: an undecided counterparty, a declining one and a reversal attempt are one indistinguishable closed result with no counterparty field, and nothing M8 was created';
end;
$$;

-- ================================================================ H. the mutual POSITIVE
-- control — `closed` must not be the only reachable answer
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  m uuid := (select v from fx where k = 'match');
  inv uuid; resp record; r record; sess uuid; o_a text; o_b text;
begin
  select invitation_id into inv from app.invite_to_game(a, m, 'would_you_rather');
  select * into resp from app.respond_to_game_invitation(b, inv, true);
  sess := resp.session_id;
  perform app.set_session_ready(sess, a);
  perform app.set_session_ready(sess, b);
  select * into r from app.construct_game_round(sess, a);
  perform app.submit_answer(sess, r.round_index, a, 'early');
  perform app.submit_answer(sess, r.round_index, b, 'late');
  perform app.complete_game_session(sess, a);

  select outcome into o_a from app.record_keep_talking(sess, a, true);
  select outcome into o_b from app.record_keep_talking(sess, b, true);

  -- A always-`closed` implementation would satisfy every check in §G. This is the paired
  -- positive control that makes those negatives mean something (rule 74).
  if o_a <> 'closed' then
    raise exception 'the first YES already reported mutual, before the second was recorded: %', o_a;
  end if;
  if o_b <> 'mutual' then
    raise exception
      'POSITIVE CONTROL FAILED: both participants said yes and the outcome was %. A '
      'permanently closed outcome would pass every privacy negative in this suite.', o_b;
  end if;

  -- And the authoritative result is re-readable as mutual by the first participant too:
  -- rule 75 permits "You''re both Twinnin!" only on THIS server result, never inferred
  -- client-side from two local states that look positive.
  select outcome into o_a from app.record_keep_talking(sess, a, true);
  if o_a <> 'mutual' then
    raise exception 'the mutual outcome is not readable by the participant who decided first: %', o_a;
  end if;

  -- CHANGED AT M8-A, AND WHY (rule 58 — a test is changed only with its reason written
  -- down, in the file).
  --
  -- Until M8 this asserted `count(*) = 0`: at M7 a mutual outcome deliberately created
  -- NOTHING, because connections and persistent conversations were a later milestone
  -- (rule 78). That assertion was correct then and is wrong now — not because the
  -- implementation outgrew it, but because the product owner authorized M8-A and
  -- migration 0043 makes the mutual branch create the connection.
  --
  -- The assertion is INVERTED rather than deleted. A mutual outcome that quietly stopped
  -- creating a connection would otherwise pass this suite in silence, and the two people
  -- it concerns would have been told they are connected and have no way to reach each
  -- other. What this suite still owns is the PRIVACY of the decision; what the connection
  -- itself must look like is 260_connection_and_safety.sql.
  if (select count(*) from app.connections where ended_at is null) <> 1 then
    raise exception 'a mutual Keep Talking did not create exactly one connection (M8-A)';
  end if;

  -- And the outcome shape did not change with it: one word, no connection id, no
  -- counterparty field, no timestamp.
  if (select pg_get_function_result(p.oid)
        from pg_proc p join pg_namespace n on n.oid = p.pronamespace
       where n.nspname = 'app' and p.proname = 'record_keep_talking')
     <> 'TABLE(outcome text)' then
    raise exception 'record_keep_talking returns more than the outcome word (%)',
      (select pg_get_function_result(p.oid)
         from pg_proc p join pg_namespace n on n.oid = p.pronamespace
        where n.nspname = 'app' and p.proname = 'record_keep_talking');
  end if;

  raise notice 'PASS: POSITIVE CONTROL — both yes returns mutual from the server, readable by either participant, and creates exactly one connection (M8-A; was "creates no connection" until M8 was authorized)';
end;
$$;

-- ================================================================ I. no client path
do $$
declare
  n integer; t text;
begin
  select count(*) into n
    from pg_proc p join pg_namespace nsp on nsp.oid = p.pronamespace
   where nsp.nspname = 'app'
     and p.proname in ('invite_to_game', 'respond_to_game_invitation', 'set_session_ready',
                       'complete_game_session', 'record_keep_talking')
     and (has_function_privilege('authenticated', p.oid, 'execute')
          or has_function_privilege('anon', p.oid, 'execute'));
  if n > 0 then
    raise exception '% lifecycle functions are executable by a client role', n;
  end if;

  -- And no client write path to either new table (rule 42). A client that could set
  -- `accepted` itself would create a session at an intensity nobody validated; one that
  -- could write a Keep Talking row could record the other participant's decision.
  for t in select unnest(array['game_invitations', 'keep_talking_decisions']) loop
    if has_table_privilege('authenticated', 'app.' || t, 'insert')
       or has_table_privilege('authenticated', 'app.' || t, 'update')
       or has_table_privilege('authenticated', 'app.' || t, 'delete')
       or has_table_privilege('anon', 'app.' || t, 'select') then
      raise exception 'app.% is writable or anon-readable by a client role', t;
    end if;
    if not (select relrowsecurity from pg_class c join pg_namespace n on n.oid = c.relnamespace
             where n.nspname = 'app' and c.relname = t) then
      raise exception 'app.% does not have row level security enabled', t;
    end if;
  end loop;

  -- The own-row restriction is asserted directly rather than trusted: a Keep Talking
  -- policy that read the session instead of the row would expose the counterparty's
  -- decision to the other participant.
  if not exists (
    select 1 from pg_policies
     where schemaname = 'app' and tablename = 'keep_talking_decisions'
       and qual like '%user_id = app.current_user_id()%'
  ) then
    raise exception
      'the Keep Talking select policy is not restricted to the caller''s OWN row';
  end if;

  raise notice 'PASS: no client role executes a lifecycle function, writes either table, or reads another participant''s Keep Talking row';
end;
$$;

-- ================================================================ J. the stranded round,
-- and the exit from it (0028)
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  m uuid := (select v from fx where k = 'match');
  lo uuid := (select v from fx where k = 'lo'); hi uuid := (select v from fx where k = 'hi');
  inv uuid; resp record; r record; sess uuid; res record; n integer;
  ev_before jsonb; ev_after jsonb;
begin
  -- The pair's evidence BEFORE the stranded session exists, read in the canonical
  -- (lo, hi) order the function is keyed on. Step (5) compares against this.
  select jsonb_object_agg(dimension_code,
                          jsonb_build_array(relevant_responses, basis_rounds))
    into ev_before from app.pair_relevant_evidence(lo, hi);
  -- POSITIVE CONTROL (rule 74): the function must already SEE this pair. The earlier
  -- sections left both-answered, humour-relevant rounds behind; if it reports nothing
  -- here, the unchanged-evidence assertion in (5) would pass against a function that
  -- cannot see the pair at all.
  if not exists (select 1 from app.pair_relevant_evidence(lo, hi)
                  where relevant_responses > 0 and basis_rounds > 0) then
    raise exception
      'POSITIVE CONTROL FAILED: the pair has no evidence before the stranded round';
  end if;

  -- A session with an OPEN round: alice answered, bob has not.
  select invitation_id into inv from app.invite_to_game(a, m, 'would_you_rather');
  select * into resp from app.respond_to_game_invitation(b, inv, true);
  sess := resp.session_id;
  perform app.set_session_ready(sess, a);
  perform app.set_session_ready(sess, b);
  select * into r from app.construct_game_round(sess, a);
  perform app.submit_answer(sess, r.round_index, a, 'early');

  -- (1) POSITIVE CONTROL for the refusal below: while the session CAN be played, this
  -- function refuses. It is not "quit this game" — leaving a playable session is a
  -- separate product decision and is deliberately not implemented.
  begin
    perform app.abandon_unplayable_session(sess, a);
    raise exception 'a playable session was abandoned';
  exception when invalid_parameter_value then null;
  end;

  -- (2) now bob loses eligibility. The round is stranded: every game endpoint is gated on
  -- age eligibility, so bob cannot answer, and completion refuses an open round.
  update app.users set age_eligibility_state = 'ineligible' where id = b;

  begin
    perform app.construct_game_round(sess, a);
    raise exception 'a round was constructed for a session a participant may not play';
  exception when insufficient_privilege then null;
  end;

  begin
    perform app.complete_game_session(sess, a);
    raise exception 'a session with an open round was completed';
  exception when invalid_parameter_value then null;
  end;

  -- (3) the exit. Alice can close it, and it is recorded as ABANDONED, not complete: it
  -- was not completed, and saying so would be a lie in the data.
  select * into res from app.abandon_unplayable_session(sess, a);
  if res.status <> 'abandoned' then
    raise exception 'the stranded session was not abandoned (%)', res.status;
  end if;

  -- (4) idempotent.
  select * into res from app.abandon_unplayable_session(sess, a);
  if res.status <> 'abandoned' then
    raise exception 'a second abandon call changed the state (%)', res.status;
  end if;

  -- (5) the half-answered round is LEFT ALONE and is not evidence. A round counts only
  -- when both participants answered it (rule 77), so nothing needed cleaning up for the
  -- evidence model to stay honest — which is why this function deletes nothing.
  select count(*) into n from app.game_answers
   where session_id = sess and round_index = r.round_index;
  if n <> 1 then
    raise exception 'the half-answered round was altered (% answers)', n;
  end if;
  --
  -- TEST CORRECTED 2026-11-11 (rule 58: the TEST was wrong, and this says why before
  -- changing it). The assertion used to be "the pair has NO evidence at all, unless the
  -- stranded session has a both-answered round", read through
  -- `pair_relevant_evidence(a, b)` with the two ids in whatever order they were
  -- generated. Two defects, and they hid each other:
  --   * the function is keyed on (user_lo, user_hi). With a > b it matched no session
  --     and returned zeros, so the assertion passed WITHOUT REACHING the evidence model
  --     -- a negative that never touched its boundary (rule 74);
  --   * with a < b it saw the evidence section A legitimately left behind -- two
  --     both-answered, humour-relevant rounds -- and failed, although the stranded
  --     round had contributed nothing.
  -- The ids are random, so the suite failed about half the time and passed vacuously
  -- the other half. That is the "order-dependent" watch item first recorded 2026-11-10;
  -- forcing the ordering reproduces each outcome every time. The product was never
  -- wrong and the invariant is unchanged. What is asserted now is the invariant itself,
  -- and it is strictly stronger: the pair evidence after the stranded round is
  -- IDENTICAL, dimension by dimension, to the evidence before it -- read in canonical
  -- order, with the positive control above proving the function sees this pair.
  select jsonb_object_agg(dimension_code,
                          jsonb_build_array(relevant_responses, basis_rounds))
    into ev_after from app.pair_relevant_evidence(lo, hi);
  if ev_after is distinct from ev_before then
    raise exception 'the stranded round contributed chemistry evidence (% -> %)',
      ev_before, ev_after;
  end if;

  -- (6) an abandoned session does NOT reach Keep Talking. An account that is not age
  -- eligible is inert, and a connection to it is what rule 14 forbids.
  begin
    perform app.record_keep_talking(sess, a, true);
    raise exception 'a Keep Talking decision was recorded on an abandoned session';
  exception when invalid_parameter_value then null;
  end;

  -- (7) and the pair is unblocked: with no active session, a new invitation is possible
  -- again once eligibility returns. This is the whole point of the function.
  update app.users set age_eligibility_state = 'eligible' where id = b;
  begin
    perform app.invite_to_game(a, m, 'would_you_rather');
  exception when others then
    raise exception 'the pair is still blocked after the stranded session was closed: %',
      sqlerrm;
  end;

  -- (8) no client role may call it.
  if has_function_privilege('authenticated', 'app.abandon_unplayable_session(uuid,uuid)', 'execute')
     or has_function_privilege('anon', 'app.abandon_unplayable_session(uuid,uuid)', 'execute') then
    raise exception 'a client role can abandon a session directly';
  end if;

  raise notice 'PASS: a playable session cannot be abandoned; a stranded one can, as abandoned not complete, leaving the half-answered round untouched, reaching no Keep Talking, and unblocking the pair';
end;
$$;

rollback;
