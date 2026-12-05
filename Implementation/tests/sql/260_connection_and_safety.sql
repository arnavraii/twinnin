-- 260_connection_and_safety.sql
-- M8-A. The connection a mutual Keep Talking creates, and the two safety controls that
-- ship with it (rules 6, 14, 16, 42, 44, 50, 63, 75, 78).
--
-- The three invariants this suite exists to hold:
--
--   1. **A mutual outcome creates a NEW persistent conversation. A temporary one is never
--      mutated into it** (rule 16). §D keeps a temporary conversation alive across the
--      mutual decision and asserts it is untouched.
--   2. **The privacy of the decision survives the connection.** `record_keep_talking`
--      still answers with one of two words, and a BLOCKED pair reaching mutual gets the
--      same `closed` as every other non-connecting reality (§I) — otherwise a blocked
--      user could tell a block from a decline.
--   3. **Safety is never paywalled and never attributable.** §F proves blocking a
--      nonexistent account returns the same shape as blocking a real one, so the control
--      cannot be used to probe for accounts.
--
-- Paired throughout (rule 74): §A walks the chain and succeeds first; every negative
-- afterwards removes exactly one prerequisite from that working configuration. A suite
-- that only proved things are refused would pass just as well against a schema where
-- nothing works at all.

\set ON_ERROR_STOP on

begin;

create temporary table fx (k text primary key, v uuid);

-- ---------------------------------------------------------------- fixtures
-- Two eligible pairs and an unrelated third account, a catalogue big enough for two
-- rounds per session, and two matches.
do $$
declare
  v_ver uuid;
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid();
  c uuid := gen_random_uuid(); d uuid := gen_random_uuid();
  pc record; s uuid; i integer; m uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'chemistry');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted');

  insert into auth.users (id) values (a), (b), (c), (d);
  insert into app.users (id, jurisdiction_code, locale, comfort_ceiling,
                         age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version)
  values (a, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (b, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (c, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (d, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1);

  -- Profiles, because the list functions join them: a connection with no profile row
  -- would vanish from the list for the wrong reason and the suite would not notice.
  insert into app.profiles (user_id, display_name, birth_date,
                            gender_identity, matching_category)
  values (a, 'Ada', date '1995-03-02', 'woman', 'w'),
         (b, 'Bo',  date '1994-07-19', 'man',   'm'),
         (c, 'Cy',  date '1993-01-11', 'non_binary', 'x'),
         (d, 'Di',  date '1996-11-05', 'woman', 'w');

  select * into pc from policy.pair_ceiling('CA-ON', 'CA-ON');

  insert into app.matches (user_lo, user_hi, policy_a_id, policy_a_version,
                           policy_b_id, policy_b_version, effective_ceiling)
  values (least(a, b), greatest(a, b), pc.policy_a_id, pc.policy_a_version,
          pc.policy_b_id, pc.policy_b_version, pc.effective_ceiling)
  returning id into m;
  insert into fx (k, v) values ('match_ab', m);

  insert into app.matches (user_lo, user_hi, policy_a_id, policy_a_version,
                           policy_b_id, policy_b_version, effective_ceiling)
  values (least(c, d), greatest(c, d), pc.policy_a_id, pc.policy_a_version,
          pc.policy_b_id, pc.policy_b_version, pc.effective_ceiling)
  returning id into m;
  insert into fx (k, v) values ('match_cd', m);

  insert into fx (k, v) values ('a', a), ('b', b), ('c', c), ('d', d);

  for i in 1..8 loop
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

-- A completed session for a pair, as a helper, because this suite needs several and the
-- chain is M7's, already proven by 190. Nothing here re-proves it.
create or replace function pg_temp.play_to_completion(p_x uuid, p_y uuid, p_match uuid)
returns uuid
language plpgsql
as $$
declare inv uuid; resp record; r record; sess uuid;
begin
  select invitation_id into inv from app.invite_to_game(p_x, p_match, 'would_you_rather');
  select * into resp from app.respond_to_game_invitation(p_y, inv, true);
  sess := resp.session_id;
  perform app.set_session_ready(sess, p_x);
  perform app.set_session_ready(sess, p_y);
  select * into r from app.construct_game_round(sess, p_x);
  perform app.submit_answer(sess, 0, p_x, 'early');
  perform app.submit_answer(sess, 0, p_y, 'late');
  perform app.complete_game_session(sess, p_x);
  return sess;
end;
$$;

-- ================================================================ A. POSITIVE CONTROL
-- A mutual decision creates the connection and a NEW persistent conversation.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  sess uuid; out1 text; out2 text; conn app.connections; conv app.conversations;
  n integer;
begin
  sess := pg_temp.play_to_completion(a, b, (select v from fx where k = 'match_ab'));
  insert into fx (k, v) values ('session_ab', sess);

  select outcome into out1 from app.record_keep_talking(sess, a, true);
  if out1 <> 'closed' then
    raise exception 'one yes reported %, which makes the wait observable', out1;
  end if;

  -- And nothing was created on one yes. A connection built on one person's consent is
  -- the whole failure this gate exists to prevent.
  if exists (select 1 from app.connections
              where user_a = least(a, b) and user_b = greatest(a, b)) then
    raise exception 'a connection existed after ONE participant said yes';
  end if;

  select outcome into out2 from app.record_keep_talking(sess, b, true);
  if out2 <> 'mutual' then
    raise exception 'POSITIVE CONTROL FAILED: both said yes and the outcome was %', out2;
  end if;

  select * into conn from app.connections
   where user_a = least(a, b) and user_b = greatest(a, b);
  if conn.id is null or conn.ended_at is not null then
    raise exception 'POSITIVE CONTROL FAILED: no live connection after a mutual outcome';
  end if;
  if conn.origin_session_id <> sess then
    raise exception 'the connection does not name the session that created it';
  end if;

  select * into conv from app.conversations where id = conn.conversation_id;
  if conv.scope <> 'persistent' then
    raise exception 'the connection''s conversation is %, not persistent', conv.scope;
  end if;
  if conv.origin_session_id <> sess then
    raise exception 'the conversation does not preserve its originating game session (FDD C3)';
  end if;
  if conv.carried_level <> (select intensity_level from app.game_sessions where id = sess) then
    raise exception 'the conversation did not carry the session''s level (%)', conv.carried_level;
  end if;

  select count(*) into n from app.conversation_participants
   where conversation_id = conv.id;
  if n <> 2 then
    raise exception 'the persistent conversation has % participants', n;
  end if;

  -- The audit row, in the same transaction as the state change (rule 44).
  if not exists (select 1 from audit.events
                  where event_type = 'connection.created'
                    and subject_id = conn.id::text) then
    raise exception 'a connection was created with no audit row';
  end if;

  insert into fx (k, v) values ('conn_ab', conn.id), ('conv_ab', conv.id);

  raise notice 'PASS: POSITIVE CONTROL — a mutual Keep Talking created a connection, a NEW persistent conversation carrying the session and its level, two participants and an audit row; one yes created nothing';
end;
$$;

-- ================================================================ B. idempotence
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  sess uuid := (select v from fx where k = 'session_ab');
  out1 text; n_conn integer; n_conv integer;
begin
  select outcome into out1 from app.record_keep_talking(sess, b, true);
  if out1 <> 'mutual' then
    raise exception 'repeating the same decision changed the outcome to %', out1;
  end if;

  select count(*) into n_conn from app.connections
   where user_a = least(a, b) and user_b = greatest(a, b);
  select count(*) into n_conv from app.conversations where scope = 'persistent'
     and origin_session_id = sess;

  if n_conn <> 1 or n_conv <> 1 then
    raise exception 'a repeated decision produced % connections and % conversations',
      n_conn, n_conv;
  end if;

  -- A REVERSAL is still refused. The connection does not make the decision re-openable.
  begin
    perform app.record_keep_talking(sess, b, false);
    raise exception 'a recorded Keep Talking decision was reversed';
  exception when invalid_parameter_value then null;
  end;

  raise notice 'PASS: a repeated decision is idempotent — one connection, one conversation — and a reversal is still refused';
end;
$$;

-- ================================================================ C. the lists
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c');
  row_a record; n integer; m record;
begin
  select * into row_a from app.list_connections(a);
  if row_a.connection_id is null then
    raise exception 'the connection is missing from its own participant''s list';
  end if;
  if row_a.counterparty_id <> b or row_a.display_name <> 'Bo' then
    raise exception 'the connection list named the wrong counterparty (%)', row_a;
  end if;
  if row_a.conversation_id is null or row_a.carried_level is null then
    raise exception 'the connection list carries no conversation or level (%)', row_a;
  end if;
  if row_a.origin_game_type <> 'would_you_rather' then
    raise exception 'the connection list lost the originating game (%)', row_a.origin_game_type;
  end if;

  -- Both sides see it. A connection that exists for one participant and not the other is
  -- the matching defect 0020 took such care to avoid.
  select count(*) into n from app.list_connections(b);
  if n <> 1 then
    raise exception 'the other participant sees % connections', n;
  end if;

  -- And nobody else does.
  select count(*) into n from app.list_connections(c);
  if n <> 0 then
    raise exception 'an unrelated account sees % connections', n;
  end if;

  -- CN-03: `connected` is no longer a constant.
  select * into m from app.list_matches(a);
  if not m.connected then
    raise exception 'list_matches still reports connected = false for a connected pair';
  end if;
  select * into m from app.list_matches(c);
  if m.connected then
    raise exception 'list_matches reports connected = true for a pair that is only matched';
  end if;

  raise notice 'PASS: both participants see the connection and nobody else does; list_matches reports connected TRUE for the connected pair and FALSE for the merely matched one';
end;
$$;

-- ================================================================ D. rule 16 — a temporary
-- conversation is NEVER mutated into the persistent one
do $$
declare
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  sess uuid; temp_conv uuid; out1 text; conn app.connections; after record;
begin
  sess := pg_temp.play_to_completion(c, d, (select v from fx where k = 'match_cd'));
  insert into fx (k, v) values ('session_cd', sess);

  -- A temporary conversation for the same pair, alive across the decision.
  insert into app.conversations (scope, origin_session_id)
  values ('temporary_game', sess) returning id into temp_conv;
  insert into app.conversation_participants (conversation_id, user_id)
  values (temp_conv, c), (temp_conv, d);

  perform app.record_keep_talking(sess, c, true);
  select outcome into out1 from app.record_keep_talking(sess, d, true);
  if out1 <> 'mutual' then
    raise exception 'the second pair did not reach mutual (%)', out1;
  end if;

  select * into conn from app.connections
   where user_a = least(c, d) and user_b = greatest(c, d);

  if conn.conversation_id = temp_conv then
    raise exception 'the connection ADOPTED the temporary conversation (rule 16)';
  end if;

  select scope, closed_at into after from app.conversations where id = temp_conv;
  if after.scope <> 'temporary_game' or after.closed_at is not null then
    raise exception 'the temporary conversation was altered: scope %, closed_at %',
      after.scope, after.closed_at;
  end if;

  -- And the trigger still refuses the mutation outright, which is the structural half of
  -- the same claim: the domain function could not do it even if it tried.
  begin
    update app.conversations set scope = 'persistent' where id = temp_conv;
    raise exception 'a conversation scope was changed';
  exception when restrict_violation then null;
  end;

  insert into fx (k, v) values ('conn_cd', conn.id), ('conv_cd', conn.conversation_id),
                               ('temp_conv', temp_conv);

  raise notice 'PASS: the connection created a NEW persistent conversation and left the pair''s temporary one untouched; the scope trigger still refuses a mutation';
end;
$$;

-- ================================================================ E. call eligibility
-- Positive first, then one prerequisite removed at a time.
do $$
declare
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  a uuid := (select v from fx where k = 'a');
  conn uuid := (select v from fx where k = 'conn_cd');
  temp_conv uuid := (select v from fx where k = 'temp_conv');
  e record;
begin
  select * into e from app.call_eligibility(c, conn);
  if not e.permitted or e.reason is not null then
    raise exception 'POSITIVE CONTROL FAILED: a connected, eligible pair may not call (%)', e;
  end if;

  -- (1) a non-participant gets the same answer as for a connection that does not exist.
  select * into e from app.call_eligibility(a, conn);
  if e.permitted or e.reason <> 'no_connection' then
    raise exception 'a non-participant got % on someone else''s connection', e;
  end if;
  select * into e from app.call_eligibility(c, gen_random_uuid());
  if e.permitted or e.reason <> 'no_connection' then
    raise exception 'a nonexistent connection answered % (parity broken)', e;
  end if;

  -- (2) a temporary conversation is never a call surface, however it is reached.
  update app.connections set conversation_id = temp_conv where id = conn;
  select * into e from app.call_eligibility(c, conn);
  if e.permitted or e.reason <> 'no_persistent_conversation' then
    raise exception 'a temporary conversation permitted a call (%)', e;
  end if;
  update app.connections set conversation_id = (select v from fx where k = 'conv_cd')
   where id = conn;

  -- (3) a closed persistent conversation does not either.
  update app.conversations set closed_at = now()
   where id = (select v from fx where k = 'conv_cd');
  select * into e from app.call_eligibility(c, conn);
  if e.permitted or e.reason <> 'no_persistent_conversation' then
    raise exception 'a CLOSED persistent conversation permitted a call (%)', e;
  end if;
  update app.conversations set closed_at = null
   where id = (select v from fx where k = 'conv_cd');

  -- (4) the counterparty losing eligibility, and the reason NOT disclosing which of them
  -- it was.
  perform app.set_age_eligibility_state(d, 'additional_required', 'service',
                                        p_reason => 'test: eligibility withdrawn');
  select * into e from app.call_eligibility(c, conn);
  if e.permitted or e.reason <> 'unavailable' then
    raise exception 'an ineligible counterparty gave reason % (it must be unavailable)', e.reason;
  end if;
  select * into e from app.call_eligibility(d, conn);
  if e.permitted or e.reason <> 'caller_not_interactive' then
    raise exception 'the ineligible caller got % instead of their own refusal', e.reason;
  end if;
  perform app.set_age_eligibility_state(
    d, 'eligible', 'service',
    p_policy_id      => (select age_eligibility_policy_id from app.users where id = d),
    p_policy_version => (select age_eligibility_policy_version from app.users where id = d),
    p_reason         => 'test: restored');

  -- (5) restored, so the positive control holds again — otherwise (4) could pass because
  -- something else broke.
  select * into e from app.call_eligibility(c, conn);
  if not e.permitted then
    raise exception 'eligibility was restored and the call is still refused (%)', e;
  end if;

  raise notice 'PASS: call eligibility requires an active connection AND a persistent conversation AND both interactive; a non-participant, a temporary conversation, a closed conversation and an ineligible counterparty each refuse, and the counterparty''s state is never disclosed';
end;
$$;

-- ================================================================ F. block
do $$
declare
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  conn uuid := (select v from fx where k = 'conn_cd');
  conv uuid := (select v from fx where k = 'conv_cd');
  r record; n integer; e record;
begin
  -- Positive control first: before the block, the pair is discoverable and connected.
  if not app.pair_discoverable(c, d) then
    raise exception 'POSITIVE CONTROL FAILED: the pair was not discoverable before the block';
  end if;

  select * into r from app.block_user(c, d);
  if not r.blocked or not r.connection_ended or not r.match_ended then
    raise exception 'the block did not end the connection and the match (%)', r;
  end if;

  -- Both directions. A one-directional effect would leave the blocker visible to the
  -- person they blocked.
  if app.pair_discoverable(c, d) or app.pair_discoverable(d, c) then
    raise exception 'a blocked pair is still discoverable';
  end if;

  if (select ended_at from app.connections where id = conn) is null
     or (select end_reason from app.connections where id = conn) <> 'blocked' then
    raise exception 'the connection did not end with a reason';
  end if;
  if (select closed_at from app.conversations where id = conv) is null then
    raise exception 'the persistent conversation is still open after a block';
  end if;
  if exists (select 1 from app.matches
              where user_lo = least(c, d) and user_hi = greatest(c, d)
                and ended_at is null) then
    raise exception 'the match survived the block';
  end if;

  -- Gone from both lists, for both of them.
  select count(*) into n from app.list_connections(c);
  if n <> 0 then raise exception 'the blocker still lists % connections', n; end if;
  select count(*) into n from app.list_connections(d);
  if n <> 0 then raise exception 'the blocked user still lists % connections', n; end if;

  -- And no call.
  select * into e from app.call_eligibility(c, conn);
  if e.permitted then raise exception 'a blocked pair may still call'; end if;
  select * into e from app.call_eligibility(d, conn);
  if e.permitted then raise exception 'the blocked user may still call'; end if;

  -- Idempotent.
  select * into r from app.block_user(c, d);
  if not r.blocked then raise exception 'a repeated block failed'; end if;
  select count(*) into n from app.user_blocks
   where blocker_id = c and blocked_id = d;
  if n <> 1 then raise exception 'a repeated block produced % rows', n; end if;

  -- The audit row, same transaction (rule 44).
  if not exists (select 1 from audit.events
                  where event_type = 'safety.block_created' and actor_id = c
                    and subject_id = d::text) then
    raise exception 'a block was recorded with no audit row';
  end if;

  raise notice 'PASS: a block ends the connection, closes its conversation, ends the match, removes the pair from discovery in BOTH directions, refuses calls, is idempotent and is audited';
end;
$$;

-- ================================================================ G. block — parity and refusals
do $$
declare
  a uuid := (select v from fx where k = 'a');
  r record;
begin
  -- Blocking an account that does not exist returns the SAME shape as blocking a real
  -- one. A safety control that answered differently would be an account-existence oracle.
  select * into r from app.block_user(a, gen_random_uuid());
  if not r.blocked or r.connection_ended or r.match_ended then
    raise exception 'blocking a nonexistent account answered differently (%)', r;
  end if;

  begin
    perform app.block_user(a, a);
    raise exception 'a user blocked themselves';
  exception when check_violation then null;
  end;

  raise notice 'PASS: blocking a nonexistent account is indistinguishable from blocking a real one, and self-blocking is refused';
end;
$$;

-- ================================================================ H. report
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c');
  r record; stored text; ev jsonb; n integer; cv uuid;
begin
  -- FIXTURE CHANGED BY CR-051 (F3, approved 2026-11-18): a report now needs an interaction the
  -- reporter actually had with that person. This section reports A->C, B->C and A->B, pairs the
  -- suite never put in a shared context; each pair now gets one conversation, so the section
  -- still tests what it always tested (storage, the ledger, report-and-block, empty narrative,
  -- self-report). The context rule itself is tested in 410.
  insert into app.conversations (scope) values ('persistent') returning id into cv;
  insert into app.conversation_participants (conversation_id, user_id) values (cv, a), (cv, c);
  insert into app.conversations (scope) values ('persistent') returning id into cv;
  insert into app.conversation_participants (conversation_id, user_id) values (cv, b), (cv, c);
  insert into app.conversations (scope) values ('persistent') returning id into cv;
  insert into app.conversation_participants (conversation_id, user_id) values (cv, a), (cv, b);
  select * into r from app.report_user(
    a, c, 'harassment', 'They said something specific and identifying here.',
    null, null, false);
  if r.report_id is null or r.blocked then
    raise exception 'the report was not recorded, or blocked without being asked (%)', r;
  end if;

  select narrative into stored from app.user_reports where id = r.report_id;
  if stored is null or stored not like 'They said%' then
    raise exception 'the narrative was not stored';
  end if;

  -- RULE 50, the part that matters: the narrative is in ONE place. The audit ledger is
  -- append-only and durable, and a free-text account of an incident does not belong in a
  -- record that can never be corrected.
  select after_state into ev from audit.events
   where event_type = 'safety.report_submitted'
     and after_state->>'report_id' = r.report_id::text;
  if ev is null then
    raise exception 'a report was recorded with no audit row';
  end if;
  if ev::text like '%said something specific%' then
    raise exception 'the report NARRATIVE reached the audit ledger (rule 50)';
  end if;
  if ev->>'reason' <> 'harassment' then
    raise exception 'the audit row does not name the reason key (%)', ev;
  end if;

  -- Reporting alone does not block: they are separate decisions offered together.
  if exists (select 1 from app.user_blocks where blocker_id = a and blocked_id = c) then
    raise exception 'a report silently blocked';
  end if;

  -- And asking for both does both, in one transaction.
  select * into r from app.report_user(b, c, 'spam_or_scam', null, null, null, true);
  if not r.blocked then
    raise exception 'report-and-block did not block';
  end if;
  if not exists (select 1 from app.user_blocks where blocker_id = b and blocked_id = c) then
    raise exception 'report-and-block recorded no block row';
  end if;

  -- An empty narrative is stored as absent rather than as an empty string, so a triage
  -- queue never shows a report that looks written-in and says nothing.
  select * into r from app.report_user(a, b, 'other', '   ', null, null, false);
  select count(*) into n from app.user_reports
   where id = r.report_id and narrative is null;
  if n <> 1 then raise exception 'a whitespace narrative was stored as text'; end if;

  begin
    perform app.report_user(a, a, 'other', null, null, null, false);
    raise exception 'a user reported themselves';
  exception when check_violation then null;
  end;

  raise notice 'PASS: a report stores its narrative in exactly one place and NEVER in the audit ledger, names a stable reason key, does not block unless asked, blocks when asked, and refuses self-reporting';
end;
$$;

-- ================================================================ I. a blocked pair reaching
-- mutual gets the SAME `closed` as every other non-connecting reality
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  sess uuid; out1 text; n integer;
begin
  -- A fresh pair: a and b are already connected from §A, so this needs its own session.
  -- End their connection and block them, then play again and reach mutual.
  update app.connections set ended_at = now(), end_reason = 'test'
   where id = (select v from fx where k = 'conn_ab');
  update app.matches set ended_at = now(), end_reason = 'test'
   where user_lo = least(a, b) and user_hi = greatest(a, b) and ended_at is null;

  -- A new match, a new session, and only then the block — so the refusal is caused by the
  -- block and not by a missing prerequisite.
  insert into app.matches (user_lo, user_hi, policy_a_id, policy_a_version,
                           policy_b_id, policy_b_version, effective_ceiling)
  select least(a, b), greatest(a, b), pc.policy_a_id, pc.policy_a_version,
         pc.policy_b_id, pc.policy_b_version, pc.effective_ceiling
    from policy.pair_ceiling('CA-ON', 'CA-ON') pc;

  sess := pg_temp.play_to_completion(a, b,
    (select id from app.matches where user_lo = least(a, b) and user_hi = greatest(a, b)
       and ended_at is null));

  perform app.block_user(a, b);

  perform app.record_keep_talking(sess, a, true);
  select outcome into out1 from app.record_keep_talking(sess, b, true);

  if out1 <> 'closed' then
    raise exception 'a blocked pair reaching mutual reported %, which tells the blocked user they were blocked', out1;
  end if;

  select count(*) into n from app.connections
   where user_a = least(a, b) and user_b = greatest(a, b) and ended_at is null;
  if n <> 0 then
    raise exception 'a blocked pair was connected anyway';
  end if;

  -- The decision itself still stands as recorded. It is final (rule 78); the block
  -- changes what it produces, never what was decided.
  if not exists (select 1 from app.keep_talking_decisions
                  where session_id = sess and user_id = b and keep) then
    raise exception 'the recorded decision was rewritten by the block';
  end if;

  raise notice 'PASS: a blocked pair reaching mutual gets the same indistinguishable `closed`, creates no connection, and their recorded decisions are not rewritten';
end;
$$;

-- ================================================================ J. no client write path
-- (rule 42, rule 73). The domain functions are the only writers, and the two safety
-- tables are not on any client-facing surface.
do $$
declare
  t text;
begin
  foreach t in array array['user_blocks', 'user_reports', 'connections',
                           'conversations', 'conversation_participants'] loop
    if not (select relrowsecurity from pg_class
             where oid = ('app.' || t)::regclass) then
      raise exception 'RLS is not enabled on app.%', t;
    end if;
  end loop;

  -- No INSERT, UPDATE or DELETE grant to `authenticated` on any of them.
  if exists (
    select 1 from information_schema.role_table_grants
     where table_schema = 'app'
       and table_name in ('user_blocks', 'user_reports', 'connections',
                          'conversations', 'conversation_participants')
       and grantee = 'authenticated'
       and privilege_type in ('INSERT', 'UPDATE', 'DELETE')) then
    raise exception 'a client write grant exists on a connection or safety table (rule 42)';
  end if;

  -- And the domain functions are not executable by a client either: they are reached
  -- through the server-side connection, never through the Data API (rule 73).
  foreach t in array array['app.block_user(uuid, uuid)',
                           'app.create_connection_for_pair(uuid)',
                           'app.list_connections(uuid, timestamptz)',
                           'app.call_eligibility(uuid, uuid)'] loop
    if has_function_privilege('authenticated', t, 'execute') then
      raise exception '% is executable by authenticated', t;
    end if;
  end loop;

  raise notice 'PASS: RLS is enabled on every connection and safety table, no client write grant exists, and no M8-A domain function is executable by authenticated';
end;
$$;

rollback;
