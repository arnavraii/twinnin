-- 680_two_way_interest_and_request_gate.sql — 0137 (owner, 2026-12-10).
--
--   A. Discover checks "Interested in" BOTH ways: a subject who is not interested in the viewer's category is not
--      shown, and (positive control) is shown once they are, or once they state no preference.
--   B. No REQUEST until the profile essentials are complete (six in 0137; TEN since 0139 / CR-082, which adds height
--      and the three lifestyle answers — mandatory to PROVIDE, never to show; "Prefer not to say" is an answer): a Spark (like / invite_to_play) and joining Game Now
--      are refused with TWE01 `profile_essentials_incomplete`. A pass is NEVER refused. Each essential is checked on
--      its own, and each refusal has a positive control (rule 74).
--   C. The switch is append-only POLICY DATA (v4); the earlier versions are unchanged. Not client surface.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

-- An eligible synthetic person in CA-ON, with a name, a birth date, a gender identity and a matching category.
create or replace function pg_temp.person(p_ver uuid, p_name text, p_birth date, p_category text)
returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into auth.users (id, email) values (v, 'r680-' || v || '@twinnin-dev.invalid');
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  values (v, 'CA-ON', 'en-CA', 'eligible', now(), p_ver, (select version from policy.versions where id = p_ver),
          p_birth, 'America/Toronto');
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  values (v, p_name, p_birth, case p_category when 'women' then 'woman' else 'man' end, p_category);
  return v;
end $$;

create or replace function pg_temp.refused(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return 'allowed';
exception when others then
  return sqlstate || ' ' || sqlerrm;
end $$;

do $$
declare v_ver uuid; v_man uuid; v_woman uuid; v_bare uuid; v_r text; v_birth date;
begin
  select id into v_ver from policy.versions
   where jurisdiction_code = 'CA-ON' and effective_from <= now() order by version desc limit 1;
  if v_ver is null then
    v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  end if;

  -- ================================================================ A. two-way "Interested in"
  -- Both 97 years old, and each looks only for 97-year-olds: on a shared DEV database the feed then holds just them.
  v_birth := (current_date - interval '97 years 2 months')::date;
  v_man := pg_temp.person(v_ver, 'Ari', v_birth, 'men');
  v_woman := pg_temp.person(v_ver, 'Bea', v_birth, 'women');
  insert into app.profile_preferences (user_id, seeking_genders, age_min, age_max, max_distance_km)
  values (v_man, '{women}', 97, 97, 50), (v_woman, '{women}', 97, 97, 50);
  perform fixtures.finish_profile(v_man);
  perform fixtures.finish_profile(v_woman);
  perform app.set_user_location(v_man, 43.6532, -79.3832);
  perform app.set_user_location(v_woman, 43.6610, -79.3900);

  perform pg_temp.chk('A1 he wants women; she wants only WOMEN: she is NOT in his feed (her preference counts too)',
    not exists (select 1 from app.discovery_feed(v_man, 50) f where f.subject_id = v_woman));
  update app.profile_preferences set seeking_genders = '{men}' where user_id = v_woman;
  perform pg_temp.chk('A2 POSITIVE CONTROL: once she is interested in men, she IS in his feed',
    exists (select 1 from app.discovery_feed(v_man, 50) f where f.subject_id = v_woman));
  update app.profile_preferences set seeking_genders = '{}' where user_id = v_woman;
  perform pg_temp.chk('A3 no preference stated is "everyone": she stays in his feed',
    exists (select 1 from app.discovery_feed(v_man, 50) f where f.subject_id = v_woman));
  perform pg_temp.chk('A4 both directions pass: he IS in her feed (he wants women; she wants everyone)',
    exists (select 1 from app.discovery_feed(v_woman, 50) f where f.subject_id = v_man));

  -- ================================================================ B. the request gate
  -- He has all ten essentials (finish_profile sets "Looking for", height and lifestyle; a location cell; name, birth
  -- date, gender, prefs).
  perform pg_temp.chk('B1 POSITIVE CONTROL: with all ten essentials, the essentials are complete and he may send',
    (select complete from app.profile_essentials(v_man)) and app.may_send_requests(v_man));
  v_r := pg_temp.refused(format('select * from app.record_discovery_decision(%L, %L, %L)', v_man, v_woman, 'like'));
  perform pg_temp.chk('B2 POSITIVE CONTROL: his Spark is accepted', v_r = 'allowed', v_r);

  -- A bare person: name, birth date, gender — nothing else.
  v_bare := pg_temp.person(v_ver, 'Cy', (current_date - interval '30 years')::date, 'men');
  perform pg_temp.chk('B3 the essentials are reported fact by fact (no preferences, "Looking for", location, height '
                      'or lifestyle yet)',
    (select name_set and age_set and gender_set and not interested_in_set and not looking_for_set
            and not location_set and not height_set and not smoking_set and not drinking_set and not cannabis_set
            and not complete from app.profile_essentials(v_bare)));
  v_r := pg_temp.refused(format('select * from app.record_discovery_decision(%L, %L, %L)', v_bare, v_woman, 'like'));
  perform pg_temp.chk('B4 without the essentials, a Spark (like) is REFUSED with TWE01', v_r like 'TWE01%', v_r);
  v_r := pg_temp.refused(format('select * from app.record_discovery_decision(%L, %L, %L)',
                                v_bare, v_woman, 'invite_to_play'));
  perform pg_temp.chk('B5 ...and so is invite_to_play', v_r like 'TWE01%', v_r);
  v_r := pg_temp.refused(format('select * from app.record_discovery_decision(%L, %L, %L)', v_bare, v_woman, 'pass'));
  perform pg_temp.chk('B6 a PASS is never a request and is never refused', v_r = 'allowed', v_r);
  v_r := pg_temp.refused(format('select * from app.game_now_enter(%L, %L)', v_bare, 'would_you_rather'));
  perform pg_temp.chk('B7 joining Game Now is a request: REFUSED with TWE01', v_r like 'TWE01%', v_r);

  -- One essential at a time: each is required.
  insert into app.profile_preferences (user_id) values (v_bare);
  perform app.set_user_location(v_bare, 43.6532, -79.3832);
  perform pg_temp.chk('B8 "Looking for" alone missing still refuses',
    not app.may_send_requests(v_bare) and not (select looking_for_set from app.profile_essentials(v_bare)));
  perform app.set_profile_details(v_bare, '{"intent":"short_term"}'::jsonb);
  perform pg_temp.chk('B13 (0139) with "Looking for" but no height or lifestyle, he still may NOT send',
    not app.may_send_requests(v_bare)
    and (select looking_for_set and not height_set and not complete from app.profile_essentials(v_bare)));
  perform app.set_profile_details(v_bare,
    '{"intent":"short_term","smoking":"never","drinking":"never","cannabis":"never"}'::jsonb);
  perform pg_temp.chk('B14 (0139) height alone missing still refuses',
    not app.may_send_requests(v_bare)
    and (select not height_set and smoking_set and drinking_set and cannabis_set from app.profile_essentials(v_bare)));
  perform app.set_profile_details(v_bare,
    '{"intent":"short_term","height_cm":180,"drinking":"never","cannabis":"never"}'::jsonb);
  perform pg_temp.chk('B15 (0139) a lifestyle answer (smoking) alone missing still refuses',
    not app.may_send_requests(v_bare) and (select height_set and not smoking_set from app.profile_essentials(v_bare)));
  perform app.set_profile_details(v_bare,
    '{"intent":"short_term","height_cm":180,"smoking":"prefer_not_to_say","drinking":"prefer_not_to_say",'
    '"cannabis":"prefer_not_to_say"}'::jsonb);
  perform pg_temp.chk('B9 POSITIVE CONTROL: with height and "Prefer not to say" lifestyle answers, he may send',
    app.may_send_requests(v_bare));
  perform pg_temp.chk('B16 (0139) mandatory to PROVIDE, never to SHOW: none of the four is public by default',
    (select not (height_public or smoking_public or drinking_public or cannabis_public)
       from app.profile_details where user_id = v_bare));
  delete from app.user_location_cells where user_id = v_bare;
  perform pg_temp.chk('B10 the location alone missing refuses (a fact, never the cell)',
    not app.may_send_requests(v_bare));
  perform app.set_user_location(v_bare, 43.6532, -79.3832);
  v_r := pg_temp.refused(format('select * from app.record_discovery_decision(%L, %L, %L)', v_bare, v_woman, 'like'));
  perform pg_temp.chk('B11 POSITIVE CONTROL: complete again, his Spark is accepted', v_r = 'allowed', v_r);
  v_r := pg_temp.refused(format('select * from app.game_now_enter(%L, %L)', v_bare, 'would_you_rather'));
  perform pg_temp.chk('B12 POSITIVE CONTROL: and he may join Game Now', v_r = 'allowed', v_r);

  -- ================================================================ C. policy data, not code
  perform pg_temp.chk('C1 the current policy requires the essentials to send (v4)',
    (select require_essentials_to_send from policy.profile_requirements order by version desc limit 1));
  perform pg_temp.chk('C2 append-only: versions 1-3 are unchanged and did not require it',
    not exists (select 1 from policy.profile_requirements where version < 4 and require_essentials_to_send));
  perform pg_temp.chk('C3 v4 keeps "Looking for" NOT required for Discover (v3 stands: prompted, not blocking)',
    (select not require_intent from policy.profile_requirements where version = 4));
  perform pg_temp.chk('C4 no client role may execute the essentials or the gate',
    not has_function_privilege('authenticated', 'app.profile_essentials(uuid)', 'execute')
    and not has_function_privilege('authenticated', 'app.may_send_requests(uuid)', 'execute')
    and not has_function_privilege('anon', 'app.may_send_requests(uuid)', 'execute'));
end $$;

select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '680_two_way_interest_and_request_gate: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '680_two_way_interest_and_request_gate FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: "Interested in" holds both ways; no request without the ten essentials; a pass is never refused';
end $$;

rollback;
