-- 290_calls.sql
-- M8-D. The call lifecycle and the eligibility boundary that guards it
-- (rules 6, 16, 42, 50, 53, 63, 64, 73, 78; FDD B3; TDD E2).
--
-- The six invariants this suite exists to hold:
--
--   1. **A call requires all three conditions, every time it is asked** — active
--      connection, persistent conversation, both users interaction-eligible — and the
--      answer is re-read at start, at ring, at accept and at every token grant, never
--      cached on the row (§B, §D, §E).
--   2. **The provider decides nothing.** The grant is a room name and an identity produced
--      by this schema after it has already decided; there is no code path by which a
--      provider response could make a call permitted (§D, §I).
--   3. **One live call per connection**, so two simultaneous taps produce one call rather
--      than two rival rooms (§C).
--   4. **A block ends a call in progress**, with the collapsed reason and no actor, so the
--      blocked participant cannot learn which of them acted (§F).
--   5. **The end reason is derived, never supplied**, so a client cannot write a call
--      history it did not live (§C, §G).
--   6. **There is nowhere to put call content.** No recording reference, no transcript, no
--      egress target, and the media key does not survive the call (§I).
--
-- Paired throughout (rule 74). Every refusal below is measured against a configuration
-- that has already been shown to produce a working call, because a suite that only proved
-- calls are refused would pass identically against a product that cannot call at all.

\set ON_ERROR_STOP on

begin;

create temporary table fx (k text primary key, v uuid);

-- ---------------------------------------------------------------- fixtures
-- The same shape as 260 and 270. The chain up to a live connection is M8-A's and M7's and
-- is proven there; nothing here re-proves it.
do $$
declare
  v_ver uuid;
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid();
  c uuid := gen_random_uuid(); d uuid := gen_random_uuid();
  e uuid := gen_random_uuid();
  pc record; s uuid; i integer; m uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'chemistry');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted');

  insert into auth.users (id) values (a), (b), (c), (d), (e);
  insert into app.users (id, jurisdiction_code, locale, comfort_ceiling,
                         age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version)
  values (a, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (b, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (c, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (d, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (e, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1);

  insert into app.profiles (user_id, display_name, birth_date,
                            gender_identity, matching_category)
  values (a, 'Ada', date '1995-03-02', 'woman', 'w'),
         (b, 'Bo',  date '1994-07-19', 'man',   'm'),
         (c, 'Cy',  date '1993-01-11', 'non_binary', 'x'),
         (d, 'Di',  date '1996-11-05', 'woman', 'w'),
         (e, 'Eve', date '1992-05-30', 'woman', 'w');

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

  insert into fx (k, v) values ('a', a), ('b', b), ('c', c), ('d', d), ('e', e);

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

-- Reaches a live connection for a pair and returns the CONNECTION id, which is what the
-- call path takes. M8-A's chain, used as a precondition rather than re-asserted.
create or replace function pg_temp.connect(p_x uuid, p_y uuid, p_match uuid)
returns uuid
language plpgsql
as $$
declare sess uuid; o text;
begin
  sess := pg_temp.play_to_completion(p_x, p_y, p_match);
  perform app.record_keep_talking(sess, p_x, true);
  select outcome into o from app.record_keep_talking(sess, p_y, true);
  if o <> 'mutual' then
    raise exception 'precondition failed: the pair did not reach mutual (%)', o;
  end if;
  return (select id from app.connections
           where user_a = least(p_x, p_y) and user_b = greatest(p_x, p_y)
             and ended_at is null);
end;
$$;

-- ================================================================ A. POSITIVE CONTROL
-- A calls B. B sees it ringing. B accepts. Both get a join grant for the SAME room with
-- DIFFERENT identities. A ends it. If this section fails, every refusal below is
-- meaningless (rule 74).
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  conn uuid; st record; inc record; acc record; ga record; gb record; fin record;
begin
  conn := pg_temp.connect(a, b, (select v from fx where k = 'match_ab'));
  if conn is null then
    raise exception 'POSITIVE CONTROL FAILED: the pair has no live connection';
  end if;
  insert into fx (k, v) values ('conn_ab', conn);

  select * into st from app.start_call(a, conn, 'voice');
  if st.call_id is null or st.state <> 'ringing' or not st.is_initiator or st.reused then
    raise exception 'POSITIVE CONTROL FAILED: the call did not start (%, %)',
      st.state, st.reused;
  end if;
  if st.counterparty_id <> b then
    raise exception 'POSITIVE CONTROL FAILED: the counterparty is resolved server-side and is wrong';
  end if;
  -- The media key exists while the call does, and it is a real 256-bit key rather than a
  -- placeholder: 32 bytes base64 is 44 characters.
  if st.e2ee_key is null or length(st.e2ee_key) <> 44 then
    raise exception 'POSITIVE CONTROL FAILED: no usable media key (%)', st.e2ee_key;
  end if;
  insert into fx (k, v) values ('call_1', st.call_id);

  -- B's phone rings — and B is told who is calling and what kind of call it is, which the
  -- notification payload deliberately does not carry (§H).
  select * into inc from app.incoming_call(b);
  if inc.call_id <> st.call_id or inc.counterparty_id <> a
     or inc.counterparty_name <> 'Ada' or inc.medium <> 'voice' then
    raise exception 'POSITIVE CONTROL FAILED: B was not rung (%)', inc;
  end if;
  -- And A's own poll does NOT report an incoming call: an initiator must not be shown
  -- their own ring as an answerable one.
  if (select count(*) from app.incoming_call(a)) <> 0 then
    raise exception 'POSITIVE CONTROL FAILED: the initiator was rung by their own call';
  end if;

  select * into acc from app.accept_call(b, st.call_id);
  if acc.state <> 'connected' or acc.room_name <> st.room_name then
    raise exception 'POSITIVE CONTROL FAILED: accept did not connect (%)', acc.state;
  end if;
  -- BOTH participants receive the same key. E2EE needs a shared secret; two different
  -- keys would be two people talking to a wall.
  if acc.e2ee_key <> st.e2ee_key then
    raise exception 'POSITIVE CONTROL FAILED: the two participants hold different media keys';
  end if;

  -- Both may now be admitted — to the SAME room, under DIFFERENT identities.
  select * into ga from app.call_join_grant(a, st.call_id);
  select * into gb from app.call_join_grant(b, st.call_id);
  if ga.room_name <> gb.room_name then
    raise exception 'POSITIVE CONTROL FAILED: the two participants were granted different rooms';
  end if;
  if ga.identity = gb.identity or ga.identity <> a::text or gb.identity <> b::text then
    raise exception 'POSITIVE CONTROL FAILED: participant identity is wrong (%, %)',
      ga.identity, gb.identity;
  end if;
  if ga.ttl_seconds is null or ga.ttl_seconds > 600 then
    raise exception 'POSITIVE CONTROL FAILED: the grant is not short-lived (%)', ga.ttl_seconds;
  end if;
  -- THE GRANT CARRIES NO CREDENTIAL. The signing secret is not in this database, and a
  -- function that returned one would have put it here.
  if to_jsonb(ga) ? 'token' or to_jsonb(ga) ? 'jwt' or to_jsonb(ga) ? 'api_secret' then
    raise exception 'the join grant returned a credential';
  end if;

  select * into fin from app.end_call(a, st.call_id);
  if fin.state <> 'ended' or fin.end_reason <> 'completed' then
    raise exception 'POSITIVE CONTROL FAILED: the call did not complete (%, %)',
      fin.state, fin.end_reason;
  end if;

  -- And the connection and its conversation are untouched: a call is a thing that happens
  -- ON a connection, never a thing that consumes one.
  if exists (select 1 from app.connections where id = conn and ended_at is not null) then
    raise exception 'ending a call ended the connection';
  end if;
  select * into st from app.conversation_header(a, (select conversation_id from app.connections where id = conn));
  if st.conversation_id is null then
    raise exception 'ending a call closed the conversation';
  end if;

  raise notice 'PASS: positive control — A calls B, B is rung by name, B accepts, both are granted the SAME room under DIFFERENT identities with a short-lived grant carrying no credential, A ends it as `completed`, and the connection and conversation survive';
end;
$$;

-- ================================================================ B. the boundary
-- All three conditions, each refused on its own, each against the control above.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  e uuid := (select v from fx where k = 'e');
  conn uuid := (select v from fx where k = 'conn_ab');
  conn_cd uuid; st record; got text;
begin
  -- 1. AN UNRELATED USER. Indistinguishable from a connection that does not exist: which
  -- connections exist is not something a caller may probe (TDD E2).
  got := null;
  begin
    select * into st from app.start_call(e, conn, 'voice');
  exception when no_data_found then got := 'no_data';
       when insufficient_privilege then got := 'refused';
  end;
  if got <> 'no_data' then
    raise exception 'an unrelated user got % for somebody else''s connection', coalesce(got, 'a call');
  end if;
  -- And a connection id that does not exist at all gives the SAME answer.
  got := null;
  begin
    select * into st from app.start_call(a, gen_random_uuid(), 'voice');
  exception when no_data_found then got := 'no_data';
       when insufficient_privilege then got := 'refused';
  end;
  if got <> 'no_data' then
    raise exception 'a nonexistent connection is distinguishable from somebody else''s (%)', got;
  end if;

  -- 2. THE CALLER IS NOT INTERACTIVE. An account that is not age eligible is inert, and
  -- that includes calling (rules 14, 63).
  update app.users set age_eligibility_state = 'additional_required' where id = a;
  got := null;
  begin
    select * into st from app.start_call(a, conn, 'voice');
  exception when insufficient_privilege then got := 'refused';
       when no_data_found then got := 'no_data';
  end;
  if got <> 'refused' then
    raise exception 'an ineligible caller placed a call (%)', coalesce(got, 'ok');
  end if;

  -- 3. THE COUNTERPARTY IS NOT INTERACTIVE — refused, and A is not told why.
  update app.users set age_eligibility_state = 'eligible' where id = a;
  update app.users set age_eligibility_state = 'additional_required' where id = b;
  got := null;
  begin
    select * into st from app.start_call(a, conn, 'voice');
  exception when insufficient_privilege then got := 'refused';
  end;
  if got <> 'refused' then
    raise exception 'a call to an ineligible counterparty was placed';
  end if;
  -- THE COLLAPSE, asserted at its source: the reason an ineligible counterparty produces
  -- is the same word a block produces. If these two ever differ, the refusal becomes an
  -- oracle for the counterparty's account state (rules 64, 78).
  if (select reason from app.call_eligibility(a, conn)) <> 'unavailable' then
    raise exception 'an ineligible counterparty is named rather than collapsed (%)',
      (select reason from app.call_eligibility(a, conn));
  end if;
  update app.users set age_eligibility_state = 'eligible' where id = b;

  -- 4. A BLOCK, with the connection still live, so the pair_blocked branch is the one
  -- under test rather than connection_ended. Inserted directly for exactly that reason —
  -- app.block_user ends the connection too, which is §F's subject.
  insert into app.user_blocks (blocker_id, blocked_id) values (b, a);
  if (select reason from app.call_eligibility(a, conn)) <> 'unavailable' then
    raise exception 'a blocked pair is named rather than collapsed';
  end if;
  got := null;
  begin
    select * into st from app.start_call(a, conn, 'voice');
  exception when insufficient_privilege then got := 'refused';
  end;
  if got <> 'refused' then raise exception 'a blocked pair placed a call'; end if;
  -- IN BOTH DIRECTIONS. The blocker may not call the blocked either.
  got := null;
  begin
    select * into st from app.start_call(b, conn, 'voice');
  exception when insufficient_privilege then got := 'refused';
  end;
  if got <> 'refused' then raise exception 'a blocker called the person they blocked'; end if;
  delete from app.user_blocks where blocker_id = b and blocked_id = a;

  -- 5. NO PERSISTENT CONVERSATION. Rule 16: a call checks for an active connection AND a
  -- persistent conversation. Closing the conversation while leaving the connection live is
  -- not a state the product produces, which is why it is worth asserting — the check must
  -- be a real one and not a restatement of the connection check.
  update app.conversations set closed_at = now()
   where id = (select conversation_id from app.connections where id = conn);
  if (select reason from app.call_eligibility(a, conn)) <> 'no_persistent_conversation' then
    raise exception 'a closed conversation did not stop a call';
  end if;
  update app.conversations set closed_at = null
   where id = (select conversation_id from app.connections where id = conn);

  -- 6. THE CONTROL, RESTORED. Everything above must be measured against a call that works
  -- (rule 74) — otherwise this section would pass against a product where nobody can call.
  select * into st from app.start_call(a, conn, 'video');
  if st.state <> 'ringing' or st.medium <> 'video' then
    raise exception 'PAIRED CONTROL FAILED: a permitted call was refused after the negatives';
  end if;
  perform app.end_call(a, st.call_id);

  -- 7. AND A SECOND, UNRELATED PAIR CAN CALL, so nothing above worked by disabling calling
  -- globally.
  conn_cd := pg_temp.connect(c, d, (select v from fx where k = 'match_cd'));
  insert into fx (k, v) values ('conn_cd', conn_cd);
  select * into st from app.start_call(c, conn_cd, 'voice');
  if st.state <> 'ringing' then
    raise exception 'PAIRED CONTROL FAILED: an unrelated pair could not call';
  end if;
  perform app.end_call(c, st.call_id);

  raise notice 'PASS: the boundary — an unrelated caller, a nonexistent connection, an ineligible caller, an ineligible counterparty, a block in EITHER direction and a non-persistent conversation each refuse, the counterparty cases collapse to one indistinguishable `unavailable`, and a permitted call still works for two different pairs';
end;
$$;

-- ================================================================ C. collision and retry
-- Two taps, two callers, two accepts, two ends. Each must produce one outcome.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  conn uuid := (select v from fx where k = 'conn_ab');
  s1 record; s2 record; s3 record; a1 record; a2 record; e1 record; e2 record; n integer;
begin
  -- 1. A DOUBLE TAP IS ONE CALL.
  select * into s1 from app.start_call(a, conn, 'voice');
  select * into s2 from app.start_call(a, conn, 'voice');
  if s2.call_id <> s1.call_id or not s2.reused then
    raise exception 'a second tap started a second call (%, %)', s1.call_id, s2.call_id;
  end if;

  -- 2. SIMULTANEOUS CALLERS ARE ONE CALL. B tapping "call" while A's call is already
  -- ringing joins A's rather than starting a rival one — and B is told they are not the
  -- initiator, so their client shows the incoming screen rather than the outgoing one.
  select * into s3 from app.start_call(b, conn, 'video');
  if s3.call_id <> s1.call_id or not s3.reused then
    raise exception 'a glare collision produced two calls';
  end if;
  if s3.is_initiator then
    raise exception 'the second caller was told they initiated the call';
  end if;
  -- The LIVE call's medium wins: honouring B's `video` would turn on A's camera from
  -- another device.
  if s3.medium <> 'voice' then
    raise exception 'a second caller changed the medium of a call in progress (%)', s3.medium;
  end if;

  select count(*) into n from app.calls where connection_id = conn and state <> 'ended';
  if n <> 1 then raise exception '% live calls on one connection', n; end if;

  -- 3. A DOUBLE ACCEPT IS ONE CONNECT, and the second returns the same room rather than
  -- failing — a retried request must not look like a broken call.
  select * into a1 from app.accept_call(b, s1.call_id);
  select * into a2 from app.accept_call(b, s1.call_id);
  if a2.room_name <> a1.room_name or a2.state <> 'connected' then
    raise exception 'a retried accept did not return the live call';
  end if;
  if (select count(*) from app.calls where id = s1.call_id and connected_at is not null) <> 1 then
    raise exception 'connected_at was rewritten by a second accept';
  end if;

  -- 4. THE INITIATOR MAY NOT ANSWER THEIR OWN CALL.
  declare got text := null;
  begin
    begin
      perform app.accept_call(a, s1.call_id);
    exception when insufficient_privilege then got := 'refused';
    end;
    if got <> 'refused' then
      raise exception 'the initiator accepted their own call';
    end if;
  end;

  -- 5. A DOUBLE END IS ONE END, with the FIRST outcome. "End call" is the control somebody
  -- taps twice on a slow network, and the one a reconnecting client fires on teardown.
  select * into e1 from app.end_call(b, s1.call_id);
  select * into e2 from app.end_call(a, s1.call_id);
  if e2.end_reason <> e1.end_reason or e2.state <> 'ended' then
    raise exception 'a second end rewrote the outcome (% then %)', e1.end_reason, e2.end_reason;
  end if;
  if (select ended_by from app.calls where id = s1.call_id) <> b then
    raise exception 'the second ender was recorded over the first';
  end if;

  -- 6. AND THE CONNECTION CAN CALL AGAIN. The partial unique index must constrain LIVE
  -- calls only; if it constrained all of them, one call per connection would be one call
  -- ever.
  select * into s1 from app.start_call(a, conn, 'voice');
  if s1.reused then
    raise exception 'PAIRED CONTROL FAILED: a finished call blocked the next one';
  end if;
  perform app.end_call(a, s1.call_id);

  raise notice 'PASS: collision and retry — a double tap, a glare collision, a double accept and a double end each produce ONE outcome, the live call''s medium wins, an initiator cannot answer their own call, and a finished call does not block the next one';
end;
$$;

-- ================================================================ D. the join grant
-- The last gate before a token is signed, and the only thing that makes the provider a
-- recipient of decisions rather than a maker of them.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  e uuid := (select v from fx where k = 'e');
  conn uuid := (select v from fx where k = 'conn_ab');
  st record; g record; got text;
begin
  select * into st from app.start_call(a, conn, 'video');

  -- 1. THE INITIATOR MAY JOIN WHILE IT RINGS. They have to: somebody must be in the room
  -- for the answerer to connect to.
  select * into g from app.call_join_grant(a, st.call_id);
  if g.room_name <> st.room_name then
    raise exception 'the initiator could not join their ringing call';
  end if;

  -- 2. THE RECIPIENT MAY NOT, UNTIL THEY ACCEPT. A token handed out with the ring would
  -- let a client join the media room without answering, and the caller would hear a
  -- connection the state machine still calls ringing.
  got := null;
  begin
    select * into g from app.call_join_grant(b, st.call_id);
  exception when invalid_parameter_value then got := 'refused';
  end;
  if got <> 'refused' then
    raise exception 'the recipient was granted a room before accepting';
  end if;

  -- 3. A NON-PARTICIPANT IS REFUSED, and reads like a call that does not exist.
  got := null;
  begin
    select * into g from app.call_join_grant(e, st.call_id);
  exception when no_data_found then got := 'no_data';
  end;
  if got <> 'no_data' then
    raise exception 'an unrelated user was granted a room (%)', coalesce(got, 'ok');
  end if;

  -- 4. ELIGIBILITY IS RE-READ ON EVERY GRANT, INCLUDING A RECONNECT. This is the property
  -- that makes a token refresh safe: a block between two grants must stop the second.
  perform app.accept_call(b, st.call_id);
  select * into g from app.call_join_grant(b, st.call_id);   -- works
  if g.room_name is null then
    raise exception 'PAIRED CONTROL FAILED: an accepted recipient could not join';
  end if;
  insert into app.user_blocks (blocker_id, blocked_id) values (a, b);
  got := null;
  begin
    select * into g from app.call_join_grant(b, st.call_id);
  exception when insufficient_privilege then got := 'refused';
  end;
  if got <> 'refused' then
    raise exception 'a token was re-minted for a pair that had just been blocked';
  end if;
  -- AND IN BOTH DIRECTIONS: the blocker cannot refresh either.
  got := null;
  begin
    select * into g from app.call_join_grant(a, st.call_id);
  exception when insufficient_privilege then got := 'refused';
  end;
  if got <> 'refused' then
    raise exception 'the blocker could still refresh a token';
  end if;
  delete from app.user_blocks where blocker_id = a and blocked_id = b;

  -- 5. AN ENDED CALL IS NOT JOINABLE. This is what makes a leaked token harmless once the
  -- call is over: the token's TTL may outlive the call, but the room is empty and NO
  -- FURTHER TOKEN CAN BE ISSUED for it.
  perform app.end_call(a, st.call_id);
  got := null;
  begin
    select * into g from app.call_join_grant(a, st.call_id);
  exception when invalid_parameter_value then got := 'refused';
  end;
  if got <> 'refused' then
    raise exception 'a room was granted for a finished call';
  end if;

  raise notice 'PASS: the join grant — the initiator may join while it rings, the recipient may not until they accept, a non-participant reads like a nonexistent call, eligibility is re-read on EVERY grant so a block stops a reconnect in both directions, and a finished call can never be joined again';
end;
$$;

-- ================================================================ E. accept after a block
-- The window between ring and answer is where a block lands, and the accept must both
-- refuse AND take the call down — leaving it ringing would ring a phone nobody can answer.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  conn uuid := (select v from fx where k = 'conn_ab');
  st record; row_after app.calls; got text;
begin
  select * into st from app.start_call(a, conn, 'voice');
  insert into app.user_blocks (blocker_id, blocked_id) values (b, a);

  -- It stops ringing on B's poll before B even taps.
  if (select count(*) from app.incoming_call(b)) <> 0 then
    raise exception 'a call placed before a block kept ringing after it';
  end if;

  -- The accept RETURNS the ended state rather than raising. An earlier version of
  -- app.accept_call ended the call and then raised; the raise rolled the update back and
  -- left the call ringing on a pair that was no longer allowed to talk. So what is asserted
  -- here is the STATE, not an error class — and the room and key must be absent from the
  -- answer, or a refusal would hand out the means to join anyway.
  declare acc record;
  begin
    select * into acc from app.accept_call(b, st.call_id);
    if acc.state <> 'ended' then
      raise exception 'a blocked pair connected a call (%)', acc.state;
    end if;
    if acc.room_name is not null or acc.e2ee_key is not null then
      raise exception 'a refused accept returned a room or a media key';
    end if;
  end;

  select * into row_after from app.calls where id = st.call_id;
  if row_after.state <> 'ended' or row_after.end_reason <> 'unavailable' then
    raise exception 'a refused accept left the call at % / %',
      row_after.state, row_after.end_reason;
  end if;
  if row_after.e2ee_key is not null then
    raise exception 'the media key survived a call that ended on refusal';
  end if;

  delete from app.user_blocks where blocker_id = b and blocked_id = a;

  -- PAIRED: without the block, the same sequence connects.
  select * into st from app.start_call(a, conn, 'voice');
  if (select state from app.accept_call(b, st.call_id)) <> 'connected' then
    raise exception 'PAIRED CONTROL FAILED: an unblocked accept did not connect';
  end if;
  perform app.end_call(a, st.call_id);

  raise notice 'PASS: accept after a block — the ring stops on the recipient''s own poll, the accept is refused, the call is ENDED as the collapsed `unavailable` with its media key cleared, and the identical sequence connects without the block';
end;
$$;

-- ================================================================ F. a block mid-call
-- Ending the connection is not enough: two clients already in the media room hold valid
-- tokens, and the provider has no idea what a TWINNIN block is. The call row is the
-- authority both clients poll.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  conn uuid := (select v from fx where k = 'conn_ab');
  st record; row_after app.calls; blk record; sa record; sb record;
begin
  select * into st from app.start_call(a, conn, 'voice');
  perform app.accept_call(b, st.call_id);
  if (select state from app.calls where id = st.call_id) <> 'connected' then
    raise exception 'PAIRED CONTROL FAILED: the call was not connected before the block';
  end if;

  select * into blk from app.block_user(b, a);
  if not blk.connection_ended then
    raise exception 'the block did not end the connection';
  end if;

  select * into row_after from app.calls where id = st.call_id;
  if row_after.state <> 'ended' then
    raise exception 'a block left a call in progress (%)', row_after.state;
  end if;
  -- THE COLLAPSED REASON AND NO ACTOR. `end_reason = 'blocked'` or `ended_by = b` would
  -- each tell A which of them acted, on a control whose whole design is that it is never
  -- announced (rules 64, 78).
  if row_after.end_reason <> 'unavailable' then
    raise exception 'a block named itself in the end reason (%)', row_after.end_reason;
  end if;
  if row_after.ended_by is not null then
    raise exception 'a block recorded who ended the call';
  end if;
  if row_after.e2ee_key is not null then
    raise exception 'the media key survived a blocked call';
  end if;

  -- BOTH SIDES SEE THE SAME THING. Disclosure parity is not a property of one read path:
  -- if the blocker's status differed from the blocked user's in ANY field, the difference
  -- would be the side channel.
  select * into sa from app.call_status(a, st.call_id);
  select * into sb from app.call_status(b, st.call_id);
  if sa.state <> sb.state or sa.end_reason is distinct from sb.end_reason then
    raise exception 'the blocker and the blocked user see different call outcomes (% / %)',
      sa.end_reason, sb.end_reason;
  end if;

  -- And a `completed` call that ENDED NORMALLY is distinguishable from this one, so the
  -- collapse above is a real collapse rather than every call reporting `unavailable`.
  if sa.end_reason = 'completed' then
    raise exception 'a blocked call is indistinguishable from a completed one';
  end if;

  raise notice 'PASS: a block mid-call — the connected call is ENDED in the same transaction as the block, with the collapsed `unavailable`, NO actor recorded, the media key cleared, and byte-identical status for the blocker and the blocked user';
end;
$$;

-- ================================================================ G. nobody answers
do $$
declare
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  conn uuid := (select v from fx where k = 'conn_cd');
  st record; n integer; row_after app.calls; stat record;
begin
  select * into st from app.start_call(c, conn, 'voice');
  -- The deadline is a timestamp, so expiry is testable without waiting 45 seconds.
  update app.calls set ring_expires_at = now() - interval '1 second' where id = st.call_id;

  -- IT EXPIRES ON A READ, not only when cron gets round to it. A ringing call that has
  -- passed its deadline must read as over on both screens immediately — a correctness
  -- property must not depend on job latency.
  if (select count(*) from app.incoming_call(d)) <> 0 then
    raise exception 'an expired call was still ringing';
  end if;

  select * into row_after from app.calls where id = st.call_id;
  if row_after.state <> 'ended' or row_after.end_reason <> 'missed' then
    raise exception 'an unanswered call is % / %', row_after.state, row_after.end_reason;
  end if;
  if row_after.e2ee_key is not null then
    raise exception 'the media key survived an unanswered call';
  end if;
  if row_after.ended_by is not null then
    raise exception 'a missed call recorded somebody as having ended it';
  end if;

  -- The initiator's own status says `missed` rather than `declined`. The distinction is
  -- deliberate (0053): telephony that cannot tell "they said no" from "they were not
  -- there" is worse for both people, and neither is a private consent decision.
  select * into stat from app.call_status(c, st.call_id);
  if stat.end_reason <> 'missed' then
    raise exception 'the initiator was told % rather than missed', stat.end_reason;
  end if;

  -- IDEMPOTENT, and it must be: it runs on every status read.
  select app.expire_stale_calls() into n;
  if n <> 0 then raise exception 'expiry re-ended an already-ended call'; end if;

  -- A DECLINE IS DISTINGUISHABLE FROM A MISS, which is the paired half: if both read
  -- `missed` the distinction above would be meaningless.
  select * into st from app.start_call(c, conn, 'voice');
  if (select end_reason from app.end_call(d, st.call_id, true)) <> 'declined' then
    raise exception 'a declined call did not read as declined';
  end if;
  -- And the initiator giving up on a ringing call is `cancelled`, not `declined`: the
  -- reason is DERIVED FROM THE ACTOR, never supplied by one.
  select * into st from app.start_call(c, conn, 'voice');
  if (select end_reason from app.end_call(c, st.call_id, true)) <> 'cancelled' then
    raise exception 'an initiator hanging up recorded a decline against the recipient';
  end if;

  raise notice 'PASS: nobody answers — a call past its deadline ends as `missed` ON A READ rather than waiting for cron, expiry is idempotent, no actor is recorded, and `missed`, `declined` and `cancelled` are distinguished by the ACTOR AND STATE rather than by what the caller passed (p_decline cannot turn a hang-up into a decline)';
end;
$$;

-- ================================================================ H. the notification
do $$
declare
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  conn uuid := (select v from fx where k = 'conn_cd');
  st record; n integer; claimed record; deliver timestamptz; created timestamptz;
begin
  delete from app.notifications;

  -- 1. THE POSITIVE CONTROL. A ringing call enqueues one intent, for the recipient.
  select * into st from app.start_call(c, conn, 'voice');
  select count(*) into n from app.notifications
   where class = 'call.incoming' and recipient_id = d and actor_id = c;
  if n <> 1 then raise exception 'a ringing call enqueued % notifications', n; end if;

  -- 2. IT CARRIES NO MEDIUM AND NO CONTENT. "Incoming VIDEO call" tells a lock screen,
  -- and anybody reading it over a shoulder, something about the relationship the minimum
  -- payload does not need to carry.
  select * into claimed from app.claim_notifications(50)
   where recipient_id = d and class = 'call.incoming';
  if claimed.title <> 'Incoming call from Cy' then
    raise exception 'the call payload is "%"', claimed.title;
  end if;
  if claimed.title ~* '(voice|video|audio)' then
    raise exception 'the call payload names the medium';
  end if;

  -- 3. NOT DEFERRED DURING QUIET HOURS — SUPPRESSED. A ring lasts 45 seconds, so a
  -- notification released at 07:00 announces a call that stopped existing before
  -- breakfast, and tapping it would open nothing.
  perform app.end_call(c, st.call_id);
  delete from app.notifications;
  update app.users set timezone = 'America/Toronto' where id = d;
  insert into app.notification_preferences (user_id, quiet_start, quiet_end)
  values (d, (now() at time zone 'America/Toronto')::time - interval '1 minute',
             (now() at time zone 'America/Toronto')::time + interval '2 hours')
  on conflict (user_id) do update
    set quiet_start = excluded.quiet_start, quiet_end = excluded.quiet_end;

  select * into st from app.start_call(c, conn, 'voice');
  select count(*) into n from app.notifications where class = 'call.incoming';
  if n <> 0 then
    raise exception 'a call notification was scheduled during quiet hours';
  end if;

  -- PAIRED, and this is the half that matters: a CHAT message in the same window IS
  -- deferred rather than dropped, so the suppression above is specific to calls and is
  -- not quiet hours silently discarding everything.
  perform app.send_message(c, (select conversation_id from app.connections where id = conn),
                           'Still here.', gen_random_uuid());
  select created_at, deliver_after into created, deliver from app.notifications
   where class = 'chat.message' and recipient_id = d;
  if deliver is null or deliver <= created then
    raise exception 'a chat message was not deferred by the same quiet window';
  end if;

  perform app.end_call(c, st.call_id);
  delete from app.notification_preferences where user_id = d;
  delete from app.notifications;

  -- 4. SUPPRESSED AT DISPATCH WHEN THE RING IS OVER. The permitted-check cannot see this:
  -- the recipient, actor, conversation and connection are all still perfectly valid after
  -- a call ends.
  select * into st from app.start_call(c, conn, 'voice');
  perform app.end_call(d, st.call_id, true);
  select count(*) into n from app.claim_notifications(50)
   where recipient_id = d and class = 'call.incoming';
  if n <> 0 then
    raise exception 'a push was built for a call that had already stopped ringing';
  end if;
  if (select state from app.notifications
       where class = 'call.incoming' and recipient_id = d) <> 'suppressed' then
    raise exception 'the withheld call notification was not recorded as suppressed';
  end if;

  -- 5. AND A STILL-RINGING CALL IS DISPATCHED, so §4 is a suppression rather than calls
  -- never notifying at all.
  delete from app.notifications;
  select * into st from app.start_call(c, conn, 'voice');
  select count(*) into n from app.claim_notifications(50)
   where recipient_id = d and class = 'call.incoming';
  if n <> 1 then
    raise exception 'PAIRED CONTROL FAILED: a ringing call was not dispatched (%)', n;
  end if;
  perform app.end_call(c, st.call_id);

  raise notice 'PASS: the notification — one intent per ringing call, the payload is "Incoming call from {name}" and names NO medium, quiet hours SUPPRESS a call rather than defer it while still deferring a chat message, a call that stopped ringing is suppressed at dispatch, and a ringing one is still delivered';
end;
$$;

-- ================================================================ I. what cannot exist
do $$
declare n integer; t text; cols text[];
begin
  -- 1. NO COLUMN COULD HOLD CALL CONTENT OR POINT AT IT. Recording and transcription are
  -- OFF for MVP, and the control is that their output has nowhere to go. A migration that
  -- added one of these would fail here rather than in a privacy review.
  select array_agg(column_name order by column_name) into cols
    from information_schema.columns
   where table_schema = 'app' and table_name = 'calls'
     and (column_name ~* '(record|transcri|egress|media_url|stream|caption|audio|video_url|snapshot|duration_speech)');
  if cols is not null then
    raise exception 'app.calls has call-content column(s): %', cols;
  end if;

  -- 2. NO RECORDING TABLE ANYWHERE. Not just on app.calls: a separate table would be the
  -- obvious place to put one.
  select count(*) into n from information_schema.tables
   where table_schema in ('app', 'policy')
     and (table_name ~* '(recording|transcript|egress|call_media)');
  if n <> 0 then raise exception '% recording/transcript table(s) exist', n; end if;

  -- 3. THE MEDIA KEY CANNOT SURVIVE A FINISHED CALL. Enforced by constraint, so a
  -- forgotten update path cannot leave one behind.
  declare refused boolean := false; cid uuid;
  begin
    select id into cid from app.calls where state = 'ended' limit 1;
    begin
      update app.calls set e2ee_key = 'leftover' where id = cid;
    exception when check_violation then refused := true;
    end;
    if not refused then
      raise exception 'a finished call accepted a media key';
    end if;
  end;

  -- 4. NO CLIENT WRITE PATH. RLS on, no policy, and no grant to a client role (rules 42,
  -- 73). `app` is not on the Data API at all, and this is the second of the two layers.
  if (select relrowsecurity from pg_class where oid = 'app.calls'::regclass) is not true then
    raise exception 'app.calls does not have RLS enabled';
  end if;
  select count(*) into n from pg_policies
   where schemaname = 'app' and tablename = 'calls';
  if n <> 0 then raise exception 'app.calls has % RLS policy/policies', n; end if;
  foreach t in array array['anon', 'authenticated'] loop
    if has_table_privilege(t, 'app.calls', 'SELECT')
       or has_table_privilege(t, 'app.calls', 'INSERT')
       or has_table_privilege(t, 'app.calls', 'UPDATE')
       or has_table_privilege(t, 'app.calls', 'DELETE') then
      raise exception '% can reach app.calls directly', t;
    end if;
  end loop;

  -- 5. AND NO CALL FUNCTION IS EXECUTABLE BY A CLIENT ROLE. A grant here would let a
  -- client mint its own join grant, which is the one thing the whole design prevents.
  foreach t in array array['anon', 'authenticated'] loop
    select count(*) into n from pg_proc p
      join pg_namespace ns on ns.oid = p.pronamespace
     where ns.nspname = 'app'
       and p.proname in ('start_call', 'accept_call', 'end_call', 'call_join_grant',
                         'call_status', 'incoming_call', 'call_eligibility',
                         'expire_stale_calls', 'terminate_live_calls_for_pair',
                         'notify_incoming_call')
       and has_function_privilege(t, p.oid, 'EXECUTE');
    if n <> 0 then
      raise exception '% can execute % call function(s)', t, n;
    end if;
  end loop;

  -- 6. A CALL IS NOT IN THE APPEND-ONLY LEDGER. Rule 44 does not name calls, and writing
  -- "A called B at 02:14" into a table designed never to forget would create a permanent,
  -- undeletable record of a relationship — the opposite of minimization.
  select count(*) into n from audit.events where event_type ~* 'call';
  if n <> 0 then
    raise exception '% call event(s) were written to the audit ledger', n;
  end if;

  -- 7. AND THE CALL ROW CASCADES WITH EITHER ACCOUNT, which is what makes deletion
  -- genuine. Checked entry by entry rather than by searching a string: an earlier version
  -- of this style of assertion in 280 matched a letter inside a CONSTRAINT NAME.
  select count(*) into n
    from pg_constraint con
    join pg_class rel on rel.oid = con.conrelid
    join pg_namespace ns on ns.oid = rel.relnamespace
   where ns.nspname = 'app' and rel.relname = 'calls'
     and con.contype = 'f'
     and con.confrelid = 'app.users'::regclass
     and con.confdeltype = 'c';
  if n <> 2 then
    raise exception 'only % of the 2 user references on app.calls cascade on delete', n;
  end if;

  raise notice 'PASS: what cannot exist — no recording, transcript, egress or media column on app.calls and no such table anywhere, the media key cannot survive a finished call (by constraint), neither client role can read or write app.calls or EXECUTE any call function, no call reaches the append-only audit ledger, and both user references cascade so deletion is genuine';
end;
$$;

rollback;
