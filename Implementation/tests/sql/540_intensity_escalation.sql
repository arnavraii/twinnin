-- 540_intensity_escalation.sql — functional completion (2026-11-25): migration 0109. FDD 5.9, M1 PL-23/24, TDD E2.
--
--   O. OFFER: not before a level is complete (provisional rounds_per_level), then offered to BOTH, from the current
--      level to the next. Positive control first: it IS offered once the rounds are done.
--   M. MUTUAL: one yes changes nothing; two yeses raise exactly one level, audited without any individual decision;
--      the next round is served at the new level.
--   P. PRIVACY (TDD E2): the answer is the constant 'recorded' whether it raised the level or not, and the other
--      participant's own offer is IDENTICAL before and after the first decision.
--   D. DECLINE: a no leaves the level, is final, and is never re-asked at that level.
--   C. CEILING: a level above min(comforts, jurisdiction ceilings) is never offered; Spicy is unreachable.
--   R. REFUSALS and GRANTS.
--
-- Fixture: suite 260's (comfort `flirty`, pair ceiling `chemistry`, eight Icebreaker prompts), plus Romantic prompts.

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


-- Romantic prompts, so a raised session has something to serve.
do $$
declare s uuid; i integer;
begin
  for i in 1..4 loop
    insert into app.prompt_sources
      (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
    values ('would_you_rather', 'romantic', 'binary', 'general', 'approved', now(), 'test')
    returning id into s;
    insert into app.prompt_option_slots (source_id, slot_index, option_key) values (s, 0, 'early'), (s, 1, 'late');
    insert into app.prompt_renderings (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
    values (s, 1, 'en-CA', 'Romantic ' || i || '?', 'reviewed', 'test', now());
    insert into app.prompt_option_renderings
      (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
    values (s, 1, 0, 'en-CA', 'Early', 'reviewed', 'test', now()),
           (s, 1, 1, 'en-CA', 'Late', 'reviewed', 'test', now());
  end loop;
end $$;

create or replace function pg_temp.start_session(p_x uuid, p_y uuid, p_match uuid)
returns uuid language plpgsql as $$
declare inv uuid; resp record;
begin
  select invitation_id into inv from app.invite_to_game(p_x, p_match, 'would_you_rather');
  select * into resp from app.respond_to_game_invitation(p_y, inv, true);
  perform app.set_session_ready(resp.session_id, p_x);
  perform app.set_session_ready(resp.session_id, p_y);
  return resp.session_id;
end $$;

create or replace function pg_temp.play_round(p_sess uuid, p_x uuid, p_y uuid)
returns app.intensity_level language plpgsql as $$
declare r record; lvl app.intensity_level;
begin
  select * into r from app.construct_game_round(p_sess, p_x);
  select ps.intensity_level into lvl from app.game_rounds gr join app.prompt_sources ps on ps.id = gr.source_id
   where gr.session_id = p_sess and gr.round_index = r.round_index;
  perform app.submit_answer(p_sess, r.round_index, p_x, 'early');
  perform app.submit_answer(p_sess, r.round_index, p_y, 'late');
  return lvl;
end $$;

do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  s1 uuid; s2 uuid; st record; st_b_before record; st_b_after record; o1 text; o2 text; v_err text;
  lvl app.intensity_level; n integer;
begin
  -- ================================================================ O. offer
  s1 := pg_temp.start_session(a, b, (select v from fx where k = 'match_ab'));
  select * into st from app.escalation_state(s1, a);
  perform pg_temp.chk('O1 not offered before any round', not st.offered and st.from_level = 'icebreaker');
  perform pg_temp.play_round(s1, a, b);
  perform pg_temp.play_round(s1, a, b);
  select * into st from app.escalation_state(s1, a);
  perform pg_temp.chk('O2 not offered after 2 rounds (rounds_per_level = 3)', not st.offered,
    (select rounds_per_level::text from policy.escalation_settings));
  perform pg_temp.play_round(s1, a, b);
  select * into st from app.escalation_state(s1, a);
  perform pg_temp.chk('O3 POSITIVE CONTROL: offered to A after the level is complete, icebreaker -> romantic',
    st.offered and st.from_level = 'icebreaker' and st.to_level = 'romantic');
  select * into st_b_before from app.escalation_state(s1, b);
  perform pg_temp.chk('O4 ...and to B, identically', st_b_before.offered and st_b_before.to_level = 'romantic');
  -- AMENDED 2026-11-26 (rule 58): the product owner APPROVED rounds_per_level = 3 (M11-H decision 2), and 0113 moved
  -- the row from provisional to approved with the decision recorded. What this check protects is unchanged: the
  -- value is POLICY DATA with its decision beside it, never a constant in a function. It now asserts the approved
  -- state instead of the provisional one it replaced.
  perform pg_temp.chk('O5 the setting is policy data, approved by a recorded decision',
    (select not provisional and review_due is not null and decision_ref like '%2026-11-26%'
       from policy.escalation_settings));

  -- ================================================================ M / P. one yes, then two
  o1 := app.record_escalation(s1, a, 'icebreaker', true);
  perform pg_temp.chk('M1 one yes changes nothing', (select intensity_level from app.game_sessions where id = s1) = 'icebreaker');
  select * into st_b_after from app.escalation_state(s1, b);
  perform pg_temp.chk('P1 B''s offer is IDENTICAL before and after A decided (no disclosure)',
    row(st_b_after.offered, st_b_after.from_level, st_b_after.to_level)
      is not distinct from row(st_b_before.offered, st_b_before.from_level, st_b_before.to_level));
  select * into st from app.escalation_state(s1, a);
  perform pg_temp.chk('M2 A is not asked again once decided', not st.offered);
  o2 := app.record_escalation(s1, b, 'icebreaker', true);
  perform pg_temp.chk('P2 the answer is the SAME constant whether it raised the level or not', o1 = 'recorded' and o2 = 'recorded');
  perform pg_temp.chk('M3 two yeses raise exactly one level', (select intensity_level from app.game_sessions where id = s1) = 'romantic');
  perform pg_temp.chk('M4 the new level starts counting from the rounds done (3)',
    (select level_since_round from app.game_sessions where id = s1) = 3);
  perform pg_temp.chk('M5 audited as a raise, with the policy versions and NO individual decision',
    exists (select 1 from audit.events where event_type = 'game.intensity_raised' and subject_id = s1::text
              and actor_id is null and after_state ? 'policy_a_version'
              and not (after_state::text ~* ('"raise"|' || a::text || '|' || b::text))));
  -- M6 WAS WRONG IN ITS FIRST DRAFT (rule 58). It expected the next round's prompt to BE Romantic. Under the approved
  -- M7 servability rule (0030) a session's level is a CEILING for prompts — `intensity_level <= session level`,
  -- chosen at random — so a raised session may still draw an Icebreaker prompt. What the raise changes is which
  -- prompts are SERVABLE, and that is what is asserted, with its paired control.
  perform pg_temp.chk('M6 the raise makes Romantic prompts servable to this session (none were before)',
    exists (select 1 from app.servable_prompt_sources('would_you_rather', 'romantic', app.session_required_locales(a, b)) x
              join app.prompt_sources ps on ps.id = x.source_id where ps.intensity_level = 'romantic')
      and not exists (select 1 from app.servable_prompt_sources('would_you_rather', 'icebreaker', app.session_required_locales(a, b)) x
              join app.prompt_sources ps on ps.id = x.source_id where ps.intensity_level = 'romantic'));
  lvl := pg_temp.play_round(s1, a, b);
  perform pg_temp.chk('M6b a round is still constructed and played after the raise', lvl in ('icebreaker', 'romantic'),
    coalesce(lvl::text, 'none'));
  select * into st from app.escalation_state(s1, a);
  perform pg_temp.chk('M7 the next level is not offered until another level is complete', not st.offered);
  perform pg_temp.chk('M8 the same answer again is idempotent', app.record_escalation(s1, a, 'icebreaker', true) = 'recorded');
  begin perform app.record_escalation(s1, a, 'icebreaker', false); v_err := null;
  exception when check_violation then v_err := 'final'; end;
  perform pg_temp.chk('M9 a different answer is refused: final once recorded', v_err = 'final');
  begin update app.escalation_decisions set raise = false where session_id = s1; v_err := null;
  exception when check_violation then v_err := 'final'; end;
  perform pg_temp.chk('M10 ...even by a direct update', v_err = 'final');

  -- ================================================================ D. decline
  s2 := pg_temp.start_session(c, d, (select v from fx where k = 'match_cd'));
  perform pg_temp.play_round(s2, c, d); perform pg_temp.play_round(s2, c, d); perform pg_temp.play_round(s2, c, d);
  o1 := app.record_escalation(s2, c, 'icebreaker', true);
  o2 := app.record_escalation(s2, d, 'icebreaker', false);
  perform pg_temp.chk('D1 a yes and a no: the level stays', (select intensity_level from app.game_sessions where id = s2) = 'icebreaker');
  perform pg_temp.chk('D2 the yes-sayer got the SAME constant as everyone else', o1 = 'recorded' and o2 = 'recorded');
  perform pg_temp.chk('D3 neither is asked again at this level',
    not (select offered from app.escalation_state(s2, c)) and not (select offered from app.escalation_state(s2, d)));
  perform pg_temp.chk('D4 nothing about the decline reaches the audit ledger',
    not exists (select 1 from audit.events where subject_id = s2::text and event_type like '%escalat%'
                  or (event_type = 'game.intensity_raised' and subject_id = s2::text)));
  lvl := pg_temp.play_round(s2, c, d);
  perform pg_temp.chk('D5 play continues at the current level, no penalty', lvl = 'icebreaker');

end $$;

-- C. CEILING, in its own block with its own session.
do $$
declare
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  m uuid := (select v from fx where k = 'match_cd'); s3 uuid; st record; v_err text;
begin
  update app.game_sessions set status = 'complete', completed_at = now()
   where user_lo = least(c, d) and user_hi = greatest(c, d) and status = 'active';
  update app.users set comfort_ceiling = 'icebreaker' where id = d;
  s3 := pg_temp.start_session(c, d, m);
  perform pg_temp.play_round(s3, c, d); perform pg_temp.play_round(s3, c, d); perform pg_temp.play_round(s3, c, d);
  select * into st from app.escalation_state(s3, c);
  perform pg_temp.chk('C1 a level above one person''s comfort is NEVER offered (rule 15)', not st.offered);
  begin perform app.record_escalation(s3, c, 'icebreaker', true); v_err := null;
  exception when invalid_parameter_value then v_err := 'refused'; end;
  perform pg_temp.chk('C2 ...and a decision for it is refused', v_err = 'refused');
  perform pg_temp.chk('C3 Spicy is never reachable: no comfort may be spicy',
    app.next_intensity('chemistry') = 'spicy'
      and not exists (select 1 from app.users where comfort_ceiling = 'spicy'));
  perform pg_temp.chk('C4 there is no level above spicy', app.next_intensity('spicy') is null);

  -- ================================================================ R. refusals and grants
  begin perform app.escalation_state(s3, (select v from fx where k = 'a')); v_err := null;
  exception when no_data_found then v_err := 'refused'; end;
  perform pg_temp.chk('R1 a non-participant is refused, as no such session', v_err = 'refused');
  perform pg_temp.chk('R2 RLS is on, with an own-row select policy only',
    (select relrowsecurity from pg_class where oid = 'app.escalation_decisions'::regclass)
      and (select count(*) from pg_policies where schemaname = 'app' and tablename = 'escalation_decisions') = 1);
  perform pg_temp.chk('R3 no client role may execute any 0109 function', not exists (
    select 1 from unnest(array['app.escalation_state(uuid,uuid)',
                               'app.record_escalation(uuid,uuid,app.intensity_level,boolean)',
                               'app.next_intensity(app.intensity_level)',
                               'app.session_reachable_now(app.game_sessions)',
                               'app.session_completed_rounds(app.game_sessions)',
                               'app.escalation_decision_final()']) f,
                  unnest(array['anon', 'authenticated', 'public']) rl
     where has_function_privilege(rl, f::regprocedure, 'execute')));
  perform pg_temp.chk('R4 classified personal, exported as the person''s OWN rows only',
    exists (select 1 from privacy.table_inventory where table_name = 'app.escalation_decisions' and personal)
      and exists (select 1 from privacy.export_rules where table_name = 'app.escalation_decisions'
                    and mode = 'own_rows' and own_filter = 't.user_id = $1'));
end $$;

select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '540_intensity_escalation: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 or (select count(*) from t) < 31 then
    raise exception '540_intensity_escalation FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: escalation is private, bilateral, ceilinged and final';
end $$;

rollback;
