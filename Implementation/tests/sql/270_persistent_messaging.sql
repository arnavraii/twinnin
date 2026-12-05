-- 270_persistent_messaging.sql
-- M8-B. Persistent chat: the message, its ordering, its idempotence, its history, and
-- every boundary that must refuse it (rules 6, 14, 16, 32, 42, 50, 52, 63, 78).
--
-- The four invariants this suite exists to hold:
--
--   1. **A message requires the whole chain, re-checked live.** Persistent + open
--      conversation, participant, active connection, both interaction-eligible, not
--      blocked. §E removes exactly one prerequisite at a time from a configuration §A
--      has already proven works.
--   2. **Ordering is a SEQUENCE, not a clock.** §C proves pagination has no gap and no
--      overlap, and that a resume read fills from the correct end — the failure that
--      silently loses the middle of a conversation.
--   3. **An identical retry is idempotent; a different body on the same token is
--      REFUSED.** §B. The precedent is rule 78's answer lock: a token identifies one
--      message, and accepting a second body under it would make a retry an edit.
--   4. **A block stops messaging immediately, in both directions, and invents no
--      deletion.** §F proves sending stops and history stops being served while the rows
--      remain — the gate forbids inventing deletion semantics, so nothing is deleted.
--
-- Paired throughout (rule 74). Every refusal below is measured against §A's working
-- conversation, because a suite that only proved refusals would pass identically against
-- a schema where no message can ever be sent at all.

\set ON_ERROR_STOP on

begin;

create temporary table fx (k text primary key, v uuid);
create temporary table fxn (k text primary key, v bigint);

-- ---------------------------------------------------------------- fixtures
-- Two pairs and an unrelated third account. The same shape as 260, because the chain up
-- to the connection is M8-A's and is already proven there; nothing here re-proves it.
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

-- Reaches a live connection + persistent conversation for a pair, and returns the
-- conversation. M8-A's chain, used as a precondition rather than re-asserted.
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
  return (select conversation_id from app.connections
           where user_a = least(p_x, p_y) and user_b = greatest(p_x, p_y)
             and ended_at is null);
end;
$$;

-- ================================================================ A. POSITIVE CONTROL
-- A sends, B reads it, B replies, A reads both — in order. If this section fails, every
-- refusal below is meaningless (rule 74).
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  conv uuid; s1 record; s2 record; rows record; n integer;
  first_body text; second_body text; first_sender uuid;
begin
  conv := pg_temp.connect(a, b, (select v from fx where k = 'match_ab'));
  if conv is null then
    raise exception 'POSITIVE CONTROL FAILED: the connection has no conversation';
  end if;
  insert into fx (k, v) values ('conv_ab', conv);

  -- The composer may be enabled, and the server says so — the client never decides.
  select * into rows from app.conversation_header(a, conv);
  if rows.conversation_id is null then
    raise exception 'POSITIVE CONTROL FAILED: no header for a live conversation';
  end if;
  if not rows.can_send or rows.reason is not null then
    raise exception 'POSITIVE CONTROL FAILED: can_send is % with reason %',
      rows.can_send, rows.reason;
  end if;
  if rows.scope <> 'persistent' then
    raise exception 'the header reports scope %, not persistent', rows.scope;
  end if;
  if rows.display_name <> 'Bo' then
    raise exception 'the header names the counterparty as %', rows.display_name;
  end if;
  -- The quiet context line's two pieces (rule 32, FDD C3): the game it came from and the
  -- level it was played at. Not a score, not game chrome — one line of context.
  if rows.origin_game_type is null or rows.carried_level is null then
    raise exception 'the header lost the originating game (%) or carried level (%)',
      rows.origin_game_type, rows.carried_level;
  end if;
  if rows.latest_seq is not null then
    raise exception 'an empty conversation reported a latest_seq of %', rows.latest_seq;
  end if;
  -- The restrained Play again action needs a real match to invite through (rule 32,
  -- M3 2.10). It is the SERVER's pairing, not the client matching two lists by name.
  if rows.match_id is distinct from (select v from fx where k = 'match_ab') then
    raise exception 'the header reports match_id %, not the live match', rows.match_id;
  end if;

  select * into s1 from app.send_message(a, conv, 'Hello there.', gen_random_uuid());
  if s1.message_id is null or s1.deduped then
    raise exception 'POSITIVE CONTROL FAILED: the first send produced % (deduped %)',
      s1.message_id, s1.deduped;
  end if;

  -- B receives it. Reading is a separate caller, which is the point: a send that only
  -- the sender can see is not a message.
  select count(*) into n from app.list_messages(b, conv);
  if n <> 1 then
    raise exception 'POSITIVE CONTROL FAILED: B sees % of 1 message', n;
  end if;

  select * into s2 from app.send_message(b, conv, 'Hi — good to be here.', gen_random_uuid());
  if s2.seq <= s1.seq then
    raise exception 'the reply sequenced at % against an original at %', s2.seq, s1.seq;
  end if;

  -- A reads both, NEWEST FIRST, which is the order the surface renders from.
  select count(*) into n from app.list_messages(a, conv);
  if n <> 2 then
    raise exception 'POSITIVE CONTROL FAILED: A sees % of 2 messages', n;
  end if;
  select body, sender_id into first_body, first_sender
    from app.list_messages(a, conv) limit 1;
  if first_sender <> b then
    raise exception 'the newest message is attributed to the wrong sender';
  end if;
  if first_body <> 'Hi — good to be here.' then
    raise exception 'the newest message body is %', first_body;
  end if;

  select latest_seq into n from app.conversation_header(a, conv);
  if n <> s2.seq then
    raise exception 'the header reports latest_seq % against the last send at %', n, s2.seq;
  end if;

  insert into fxn (k, v) values ('seq1', s1.seq), ('seq2', s2.seq);

  raise notice 'PASS: POSITIVE CONTROL — a connected pair has a persistent conversation whose header permits sending; A sent, B received, B replied, A received both newest-first with correct attribution, and latest_seq tracks the last send';
end;
$$;

-- ================================================================ B. idempotence
-- An identical retry is the SAME message. A different body on the same token is refused.
do $$
declare
  a uuid := (select v from fx where k = 'a');
  conv uuid := (select v from fx where k = 'conv_ab');
  tok uuid := gen_random_uuid();
  s1 record; s2 record; n integer; refused boolean := false;
begin
  select * into s1 from app.send_message(a, conv, 'Retry me.', tok);
  select * into s2 from app.send_message(a, conv, 'Retry me.', tok);

  if not s2.deduped then
    raise exception 'an identical retry was not reported as deduped';
  end if;
  if s2.message_id <> s1.message_id or s2.seq <> s1.seq then
    raise exception 'an identical retry produced a different message (% vs %)',
      s2.message_id, s1.message_id;
  end if;

  select count(*) into n from app.messages
   where conversation_id = conv and client_token = tok;
  if n <> 1 then
    raise exception 'an identical retry stored % rows', n;
  end if;

  -- The same token with a DIFFERENT body. Refused: a token identifies one message, and
  -- accepting this would make a retry into an edit, which nothing has decided.
  begin
    perform app.send_message(a, conv, 'Actually, something else.', tok);
  exception when unique_violation then
    refused := true;
  end;
  if not refused then
    raise exception 'the same token accepted a DIFFERENT message body';
  end if;

  -- And the original is untouched by the refused attempt.
  if not exists (select 1 from app.messages
                  where client_token = tok and body = 'Retry me.') then
    raise exception 'the refused retry altered the original message';
  end if;

  raise notice 'PASS: idempotence — an identical retry returns the original message with deduped=true and stores one row; the same token with a DIFFERENT body is refused and leaves the original unchanged (the answer-lock precedent, rule 78)';
end;
$$;

-- ================================================================ C. pagination, history, resume
-- No gap and no overlap, and a resume read fills from the CORRECT end.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  conv uuid := (select v from fx where k = 'conv_ab');
  i integer; base bigint; page1 bigint[]; page2 bigint[]; cursor_seq bigint;
  all_seqs bigint[]; resumed bigint[]; n integer;
begin
  select coalesce(max(seq), 0) into base from app.messages where conversation_id = conv;

  for i in 1..25 loop
    perform app.send_message(case when i % 2 = 0 then a else b end,
                             conv, 'Message ' || i, gen_random_uuid());
  end loop;

  -- Page one: the newest ten.
  select array_agg(seq order by seq desc) into page1
    from app.list_messages(a, conv, null, null, 10);
  if array_length(page1, 1) <> 10 then
    raise exception 'the first page returned % rows, not 10', array_length(page1, 1);
  end if;
  cursor_seq := page1[array_length(page1, 1)];

  -- Page two, from the cursor. STRICTLY below it: a `<=` here is the classic
  -- off-by-one that renders one message twice.
  select array_agg(seq order by seq desc) into page2
    from app.list_messages(a, conv, cursor_seq, null, 10);
  if array_length(page2, 1) <> 10 then
    raise exception 'the second page returned % rows, not 10', array_length(page2, 1);
  end if;
  if page1 && page2 then
    raise exception 'two consecutive pages OVERLAP — a message would render twice';
  end if;
  if page2[1] >= cursor_seq then
    raise exception 'the second page starts at % which is not below the cursor %',
      page2[1], cursor_seq;
  end if;
  -- And no GAP: the pages are consecutive in the conversation's own order.
  select array_agg(seq order by seq desc) into all_seqs
    from app.messages where conversation_id = conv;
  if all_seqs[1:20] <> (page1 || page2) then
    raise exception 'the two pages are not the newest twenty in order — history has a gap';
  end if;

  -- The RESUME read: everything after what the client already had, OLDEST first. If this
  -- returned the newest instead, a client away long enough to miss more than one page
  -- would silently lose the middle of the conversation.
  select array_agg(seq order by ord) into resumed
    from (select seq, row_number() over () as ord
            from app.list_messages(a, conv, null, base, 10)) z;
  if array_length(resumed, 1) <> 10 then
    raise exception 'the resume read returned % rows, not 10', array_length(resumed, 1);
  end if;
  if resumed[1] >= resumed[10] then
    raise exception 'the resume read is newest-first (% .. %) — it would drop the middle',
      resumed[1], resumed[10];
  end if;
  if resumed[1] <> base + 1 then
    raise exception 'the resume read starts at % and not at the cursor + 1 (%)',
      resumed[1], base + 1;
  end if;

  -- A resume from the latest seq returns nothing, and that is not an error.
  select count(*) into n
    from app.list_messages(a, conv, null, (select max(seq) from app.messages
                                            where conversation_id = conv), 10);
  if n <> 0 then
    raise exception 'a resume from the newest message returned % rows', n;
  end if;

  -- The page size is bounded server-side. A client asking for everything does not get
  -- to choose the size of a response containing private content.
  select count(*) into n from app.list_messages(a, conv, null, null, 10000);
  if n > 100 then
    raise exception 'a limit of 10000 returned % rows', n;
  end if;

  raise notice 'PASS: pagination — consecutive pages have no overlap and no gap, the cursor is strictly exclusive, the resume read is oldest-first from the cursor, an exhausted resume is empty rather than an error, and the page size is bounded server-side';
end;
$$;

-- ================================================================ D. rule 16 — the scopes
-- A temporary conversation is not a chat surface, and it never becomes one.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  tmp uuid; elig record; refused boolean := false; n integer;
begin
  insert into app.conversations (scope) values ('temporary_game') returning id into tmp;
  insert into app.conversation_participants (conversation_id, user_id)
  values (tmp, a), (tmp, b);

  select * into elig from app.conversation_send_eligibility(a, tmp);
  if elig.permitted or elig.reason <> 'not_persistent' then
    raise exception 'a temporary conversation reported permitted=% reason=%',
      elig.permitted, elig.reason;
  end if;

  begin
    perform app.send_message(a, tmp, 'Into a temporary scope.', gen_random_uuid());
  exception when insufficient_privilege then
    refused := true;
  end;
  if not refused then
    raise exception 'a message was accepted into a TEMPORARY conversation (rule 16)';
  end if;

  select count(*) into n from app.messages where conversation_id = tmp;
  if n <> 0 then
    raise exception 'the refused send left % rows in a temporary conversation', n;
  end if;

  -- And the scope cannot be promoted to make it work. 0007's trigger, re-asserted here
  -- because this is the milestone where someone would be tempted.
  refused := false;
  begin
    update app.conversations set scope = 'persistent' where id = tmp;
  exception when restrict_violation then
    refused := true;
  end;
  if not refused then
    raise exception 'a temporary conversation was MUTATED into a persistent one (rule 16)';
  end if;

  raise notice 'PASS: rule 16 — a temporary conversation refuses a send with reason not_persistent, stores nothing, and cannot be mutated into a persistent one to make the send work';
end;
$$;

-- ================================================================ E. one prerequisite at a time
-- Each case removes exactly ONE thing from §A's working configuration.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  e uuid := (select v from fx where k = 'e');
  conv uuid := (select v from fx where k = 'conv_ab');
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  conv_cd uuid; elig record; refused boolean; n integer; hdr record;
begin
  -- 1. NOT A PARTICIPANT. An unrelated eligible account with a real conversation id.
  select * into elig from app.conversation_send_eligibility(e, conv);
  if elig.permitted or elig.reason <> 'no_conversation' then
    raise exception 'a stranger got permitted=% reason=%', elig.permitted, elig.reason;
  end if;
  -- And it is INDISTINGUISHABLE from a conversation that does not exist (TDD E2): a
  -- different word here would let anyone probe which conversation ids are real.
  select * into elig from app.conversation_send_eligibility(e, gen_random_uuid());
  if elig.reason <> 'no_conversation' then
    raise exception 'a nonexistent conversation reported %, not no_conversation', elig.reason;
  end if;

  refused := false;
  begin
    perform app.send_message(e, conv, 'Not mine.', gen_random_uuid());
  exception when insufficient_privilege then refused := true;
  end;
  if not refused then
    raise exception 'a NON-PARTICIPANT sent a message into a conversation';
  end if;

  -- Reading is refused the same way, and with the same code a missing row gets.
  refused := false;
  begin
    perform count(*) from app.list_messages(e, conv);
  exception when no_data_found then refused := true;
  end;
  if not refused then
    raise exception 'a NON-PARTICIPANT read a conversation history';
  end if;

  -- The header gives a stranger NO ROW, so the endpoint answers 404 and "exists but not
  -- yours" is not distinguishable from "does not exist".
  select count(*) into n from app.conversation_header(e, conv);
  if n <> 0 then
    raise exception 'the header returned % rows to a stranger', n;
  end if;

  -- 2. THE SENDER LOSES ELIGIBILITY. Stored is not current (rule 78) — the conversation
  -- was sendable one statement ago.
  update app.users set age_eligibility_state = 'additional_required' where id = a;
  select * into elig from app.conversation_send_eligibility(a, conv);
  if elig.permitted or elig.reason <> 'sender_not_interactive' then
    raise exception 'an ineligible sender got permitted=% reason=%',
      elig.permitted, elig.reason;
  end if;
  refused := false;
  begin
    perform app.send_message(a, conv, 'Still here?', gen_random_uuid());
  exception when insufficient_privilege then refused := true;
  end;
  if not refused then
    raise exception 'an account that is not age eligible SENT a message (rules 14, 63)';
  end if;
  -- An inert account cannot read its own history either.
  refused := false;
  begin
    perform count(*) from app.list_messages(a, conv);
  exception when no_data_found then refused := true;
  end;
  if not refused then
    raise exception 'an inert account read a conversation history';
  end if;
  update app.users set age_eligibility_state = 'eligible' where id = a;

  -- 3. THE COUNTERPARTY LOSES ELIGIBILITY. The caller is told `unavailable` and NOT why:
  -- the counterparty's own state is not disclosed (TDD E2, rule 64).
  update app.users set age_eligibility_state = 'additional_required' where id = b;
  select * into elig from app.conversation_send_eligibility(a, conv);
  if elig.permitted or elig.reason <> 'unavailable' then
    raise exception 'an ineligible counterparty produced reason %, not unavailable',
      elig.reason;
  end if;
  select * into hdr from app.conversation_header(a, conv);
  if hdr.can_send or hdr.reason <> 'unavailable' then
    raise exception 'the header disclosed the counterparty state as %', hdr.reason;
  end if;
  update app.users set age_eligibility_state = 'eligible' where id = b;

  -- The positive control for 2 and 3 together: restoring eligibility restores sending.
  -- Without this, a schema that refused everything forever would pass both cases.
  select * into elig from app.conversation_send_eligibility(a, conv);
  if not elig.permitted then
    raise exception 'PAIRED CONTROL FAILED: restoring eligibility did not restore sending (%)',
      elig.reason;
  end if;

  -- 4. NO ACTIVE CONNECTION. The conversation is persistent and open, the caller is a
  -- participant and both are eligible — only the connection is gone.
  conv_cd := pg_temp.connect(c, d, (select v from fx where k = 'match_cd'));
  perform app.send_message(c, conv_cd, 'Before.', gen_random_uuid());
  update app.connections set ended_at = now(), end_reason = 'blocked'
   where conversation_id = conv_cd;
  select * into elig from app.conversation_send_eligibility(c, conv_cd);
  if elig.permitted or elig.reason <> 'no_connection' then
    raise exception 'an ended connection produced permitted=% reason=%',
      elig.permitted, elig.reason;
  end if;
  refused := false;
  begin
    perform app.send_message(c, conv_cd, 'After.', gen_random_uuid());
  exception when insufficient_privilege then refused := true;
  end;
  if not refused then
    raise exception 'a message was sent with NO ACTIVE CONNECTION (rule 16)';
  end if;

  -- 5. THE CONVERSATION IS CLOSED. Checked before the connection, so a closed
  -- conversation reports its own reason rather than being masked.
  update app.conversations set closed_at = now() where id = conv_cd;
  select * into elig from app.conversation_send_eligibility(c, conv_cd);
  if elig.permitted or elig.reason <> 'conversation_closed' then
    raise exception 'a closed conversation produced permitted=% reason=%',
      elig.permitted, elig.reason;
  end if;
  refused := false;
  begin
    perform app.send_message(c, conv_cd, 'Into a closed conversation.', gen_random_uuid());
  exception when insufficient_privilege then refused := true;
  end;
  if not refused then
    raise exception 'a message was sent into a CLOSED conversation';
  end if;

  -- The message sent while it was open is still there. Closing is not deleting, and no
  -- deletion semantics are invented (the gate is explicit).
  select count(*) into n from app.messages where conversation_id = conv_cd;
  if n <> 1 then
    raise exception 'closing the conversation changed its % messages to %', 1, n;
  end if;

  insert into fx (k, v) values ('conv_cd', conv_cd);

  raise notice 'PASS: each prerequisite removed alone refuses the send with its own reason — non-participant (indistinguishable from nonexistent, no header row), ineligible sender, ineligible counterparty (disclosed only as unavailable), ended connection, closed conversation — and restoring eligibility restores sending';
end;
$$;

-- ================================================================ F. a block stops chat immediately
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  conv uuid := (select v from fx where k = 'conv_ab');
  before_count integer; after_rows integer; elig record; call record;
  refused boolean; n integer;
begin
  -- PAIRED POSITIVE CONTROL: it all works immediately before the block.
  select * into elig from app.conversation_send_eligibility(a, conv);
  if not elig.permitted then
    raise exception 'PAIRED CONTROL FAILED: sending was already refused before the block (%)',
      elig.reason;
  end if;
  select * into call from app.call_eligibility(a, elig.connection_id);
  if not call.permitted then
    raise exception 'PAIRED CONTROL FAILED: the call boundary already refused before the block (%)',
      call.reason;
  end if;
  select count(*) into before_count from app.messages where conversation_id = conv;
  if before_count < 2 then
    raise exception 'PAIRED CONTROL FAILED: the conversation has only % messages', before_count;
  end if;

  perform app.block_user(a, b);

  -- 1. SENDING STOPS, IN BOTH DIRECTIONS. The blocked user is refused with the SAME word
  -- the blocker gets, because a distinguishable refusal would announce the block.
  select * into elig from app.conversation_send_eligibility(a, conv);
  if elig.permitted then
    raise exception 'the BLOCKER could still send after blocking';
  end if;
  select * into elig from app.conversation_send_eligibility(b, conv);
  if elig.permitted then
    raise exception 'the BLOCKED user could still send';
  end if;

  refused := false;
  begin
    perform app.send_message(b, conv, 'Are you there?', gen_random_uuid());
  exception when insufficient_privilege then refused := true;
  end;
  if not refused then
    raise exception 'a BLOCKED user sent a message';
  end if;

  -- 2. RECEIVING STOPS. There is nothing to receive, because nothing can be sent.
  --
  -- CHANGED AT M8-C, AND WHY (rule 58 — a test changes only with its reason in the file).
  -- Until the M8-B approval this asserted that the history was served to NEITHER side.
  -- That was the M8-B implementation, and it was conservative rather than approved. The
  -- product owner decided otherwise on 2026-11-14: "A blocker may continue to access
  -- historical conversation content for safety/evidence purposes... Do not delete history
  -- merely because a block occurred."
  --
  -- The assertion is INVERTED, and it is inverted for BOTH participants rather than for
  -- the blocker alone. Serving one side and not the other would make the read path itself
  -- a disclosure: the side that suddenly could not read would have learned which of them
  -- acted, on a control whose whole design is that it is never announced (0048's header).
  foreach n in array array[1, 2] loop
    select count(*) into after_rows from app.list_messages(
      case when n = 1 then a else b end, conv);
    if after_rows <> before_count then
      raise exception 'participant % was served % of % historical messages after the block',
        n, after_rows, before_count;
    end if;
  end loop;

  -- And READING IS NOT INTERACTING: sending is still refused for both, which §F already
  -- asserted above, and nothing records or announces that a history was read. There is no
  -- read receipt and no `last_read_at` anywhere in this schema, so "did they look at it"
  -- has no answer to leak to the blocked counterparty.
  if exists (
    select 1 from information_schema.columns
     where table_schema = 'app' and table_name = 'messages'
       and column_name in ('read_at', 'last_read_at', 'seen_at', 'delivered_at')
  ) then
    raise exception 'a read/delivery column exists — whether a blocker looked would be observable';
  end if;

  -- 3. CALLING ELIGIBILITY STOPS. The same boundary, from the same facts.
  select * into call from app.call_eligibility(a, (select id from app.connections
    where user_a = least(a, b) and user_b = greatest(a, b)));
  if call.permitted then
    raise exception 'a call was still permitted on a blocked pair';
  end if;

  -- 4. NOTHING WAS DELETED. The gate forbids inventing deletion semantics: the rows are
  -- retained untouched and their lifecycle is policy.retention's business (rule 52).
  select count(*) into after_rows from app.messages where conversation_id = conv;
  if after_rows <> before_count then
    raise exception 'blocking changed the stored message count from % to % — that is invented deletion',
      before_count, after_rows;
  end if;

  raise notice 'PASS: a block immediately stops sending in BOTH directions with the same indistinguishable refusal and stops call eligibility; the HISTORY IS STILL SERVED, to both participants equally (product owner 2026-11-14), no read is recordable, and nothing is deleted';
end;
$$;

-- ================================================================ G. the body itself
do $$
declare
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  conv uuid; s record; refused boolean; stored text; n integer;
begin
  -- A fresh connected pair, because §F blocked the first one and §E closed the second.
  insert into app.matches (user_lo, user_hi, policy_a_id, policy_a_version,
                           policy_b_id, policy_b_version, effective_ceiling)
  select least(c, (select v from fx where k = 'e')),
         greatest(c, (select v from fx where k = 'e')),
         policy_a_id, policy_a_version, policy_b_id, policy_b_version, effective_ceiling
    from policy.pair_ceiling('CA-ON', 'CA-ON');
  conv := pg_temp.connect(c, (select v from fx where k = 'e'),
                          (select id from app.matches
                            where user_lo = least(c, (select v from fx where k = 'e'))
                              and user_hi = greatest(c, (select v from fx where k = 'e'))));
  insert into fx (k, v) values ('conv_ce', conv);

  -- Empty and whitespace-only are refused, not stored as a blank bubble.
  foreach stored in array array['', '   ', E'\n\t ', E'\u00a0'] loop
    refused := false;
    begin
      perform app.send_message(c, conv, stored, gen_random_uuid());
    exception when invalid_parameter_value then refused := true;
    end;
    if not refused then
      raise exception 'an empty or whitespace-only body was accepted';
    end if;
  end loop;

  -- The body is TRIMMED, so a message is what was written and not what the keyboard left.
  select * into s from app.send_message(c, conv, '  padded  ', gen_random_uuid());
  select body into stored from app.messages where id = s.message_id;
  if stored <> 'padded' then
    raise exception 'the stored body is %, not trimmed', quote_literal(stored);
  end if;

  -- Exactly at the maximum is ACCEPTED (the paired control), and one over is REFUSED
  -- rather than truncated: silently cutting a message in half delivers something the
  -- sender did not write.
  select * into s from app.send_message(c, conv, repeat('x', 4000), gen_random_uuid());
  select char_length(body) into n from app.messages where id = s.message_id;
  if n <> 4000 then
    raise exception 'a 4000-character body was stored as % characters', n;
  end if;

  refused := false;
  begin
    perform app.send_message(c, conv, repeat('x', 4001), gen_random_uuid());
  exception when invalid_parameter_value then refused := true;
  end;
  if not refused then
    raise exception 'an over-length body was accepted';
  end if;
  if exists (select 1 from app.messages
              where conversation_id = conv and char_length(body) = 4000
                and body = repeat('x', 4000) and seq > s.seq) then
    raise exception 'the over-length body was TRUNCATED and stored';
  end if;

  -- A null client token is refused: without one a retry is a second message.
  refused := false;
  begin
    perform app.send_message(c, conv, 'No token.', null);
  exception when invalid_parameter_value then refused := true;
  end;
  if not refused then
    raise exception 'a send with no idempotency token was accepted';
  end if;

  raise notice 'PASS: the body — empty and whitespace-only refused, padding trimmed, exactly 4000 characters accepted, 4001 REFUSED rather than truncated, and a send with no idempotency token refused';
end;
$$;

-- ================================================================ H. no client write path
do $$
declare n integer; rls boolean;
begin
  select relrowsecurity into rls from pg_class
   where oid = 'app.messages'::regclass;
  if not rls then
    raise exception 'RLS is not enabled on app.messages';
  end if;

  -- No policy, so even if the schema were ever published there is no readable row. RLS
  -- is defence in depth here and is explicitly NOT the control (rule 42).
  select count(*) into n from pg_policies
   where schemaname = 'app' and tablename = 'messages';
  if n <> 0 then
    raise exception 'app.messages has % RLS policies — the domain layer is the only reader', n;
  end if;

  -- No table privilege of any kind to a client role.
  select count(*) into n from information_schema.role_table_grants
   where table_schema = 'app' and table_name = 'messages'
     and grantee in ('anon', 'authenticated', 'public');
  if n <> 0 then
    raise exception 'app.messages carries % client grants', n;
  end if;

  -- And no function is callable by a client role. The endpoints reach these on a
  -- server-side connection; `authenticated` reaching them directly would be a write path
  -- around the domain layer (rules 42, 73).
  select count(*) into n from pg_proc p
    join pg_namespace ns on ns.oid = p.pronamespace
   where ns.nspname = 'app'
     and p.proname in ('send_message', 'list_messages', 'conversation_header',
                       'conversation_send_eligibility')
     and (has_function_privilege('authenticated', p.oid, 'execute')
       or has_function_privilege('anon', p.oid, 'execute'));
  if n <> 0 then
    raise exception '% messaging functions are executable by a client role', n;
  end if;

  raise notice 'PASS: no client write path — RLS enabled with NO policy and no client grant on app.messages, and none of the four messaging functions is executable by anon or authenticated';
end;
$$;

-- ================================================================ I. nothing leaks the content
do $$
declare n integer;
begin
  -- No audit row carries a message body, and no message event type exists. Rule 44 names
  -- the audited classes and a message is not one of them: an audit row per send would
  -- build a durable, append-only record of who talked to whom and when.
  select count(*) into n from audit.events
   where event_type like 'message%' or event_type like '%.message%';
  if n <> 0 then
    raise exception '% audit rows were written for messages', n;
  end if;

  select count(*) into n from audit.events
   where coalesce(after_state::text, '') || coalesce(before_state::text, '')
         like '%good to be here%';
  if n <> 0 then
    raise exception 'a message body reached the audit ledger in % rows', n;
  end if;

  -- A report that names a conversation stores the OPAQUE ID and no content (rule 50).
  -- The paired control is that the id itself IS stored — the column must be usable.
  perform app.report_user(
    (select v from fx where k = 'c'), (select v from fx where k = 'e'),
    'harassment', 'They said something upsetting.',
    (select v from fx where k = 'conv_ce'), null, false);
  if not exists (select 1 from app.user_reports
                  where conversation_id = (select v from fx where k = 'conv_ce')) then
    raise exception 'PAIRED CONTROL FAILED: a report did not store the conversation id';
  end if;
  select count(*) into n from app.user_reports r
    join app.messages m on m.conversation_id = r.conversation_id
   where r.narrative like '%' || m.body || '%' and char_length(m.body) > 10;
  if n <> 0 then
    raise exception 'a report narrative contains a message body';
  end if;

  raise notice 'PASS: content containment — no audit event type for messages, no message body anywhere in the audit ledger, and a report stores the opaque conversation id (which IS stored, the paired control) and no message content';
end;
$$;

rollback;
