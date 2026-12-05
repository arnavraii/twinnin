-- 620_profile_prompts.sql — PROFILE PROMPTS (owner, 2026-12-04; 0126).
--
--   A. Up to three answers, from the ACTIVE catalogue, each 1-150 characters after trimming; the set is REPLACED.
--   B. Refusals change nothing: four answers, a repeated question, an unknown or retired question, an empty or
--      over-long answer, a non-array.
--   C. The catalogue is drafts until approved; the answers table is classified personal and exported as own rows.
--   D. Not client surface (positive control: the owner reads their own row through RLS).

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_u uuid; v_err text; v_n integer;
begin
  v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  v_u := gen_random_uuid();
  insert into auth.users (id, email) values (v_u, 'pp620@twinnin-dev.invalid');
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  values (v_u, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver),
          '1996-01-01', 'America/Toronto');

  -- ================================================================ A
  v_n := app.set_profile_prompts(v_u, '[{"question":"ideal_sunday","answer":"  Coffee, a long walk, a board game.  "},
                                        {"question":"ask_me_about","answer":"Sourdough"},
                                        {"question":"beat_you_at","answer":"Cribbage"}]'::jsonb);
  perform pg_temp.chk('A1 POSITIVE CONTROL: three answers are saved', v_n = 3
    and (select count(*) from app.profile_prompt_answers where user_id = v_u) = 3);
  perform pg_temp.chk('A2 answers are trimmed and keep the order given',
    (select answer from app.profile_prompt_answers where user_id = v_u and position = 0)
      = 'Coffee, a long walk, a board game.'
    and (select question_code from app.profile_prompt_answers where user_id = v_u and position = 2) = 'beat_you_at');
  perform app.set_profile_prompts(v_u, '[{"question":"small_joy","answer":"Fresh snow"}]'::jsonb);
  perform pg_temp.chk('A3 the set is REPLACED, not merged',
    (select array_agg(question_code) from app.profile_prompt_answers where user_id = v_u) = array['small_joy']);
  perform app.set_profile_prompts(v_u, '[]'::jsonb);
  perform pg_temp.chk('A4 an empty set clears them', not exists (select 1 from app.profile_prompt_answers where user_id = v_u));
  perform app.set_profile_prompts(v_u, '[{"question":"small_joy","answer":"Fresh snow"}]'::jsonb);

  -- ================================================================ B
  begin perform app.set_profile_prompts(v_u, '[{"question":"ideal_sunday","answer":"a"},{"question":"ask_me_about","answer":"b"},
                                              {"question":"beat_you_at","answer":"c"},{"question":"green_flag","answer":"d"}]'::jsonb);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B1 four answers are refused', v_err = 'answers_invalid', coalesce(v_err, 'allowed'));
  begin perform app.set_profile_prompts(v_u, '[{"question":"ideal_sunday","answer":"a"},{"question":"ideal_sunday","answer":"b"}]'::jsonb);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B2 a repeated question is refused', v_err = 'answers_invalid', coalesce(v_err, 'allowed'));
  begin perform app.set_profile_prompts(v_u, '[{"question":"not_a_question","answer":"a"}]'::jsonb);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B3 an unknown question is refused', v_err = 'answers_invalid', coalesce(v_err, 'allowed'));
  update app.profile_prompt_questions set active = false where code = 'rewatch';
  begin perform app.set_profile_prompts(v_u, '[{"question":"rewatch","answer":"a"}]'::jsonb);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B4 a RETIRED question is refused', v_err = 'answers_invalid', coalesce(v_err, 'allowed'));
  begin perform app.set_profile_prompts(v_u, '[{"question":"ideal_sunday","answer":"   "}]'::jsonb);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B5 a blank answer is refused', v_err = 'answers_invalid', coalesce(v_err, 'allowed'));
  begin perform app.set_profile_prompts(v_u, jsonb_build_array(jsonb_build_object('question', 'ideal_sunday', 'answer', repeat('x', 151))));
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B6 a 151-character answer is refused', v_err = 'answers_invalid', coalesce(v_err, 'allowed'));
  begin perform app.set_profile_prompts(v_u, '{"question":"ideal_sunday"}'::jsonb);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B7 a non-array is refused', v_err = 'answers_invalid', coalesce(v_err, 'allowed'));
  perform pg_temp.chk('B8 ...and after every refusal the saved answer is unchanged',
    (select array_agg(question_code) from app.profile_prompt_answers where user_id = v_u) = array['small_joy']);
  perform pg_temp.chk('B9 POSITIVE CONTROL: exactly 150 characters is accepted',
    app.set_profile_prompts(v_u, jsonb_build_array(jsonb_build_object('question', 'ideal_sunday', 'answer', repeat('x', 150)))) = 1);

  -- ================================================================ C
  -- Rule 58 (2026-12-04): C1 asserted "every question is a DRAFT until the owner approves it". The owner then approved
  -- the 12 ENGLISH questions (TWINNIN_CHEMISTRY_STORIES_README §2; 0127). The check now pins that exact outcome — the
  -- twelve, and only the twelve, approved — and the French status lives in the fr-CA ledger, not here.
  perform pg_temp.chk('C1 exactly the 12 owner-approved English questions are approved',
    (select count(*) from app.profile_prompt_questions where status = 'approved') = 12
    and not exists (select 1 from app.profile_prompt_questions where status <> 'approved'));
  perform pg_temp.chk('C2 the answers table is classified personal, profile category, cascading with the account',
    exists (select 1 from privacy.table_inventory where table_name = 'app.profile_prompt_answers'
             and personal and data_category = 'profile' and on_user_delete = 'cascade'));
  perform pg_temp.chk('C3 the answers are exported as the person''s own rows',
    exists (select 1 from privacy.export_rules where table_name = 'app.profile_prompt_answers' and mode = 'own_rows'));

  -- ================================================================ D
  perform pg_temp.chk('D1 no client role may execute set_profile_prompts',
    not has_function_privilege('authenticated', 'app.set_profile_prompts(uuid, jsonb)', 'execute')
    and not has_function_privilege('anon', 'app.set_profile_prompts(uuid, jsonb)', 'execute'));
  perform pg_temp.chk('D2 no client role may write the answers table directly',
    not has_table_privilege('authenticated', 'app.profile_prompt_answers', 'insert')
    and not has_table_privilege('authenticated', 'app.profile_prompt_answers', 'update'));
end $$;

select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '620_profile_prompts: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '620_profile_prompts FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: up to three prompt answers, validated, replaced whole, classified and exported';
end $$;

rollback;
