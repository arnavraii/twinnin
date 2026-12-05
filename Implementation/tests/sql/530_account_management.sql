-- 530_account_management.sql — functional completion (2026-11-25): migration 0107.
--
--   U. UNMATCH ends the connection, the conversation, the match, pending invitations and unfinished
--      sessions for the pair. It records NO block, is audited, and gives one answer whether or not a
--      pairing existed. The positive control comes first: the pair really is connected before it is
--      unmatched.
--   B. BLOCKED ACCOUNTS: the blocker sees their own list, never who blocked them. Unblock removes only
--      the block row, restores nothing, is audited, and is idempotent.
--   L. LANGUAGE: a supported locale is stored; an unsupported one is refused by the constraint.
--   R. REGION STATUS: the person's own jurisdiction and release state.
--   C. COMFORT (0108): the person's own ceiling is stored and audited; Spicy is refused; no change, no audit.
--   P. OWN PROFILE (0108): the person's own editable fields.
--   G. GRANTS: no client role may execute any of these functions.
--
-- The fixture (two eligible pairs, a catalogue, play_to_completion) is suite 260's, copied verbatim.
-- Rules 6, 16, 44, 73, 78; FDD 5.4, 5.13, A2; M1 CN-13/14, SF-05, AC-07, AC-10.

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


do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  m_ab uuid := (select v from fx where k = 'match_ab');
  m_cd uuid := (select v from fx where k = 'match_cd');
  sess uuid; o text; conn app.connections; r record; v_err text; inv uuid; open_sess uuid; n integer;
begin
  -- ================================================================ U. unmatch
  sess := pg_temp.play_to_completion(a, b, m_ab);
  select outcome into o from app.record_keep_talking(sess, a, true);
  select outcome into o from app.record_keep_talking(sess, b, true);
  select * into conn from app.connections where user_a = least(a, b) and user_b = greatest(a, b);
  perform pg_temp.chk('U0 POSITIVE CONTROL: the pair is connected with an open conversation',
    o = 'mutual' and conn.ended_at is null
      and (select closed_at is null from app.conversations where id = conn.conversation_id));

  -- An open session and a pending invitation, so the suite can prove both are ended.
  select invitation_id into inv from app.invite_to_game(a, m_ab, 'would_you_rather');
  select * into r from app.respond_to_game_invitation(b, inv, true);
  open_sess := r.session_id;
  -- One live session or invitation per pair is the domain rule, so the pending invitation is a
  -- direct fixture row (rolled back), standing for one sent just before the session started.
  insert into app.game_invitations (match_id, inviter_id, invitee_id, game_type)
  values (m_ab, b, a, 'guess_me') returning id into inv;
  perform pg_temp.chk('U0b ...with an active session and a pending invitation',
    (select status from app.game_sessions where id = open_sess) = 'active'
      and (select status from app.game_invitations where id = inv) = 'pending');

  select * into r from app.unmatch(a, b);
  perform pg_temp.chk('U1 unmatch reports the connection and match ended', r.connection_ended and r.match_ended);
  select * into conn from app.connections where id = conn.id;
  perform pg_temp.chk('U2 the connection is ended as unmatched', conn.ended_at is not null and conn.end_reason = 'unmatched');
  perform pg_temp.chk('U3 its conversation is closed',
    (select closed_at is not null from app.conversations where id = conn.conversation_id));
  perform pg_temp.chk('U4 the match is ended as unmatched',
    (select ended_at is not null and end_reason = 'unmatched' from app.matches where id = m_ab));
  perform pg_temp.chk('U5 the unfinished session is ABANDONED, never completed',
    (select status from app.game_sessions where id = open_sess) = 'abandoned');
  perform pg_temp.chk('U6 the pending invitation is withdrawn',
    (select status from app.game_invitations where id = inv) = 'withdrawn');
  perform pg_temp.chk('U7 NO block is recorded in either direction',
    not exists (select 1 from app.user_blocks where (blocker_id, blocked_id) in ((a, b), (b, a))));
  perform pg_temp.chk('U8 audited in the same transaction, by the actor, about the subject',
    exists (select 1 from audit.events where event_type = 'connection.unmatched'
              and actor_id = a and subject_id = b::text));
  select * into r from app.unmatch(a, b);
  perform pg_temp.chk('U9 a repeat ends nothing and is not audited again',
    not r.connection_ended and not r.match_ended
      and (select count(*) from audit.events where event_type = 'connection.unmatched' and actor_id = a) = 1);
  select * into r from app.unmatch(a, c);
  perform pg_temp.chk('U10 a stranger gets the SAME answer as a finished pairing (no probing)',
    not r.connection_ended and not r.match_ended);
  select * into r from app.unmatch(a, gen_random_uuid());
  perform pg_temp.chk('U11 ...and so does a nonexistent id', not r.connection_ended and not r.match_ended);
  begin perform app.unmatch(a, a); v_err := null; exception when check_violation then v_err := 'refused'; end;
  perform pg_temp.chk('U12 nobody can unmatch themselves', v_err = 'refused');
  perform pg_temp.chk('U13 the other match (c, d) is untouched',
    (select ended_at is null from app.matches where id = m_cd));

  -- ================================================================ B. blocked accounts
  perform app.block_user(c, d);
  perform pg_temp.chk('B1 POSITIVE CONTROL: the blocker sees whom they blocked, by name',
    exists (select 1 from app.list_blocks(c) where user_id = d and display_name = 'Di'));
  perform pg_temp.chk('B2 the blocked person does NOT see who blocked them',
    not exists (select 1 from app.list_blocks(d)));
  perform pg_temp.chk('B3 the block ended the match (precondition for B5)',
    (select ended_at is not null from app.matches where id = m_cd));
  perform pg_temp.chk('B4 unblock answers true', app.unblock_user(c, d));
  perform pg_temp.chk('B5 unblock removes the block row and RESTORES NOTHING',
    not exists (select 1 from app.user_blocks where blocker_id = c and blocked_id = d)
      and (select ended_at is not null and end_reason = 'blocked' from app.matches where id = m_cd));
  perform pg_temp.chk('B6 unblock is audited', exists (select 1 from audit.events
    where event_type = 'safety.block_removed' and actor_id = c and subject_id = d::text));
  select count(*) into n from audit.events where event_type = 'safety.block_removed' and actor_id = c;
  perform pg_temp.chk('B7 a repeat is a no-op, not re-audited', app.unblock_user(c, d)
    and (select count(*) from audit.events where event_type = 'safety.block_removed' and actor_id = c) = n);
  perform app.block_user(d, c);
  perform app.unblock_user(c, d);
  perform pg_temp.chk('B8 one person cannot lift the OTHER person''s block',
    exists (select 1 from app.user_blocks where blocker_id = d and blocked_id = c));

  -- ================================================================ L. language
  -- The write is its own statement: a subquery in the SAME statement reads the snapshot taken
  -- before the function ran, and would report the old locale (the suite 500 InitPlan lesson).
  o := app.set_user_locale(a, 'fr-CA');
  perform pg_temp.chk('L1 POSITIVE CONTROL: fr-CA is stored', o = 'fr-CA'
    and (select locale from app.users where id = a) = 'fr-CA');
  begin perform app.set_user_locale(a, 'de-DE'); v_err := null; exception when check_violation then v_err := 'refused'; end;
  perform pg_temp.chk('L2 an unsupported locale is refused', v_err = 'refused');
  perform pg_temp.chk('L3 ...and the stored locale is unchanged', (select locale from app.users where id = a) = 'fr-CA');
  begin perform app.set_user_locale(gen_random_uuid(), 'en-CA'); v_err := null; exception when no_data_found then v_err := 'refused'; end;
  perform pg_temp.chk('L4 a nonexistent user is refused', v_err = 'refused');

  -- ================================================================ R. region status
  select * into r from app.account_settings(a);
  perform pg_temp.chk('R1 the person''s own jurisdiction, names and locale',
    r.jurisdiction_code = 'CA-ON' and r.jurisdiction_name_en is not null and r.jurisdiction_name_fr is not null
      and r.locale = 'fr-CA', coalesce(r.jurisdiction_code, 'none'));
  perform pg_temp.chk('R2 its release state is the policy row''s', r.release_state is not distinct from
    (select state from policy.jurisdiction_release where jurisdiction_code = 'CA-ON'));

  -- ================================================================ C. comfort (0108)
  perform pg_temp.chk('C0 the default comfort ceiling is NOT icebreaker in this fixture (flirty)',
    (select comfort_ceiling from app.users where id = b) = 'flirty');
  o := app.set_comfort_ceiling(b, 'romantic')::text;
  perform pg_temp.chk('C1 POSITIVE CONTROL: the person''s own ceiling is stored', o = 'romantic'
    and (select comfort_ceiling from app.users where id = b) = 'romantic');
  perform pg_temp.chk('C2 the change is audited with before and after', exists (select 1 from audit.events
    where event_type = 'consent.comfort_changed' and subject_id = b::text
      and before_state ->> 'comfort_ceiling' = 'flirty' and after_state ->> 'comfort_ceiling' = 'romantic'));
  perform app.set_comfort_ceiling(b, 'romantic');
  perform pg_temp.chk('C3 setting the same level is not audited again', (select count(*) from audit.events
    where event_type = 'consent.comfort_changed' and subject_id = b::text) = 1);
  begin perform app.set_comfort_ceiling(b, 'spicy'); v_err := null; exception when check_violation then v_err := 'refused'; end;
  perform pg_temp.chk('C4 Spicy is refused (FDD 5.9)', v_err = 'refused');
  perform pg_temp.chk('C5 ...and the ceiling is unchanged', (select comfort_ceiling from app.users where id = b) = 'romantic');

  -- ================================================================ P. own profile (0108)
  select * into r from app.own_profile(b);
  perform pg_temp.chk('P1 the person''s own editable fields', r.display_name = 'Bo' and r.gender_identity = 'man'
    and r.comfort_ceiling = 'romantic');

  -- ================================================================ G. grants
  perform pg_temp.chk('G1 no client role may execute any 0107/0108 function', not exists (
    select 1 from unnest(array['app.unmatch(uuid,uuid)', 'app.list_blocks(uuid)', 'app.unblock_user(uuid,uuid)',
                               'app.set_user_locale(uuid,text)', 'app.account_settings(uuid)',
                               'app.set_comfort_ceiling(uuid,app.intensity_level)', 'app.own_profile(uuid)']) f,
                  unnest(array['anon', 'authenticated', 'public']) rl
     where has_function_privilege(rl, f::regprocedure, 'execute')));
end $$;

select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '530_account_management: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '530_account_management FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: unmatch, blocked accounts, language and region status';
end $$;

rollback;
