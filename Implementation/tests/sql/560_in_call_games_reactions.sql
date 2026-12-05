-- 560_in_call_games_reactions.sql — M11-H, product owner decisions 2026-11-26: migrations 0112-0113.
--
--   T. The four timings are APPROVED policy rows (no longer provisional).
--   I. IN-CALL GAMES: only on a CONNECTED call, through the ordinary invitation/session path; one invitation for two
--      taps; both people on the same server session; the call (state, media key) untouched; a stranger sees and can
--      do nothing; ending the call leaves the game resumable.
--   R. REACTIONS: the four approved keys only, only after the reveal, one per person per round, own-rows export.
--   N. GAME NOW PUSH: queued for both at pairing, naming nobody and no game, withdrawn at delivery for a person who
--      already answered or a card past its window.
--   G. No client role executes any new function.
--
-- Fixture: the same self-contained fixture as 540 (two pairs, Would You Rather prompts, one match per pair).


\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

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

-- ================================================================ T. approved timings
do $$
begin
  perform pg_temp.chk('T1 escalation timing approved: 3 rounds, no longer provisional',
    (select rounds_per_level = 3 and not provisional and decision_ref like '%2026-11-26%' from policy.escalation_settings));
  perform pg_temp.chk('T2 Game Now timings approved: 10 min, 45 s, 24 h, no longer provisional',
    (select pool_minutes = 10 and decide_seconds = 45 and repeat_block_hours = 24 and not provisional
       from policy.game_now_settings));
end $$;

-- ================================================================ I. in-call games
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c');
  conn uuid; call uuid; inv uuid; inv2 uuid; st record; resp record; key_before text; n integer;
  failed boolean;
begin
  conn := pg_temp.connect(a, b, (select v from fx where k = 'match_ab'));
  if conn is null then raise exception 'POSITIVE CONTROL FAILED: no connection'; end if;

  select call_id into call from app.start_call(a, conn, 'video');
  insert into fx values ('call_ab', call);

  -- RINGING is not a call you can play in.
  select * into st from app.call_game_state(a, call);
  perform pg_temp.chk('I1 a ringing call offers no game', st.available = false and st.session_id is null);

  perform app.accept_call(b, call);
  select e2ee_key into key_before from app.calls where id = call;

  -- POSITIVE CONTROL: connected, both interactive, a live match.
  select * into st from app.call_game_state(a, call);
  perform pg_temp.chk('I0 POSITIVE: a connected call offers a game, nothing pending yet',
    st.available and st.invitation_id is null and st.session_id is null);

  inv := app.invite_in_call(a, call, 'would_you_rather');
  perform pg_temp.chk('I2 the invitation is an ordinary one, recorded with its call',
    exists (select 1 from app.game_invitations where id = inv and call_id = call and status = 'pending'
              and inviter_id = a and invitee_id = b and game_type = 'would_you_rather'));

  inv2 := app.invite_in_call(b, call, 'guess_me');
  select count(*) into n from app.game_invitations i join app.matches m on m.id = i.match_id
   where m.id = (select v from fx where k = 'match_ab') and i.status = 'pending';
  perform pg_temp.chk('I3 both tapping gives ONE invitation, never two', inv2 = inv and n = 1);

  select * into st from app.call_game_state(b, call);
  perform pg_temp.chk('I4 the invitee sees it as theirs to answer',
    st.invitation_id = inv and st.invited_by_me = false and st.invitation_game = 'would_you_rather');
  select * into st from app.call_game_state(a, call);
  perform pg_temp.chk('I4b the inviter sees it as their own', st.invited_by_me = true);

  select * into resp from app.respond_to_game_invitation(b, inv, true);
  perform pg_temp.chk('I5 accepting starts a session in the call, at Icebreaker (rule 15)',
    exists (select 1 from app.game_sessions where id = resp.session_id and call_id = call
              and intensity_level = 'icebreaker' and status = 'active'));
  insert into fx values ('sess_ab', resp.session_id);

  select * into st from app.call_game_state(a, call);
  perform pg_temp.chk('I6 both people see the SAME session (synchronised by the server)',
    st.session_id = resp.session_id and st.session_game = 'would_you_rather'
      and (select session_id from app.call_game_state(b, call)) = resp.session_id);

  perform pg_temp.chk('I7 the call is untouched by the game: still connected, key unchanged',
    exists (select 1 from app.calls where id = call and state = 'connected' and e2ee_key = key_before));

  failed := false;
  begin
    perform app.invite_in_call(a, call, 'red_green_flag');
  exception when unique_violation then failed := true;
  end;
  perform pg_temp.chk('I8 a second game while one is active is refused', failed);

  select * into st from app.call_game_state(c, call);
  perform pg_temp.chk('I9 a stranger sees nothing', st.available = false and st.session_id is null);
  failed := false;
  begin
    perform app.invite_in_call(c, call, 'guess_me');
  exception when no_data_found then failed := true;
  end;
  perform pg_temp.chk('I10 a stranger cannot invite through someone else''s call', failed);
end $$;

-- ================================================================ R. reactions
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c');
  sess uuid := (select v from fx where k = 'sess_ab'); r record; failed boolean; out text;
begin
  perform app.set_session_ready(sess, a);
  perform app.set_session_ready(sess, b);
  perform app.construct_game_round(sess, a);
  perform app.submit_answer(sess, 0, a, (select option_key from app.prompt_option_slots s
                                           join app.game_rounds g on g.source_id = s.source_id
                                          where g.session_id = sess and g.round_index = 0 limit 1));

  failed := false;
  begin
    perform app.react_to_round(a, sess, 0, 'was_fun');
  exception when invalid_parameter_value then failed := true;
  end;
  perform pg_temp.chk('R1 no reaction before the reveal (only one answer in)', failed);
  select * into r from app.round_reactions_for(b, sess, 0);
  perform pg_temp.chk('R1b nothing to see before the reveal', r.mine is null and r.theirs is null);

  perform app.submit_answer(sess, 0, b, (select option_key from app.prompt_option_slots s
                                           join app.game_rounds g on g.source_id = s.source_id
                                          where g.session_id = sess and g.round_index = 0 limit 1));
  out := app.react_to_round(a, sess, 0, 'was_fun');
  select * into r from app.round_reactions_for(b, sess, 0);
  perform pg_temp.chk('R0 POSITIVE: after the reveal a reaction is recorded and the other person sees it',
    out = 'recorded' and r.theirs = 'was_fun' and r.mine is null);
  select * into r from app.round_reactions_for(a, sess, 0);
  perform pg_temp.chk('R2 the sender sees it as their own', r.mine = 'was_fun' and r.theirs is null);

  perform app.react_to_round(a, sess, 0, 'keep_going');
  perform pg_temp.chk('R3 changing a reaction replaces it — one per person per round',
    (select count(*) from app.round_reactions where session_id = sess and round_index = 0 and user_id = a) = 1
      and (select theirs from app.round_reactions_for(b, sess, 0)) = 'keep_going');

  failed := false;
  begin
    perform app.react_to_round(c, sess, 0, 'was_fun');
  exception when no_data_found then failed := true;
  end;
  perform pg_temp.chk('R4 a stranger cannot react to someone else''s game', failed);

  failed := false;
  begin
    perform app.react_to_round(a, sess, 0, 'thumbs_up'::app.round_reaction);
  exception when invalid_text_representation then failed := true;
  end;
  perform pg_temp.chk('R5 only the four approved reactions exist',
    failed and (select array_agg(e::text order by e::text) from unnest(enum_range(null::app.round_reaction)) e)
                 = array['keep_going', 'see_your_point', 'surprised', 'was_fun']);

  perform pg_temp.chk('R6 personal, own-rows export, RLS on, own-row policy only',
    exists (select 1 from privacy.table_inventory where table_name = 'app.round_reactions' and personal)
      and exists (select 1 from privacy.export_rules where table_name = 'app.round_reactions'
                    and mode = 'own_rows' and own_filter = 't.user_id = $1')
      and (select relrowsecurity from pg_class where oid = 'app.round_reactions'::regclass)
      and (select count(*) from pg_policies where schemaname = 'app' and tablename = 'round_reactions') = 1);
end $$;

-- The call ends; the game does not.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  call uuid := (select v from fx where k = 'call_ab'); sess uuid := (select v from fx where k = 'sess_ab');
  st record;
begin
  perform app.end_call(a, call);
  perform pg_temp.chk('I11 ending the call leaves the game active and resumable',
    exists (select 1 from app.game_sessions where id = sess and status = 'active'));
  select * into st from app.call_game_state(b, call);
  perform pg_temp.chk('I12 an ended call offers nothing', st.available = false and st.session_id is null);
end $$;

-- ================================================================ N. Game Now "player found"
do $$
declare
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  p1 uuid; p2 uuid; p3 uuid; lo uuid := least(c, d); hi uuid := greatest(c, d);
  delivered integer; suppressed_lo boolean; title_ok boolean;
begin
  insert into app.game_now_pairings (user_lo, user_hi, game_type, decide_by)
  values (lo, hi, 'guess_me', now() + interval '45 seconds') returning id into p1;
  perform pg_temp.chk('N0 POSITIVE: pairing queues a content-free push for BOTH people',
    (select count(*) from app.notifications where game_now_pairing_id = p1 and class = 'game_now.found') = 2);

  create temporary table claimed on commit drop as
    select * from app.claim_notifications(200, now() + interval '1 second');
  select count(*) into delivered from claimed where class = 'game_now.found';
  select bool_and(title not like '%Cy%' and title not like '%Di%' and body not like '%Cy%' and body not like '%Di%'
                  and title not ilike '%guess%' and body not ilike '%guess%')
    into title_ok from claimed where class = 'game_now.found';
  perform pg_temp.chk('N1 an open card is delivered to both, naming nobody and no game',
    delivered = 2 and title_ok);

  -- A second pairing: the lower one has ALREADY answered. Their push is withdrawn; the other person's is not.
  update app.game_now_pairings set state = 'closed' where id = p1;
  insert into app.game_now_pairings (user_lo, user_hi, game_type, decide_by)
  values (lo, hi, 'would_you_rather', now() + interval '45 seconds') returning id into p2;
  update app.game_now_pairings set lo_accept = true where id = p2;
  perform * from app.claim_notifications(200, now() + interval '2 seconds');
  select state = 'suppressed' into suppressed_lo from app.notifications
   where game_now_pairing_id = p2 and recipient_id = lo;
  perform pg_temp.chk('N2 a person who already answered gets no push; the other still does',
    suppressed_lo and (select state from app.notifications
                        where game_now_pairing_id = p2 and recipient_id = hi) = 'pending');

  -- Past its window: withdrawn for both, so a push never arrives after the moment it describes.
  update app.game_now_pairings set state = 'closed' where id = p2;
  insert into app.game_now_pairings (user_lo, user_hi, game_type, decide_by)
  values (lo, hi, 'guess_me', now() - interval '1 second') returning id into p3;
  perform * from app.claim_notifications(200, now() + interval '3 seconds');
  perform pg_temp.chk('N3 a card past its window is never pushed',
    (select bool_and(state = 'suppressed') from app.notifications where game_now_pairing_id = p3));

  perform pg_temp.chk('N4 the push template carries no {name} in any locale',
    not exists (select 1 from app.notification_templates where class = 'game_now.found'
                 and (title like '%{name}%' or coalesce(body, '') like '%{name}%'))
      and (select count(*) from app.notification_templates where class = 'game_now.found') = 3);
end $$;

-- ================================================================ G. grants
do $$
begin
  perform pg_temp.chk('G1 no client role may execute any 0113 function', not exists (
    select 1 from unnest(array['app.call_game_state(uuid,uuid)',
                               'app.invite_in_call(uuid,uuid,app.game_type)',
                               'app.connected_call_pair(uuid,uuid)',
                               'app.react_to_round(uuid,uuid,integer,app.round_reaction)',
                               'app.round_reactions_for(uuid,uuid,integer)',
                               'app.game_now_notify_found()',
                               'app.game_session_inherits_call()',
                               'app.claim_notifications(integer,timestamptz)']) f,
                  unnest(array['anon', 'authenticated', 'public']) rl
     where has_function_privilege(rl, f::regprocedure, 'execute')));
end $$;

select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '560_in_call_games_reactions: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 or (select count(*) from t) < 30 then
    raise exception '560_in_call_games_reactions FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: in-call games, reactions and the player-found push';
end $$;

rollback;
