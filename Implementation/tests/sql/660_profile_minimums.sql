-- 660_profile_minimums.sql — CR-075 (product owner's approved decision, 2026-12-05; 0131).
--
--   A. The minimums are POLICY DATA (6 public photos, 3 answers), append-only.
--   B. ONBOARDING counts approved + waiting photos; DISCOVER counts approved only. A profile reaches the feed only
--      with six APPROVED photos and three answers — and does (positive control, rule 74).
--   C. Dropping below the minimums (a removed photo, a removed answer) takes the profile out of the feed; restoring
--      them brings it back. A REJECTED photo never counts.
--   D. A Secret Spark never counts toward the six.
--   E. One definition: `app.profile_completeness` (the Discover and Game Now condition) agrees with the status.
--   F. Not client surface.
--   H. A claimed slot whose upload never happened is not a photo (0132).
--   I. A removed photo can always be replaced: a new photo takes the lowest free place (0133).
--   G. Finishing onboarding is recorded by the SERVER, only with the minimums met (waiting photos count), and is never
--      undone by later dropping below them.
--
-- Rules 6, 7, 45, 58, 74.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

select fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);

do $$
declare s uuid; v uuid; m uuid[] := '{}'; v_id uuid; r record; v_err text; v_spark uuid;
  three constant jsonb := '[{"question":"ideal_sunday","answer":"A long walk."},
    {"question":"ask_me_about","answer":"Sourdough."},{"question":"small_joy","answer":"Fresh snow."}]';
begin
  s := fixtures.seed_user('CA-ON', 'min660_subject', true, 'en-CA', false);   -- built up step by step
  v := fixtures.seed_user('CA-ON', 'min660_viewer');                         -- a complete viewer
  perform app.set_profile_interests(s, array['dogs', 'yoga', 'museums']);
  perform app.set_user_location(s, 43.65, -79.38);
  perform app.set_user_location(v, 43.66, -79.39);
  update app.profile_preferences set seeking_genders = '{}' where user_id in (s, v);
  -- Rule 58, CR-079 (owner, 2026-12-09): "Looking for" is now also required for Discover (suite 670 tests it). It is set
  -- here so this suite keeps testing exactly what it tested: the photo and answer minimums.
  perform app.set_profile_details(s, '{"intent":"long_term"}'::jsonb);

  -- ================================================================ A. policy data
  select * into r from app.profile_requirements_current();
  perform pg_temp.chk('A1 the current minimums are 6 public photos and 3 answers',
    r.min_public_photos = 6 and r.min_answers = 3, r::text);
  begin
    update policy.profile_requirements set min_public_photos = 1;
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform pg_temp.chk('A2 the minimums are append-only', v_err = 'refused', v_err);

  -- ================================================================ B. onboarding vs discover
  select * into r from app.profile_requirements_status(s);
  perform pg_temp.chk('B1 a new profile meets neither', r.photos_counted = 0 and r.answers = 0
    and not r.onboarding_met and not r.discover_met
    -- Rule 58, CR-079: the minimums' policy is now version 2 (it added the "Looking for" requirement); the status names
    -- the CURRENT version, whatever it is (rule 45).
    and r.policy_version = (select max(version) from policy.profile_requirements), r::text);

  for i in 1 .. 6 loop
    select id into v_id from app.claim_media_slot(s, s || '/p' || i || '.jpg', 'image/jpeg', 1000);
    perform app.confirm_media_upload(s, v_id);
    m := m || v_id;
  end loop;
  select * into r from app.profile_requirements_status(s);
  perform pg_temp.chk('B2 six WAITING photos count for onboarding, not for Discover; answers still missing',
    r.photos_counted = 6 and r.photos_approved = 0 and not r.onboarding_met and not r.discover_met, r::text);

  perform app.set_profile_prompts(s, '[{"question":"ideal_sunday","answer":"A long walk."},
    {"question":"ask_me_about","answer":"Sourdough."}]'::jsonb);
  select * into r from app.profile_requirements_status(s);
  perform pg_temp.chk('B3 two answers are not enough', r.answers = 2 and not r.onboarding_met, r::text);

  perform app.set_profile_prompts(s, three);
  select * into r from app.profile_requirements_status(s);
  perform pg_temp.chk('B4 six photos (waiting) + three answers: ONBOARDING met, Discover not',
    r.onboarding_met and not r.discover_met, r::text);
  perform pg_temp.chk('B5 a profile whose photos are waiting is NOT in the feed',
    not exists (select 1 from app.discovery_feed(v) f where f.subject_id = s));

  for i in 1 .. 5 loop perform app.review_media(m[i], true, 'suite-660'); end loop;
  perform pg_temp.chk('B6 five approved photos are not enough for the feed',
    not exists (select 1 from app.discovery_feed(v) f where f.subject_id = s));

  perform app.review_media(m[6], true, 'suite-660');
  select * into r from app.profile_requirements_status(s);
  perform pg_temp.chk('B7 POSITIVE CONTROL: six APPROVED photos + three answers — Discover met and IN the feed',
    r.discover_met and exists (select 1 from app.discovery_feed(v) f where f.subject_id = s), r::text);

  -- ================================================================ E. one definition
  perform pg_temp.chk('E1 profile_completeness (the Discover and Game Now condition) agrees',
    (select is_complete from app.profile_completeness(s)));

  -- ================================================================ C. dropping below and restoring
  perform app.remove_media(s, m[6]);
  select * into r from app.profile_requirements_status(s);
  perform pg_temp.chk('C1 a removed photo leaves the profile out of the feed until restored',
    r.photos_approved = 5 and not r.discover_met
    and not exists (select 1 from app.discovery_feed(v) f where f.subject_id = s), r::text);
  perform pg_temp.chk('C2 ... and completeness agrees (Game Now cannot pair it either)',
    not (select is_complete from app.profile_completeness(s)));

  select id into v_id from app.claim_media_slot(s, s || '/rejected.jpg', 'image/jpeg', 1000);
  perform app.confirm_media_upload(s, v_id);
  perform app.review_media(v_id, false, 'suite-660', 'not a clear photo');
  select * into r from app.profile_requirements_status(s);
  perform pg_temp.chk('C3 a REJECTED photo never counts', r.photos_counted = 5 and r.photos_approved = 5, r::text);

  select id into v_id from app.claim_media_slot(s, s || '/again.jpg', 'image/jpeg', 1000);
  perform app.confirm_media_upload(s, v_id);
  perform app.review_media(v_id, true, 'suite-660');
  perform pg_temp.chk('C4 an approved replacement restores it to the feed',
    exists (select 1 from app.discovery_feed(v) f where f.subject_id = s));

  perform app.set_profile_prompts(s, '[{"question":"ideal_sunday","answer":"A long walk."}]'::jsonb);
  perform pg_temp.chk('C5 removing answers below three takes it out of the feed',
    not exists (select 1 from app.discovery_feed(v) f where f.subject_id = s));
  perform app.set_profile_prompts(s, three);
  perform pg_temp.chk('C6 three answers again bring it back',
    exists (select 1 from app.discovery_feed(v) f where f.subject_id = s));

  -- ================================================================ D. Secret Spark never counts
  perform app.remove_media(s, v_id);
  v_spark := app.claim_secret_spark(s, s || '/spark.jpg', 'image/jpeg', 1000);
  perform app.confirm_secret_spark(s, v_spark);
  perform app.review_secret_spark(v_spark, true, 'suite-660');
  select * into r from app.profile_requirements_status(s);
  perform pg_temp.chk('D1 an approved Secret Spark does not make five public photos six',
    r.photos_approved = 5 and r.photos_counted = 5 and not r.discover_met, r::text);
  perform pg_temp.chk('D2 ... and the profile stays out of the feed',
    not exists (select 1 from app.discovery_feed(v) f where f.subject_id = s));

  -- ================================================================ G. finishing onboarding is the server's record
  declare n uuid; w uuid[] := '{}'; x uuid;
  begin
    n := fixtures.seed_user('CA-ON', 'min660_new', true, 'en-CA', false);
    perform app.set_profile_interests(n, array['dogs', 'yoga', 'museums']);
    begin perform app.complete_onboarding(n); v_err := 'none';
    exception when check_violation then v_err := sqlerrm; end;
    perform pg_temp.chk('G1 onboarding cannot be finished without the minimums', v_err = 'profile_incomplete', v_err);
    for i in 1 .. 6 loop
      select id into x from app.claim_media_slot(n, n || '/g' || i || '.jpg', 'image/jpeg', 1000);
      perform app.confirm_media_upload(n, x);
      w := w || x;
    end loop;
    begin perform app.complete_onboarding(n); v_err := 'none';
    exception when check_violation then v_err := sqlerrm; end;
    perform pg_temp.chk('G2 six photos without three answers: still refused', v_err = 'profile_incomplete', v_err);
    perform app.set_profile_prompts(n, three);
    -- Two statements: a STABLE read in the same expression would not see the write (statement snapshot).
    perform app.complete_onboarding(n);
    perform pg_temp.chk('G3 POSITIVE CONTROL: six photos WAITING for review + three answers finish onboarding',
      (select onboarding_completed from app.profile_requirements_status(n)));
    perform pg_temp.chk('G4 ... but waiting photos do not reach Discover',
      not (select discover_met from app.profile_requirements_status(n))
      and not exists (select 1 from app.discovery_feed(v) f where f.subject_id = n));
    perform app.remove_media(n, w[1]);
    perform pg_temp.chk('G5 dropping below later never un-finishes onboarding (the person is directed, not sent back)',
      (select onboarding_completed and not onboarding_met from app.profile_requirements_status(n)));
    perform pg_temp.chk('G6 finishing again is idempotent', app.complete_onboarding(n) is not null);
  end;
  perform pg_temp.chk('G7 no client role may finish onboarding directly',
    not has_function_privilege('authenticated', 'app.complete_onboarding(uuid)', 'execute'));

  -- ================================================================ H. a claim is not a photo (0132)
  declare h uuid; x uuid;
  begin
    h := fixtures.seed_user('CA-ON', 'min660_claims', true, 'en-CA', false);
    perform app.set_profile_interests(h, array['dogs', 'yoga', 'museums']);
    perform app.set_profile_prompts(h, three);
    for i in 1 .. 6 loop
      perform app.claim_media_slot(h, h || '/never-' || i || '.jpg', 'image/jpeg', 1000);   -- claimed, never uploaded
    end loop;
    select * into r from app.profile_requirements_status(h);
    perform pg_temp.chk('H1 six CLAIMED slots with no upload count as zero photos', r.photos_counted = 0
      and not r.onboarding_met, r::text);
    begin perform app.complete_onboarding(h); v_err := 'none';
    exception when check_violation then v_err := sqlerrm; end;
    perform pg_temp.chk('H2 ... and cannot finish onboarding', v_err = 'profile_incomplete', v_err);
    select id into x from app.profile_media where user_id = h order by position limit 1;
    perform app.confirm_media_upload(h, x);
    perform pg_temp.chk('H3 POSITIVE CONTROL: a confirmed upload counts',
      (select photos_counted from app.profile_requirements_status(h)) = 1);
  end;

  -- ================================================================ I. a removed photo can always be replaced (0133)
  declare k uuid; ks uuid[] := '{}'; x uuid; v_pos smallint;
  begin
    k := fixtures.seed_user('CA-ON', 'min660_gap', true, 'en-CA', false);
    for i in 1 .. 6 loop
      select id into x from app.claim_media_slot(k, k || '/k' || i || '.jpg', 'image/jpeg', 1000);
      perform app.confirm_media_upload(k, x);
      ks := ks || x;
    end loop;
    perform app.remove_media(k, ks[2]);          -- a MIDDLE photo (position 1), not the last
    begin
      select slot into v_pos from app.claim_media_slot(k, k || '/again.jpg', 'image/jpeg', 1000);
      v_err := 'none';
    exception when check_violation then v_err := sqlerrm;
    end;
    perform pg_temp.chk('I1 after removing a middle photo, a replacement can be added (takes the freed place)',
      v_err = 'none' and v_pos = 1, v_err || ' pos=' || coalesce(v_pos::text, 'null'));
    begin
      perform app.claim_media_slot(k, k || '/seventh.jpg', 'image/jpeg', 1000);
      v_err := 'none';
    exception when check_violation then v_err := 'refused';
    end;
    perform pg_temp.chk('I2 POSITIVE CONTROL for the cap: a seventh live photo is still refused', v_err = 'refused');
  end;

  -- ================================================================ F. not client surface
  perform pg_temp.chk('F1 no client role may execute the status or the current minimums',
    not has_function_privilege('authenticated', 'app.profile_requirements_status(uuid)', 'execute')
    and not has_function_privilege('anon', 'app.profile_requirements_status(uuid)', 'execute')
    and not has_function_privilege('authenticated', 'app.profile_requirements_current()', 'execute'));
  perform pg_temp.chk('F2 no client role may read the minimums table',
    not has_table_privilege('authenticated', 'policy.profile_requirements', 'select'));
end $$;

select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '660_profile_minimums: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '660_profile_minimums FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: a profile reaches Discover only with six approved photos and three answers';
end $$;

rollback;
