-- 230_profile_media.sql — profile building: interests, media and the review gate.
--
-- The rule this suite exists for: **a photo nobody has looked at is never shown
-- to a stranger.** Everything else here supports that one, or protects the
-- boundaries around it.
--
-- Every negative is paired with a positive control (rule 74). "An unreviewed
-- photo is not served" passes trivially against a function that serves nothing,
-- so the same function is shown serving the approved one.

\set ON_ERROR_STOP on
begin;

create or replace function pg_temp.ok(p_name text, p_pass boolean) returns void
language plpgsql as $$
begin
  if p_pass then
    raise notice 'PASS: %', p_name;
  else
    raise exception 'FAIL: %', p_name;
  end if;
end;
$$;

-- A jurisdiction policy has to exist before a user can be made eligible: the
-- engine refuses to establish eligibility where no requirement row says how
-- (rule 67, fails closed).
select fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);

-- Two eligible users.
do $$
declare
  v_alice uuid;
  v_bob   uuid;
begin
  -- Deliberately NOT complete: this suite watches a profile being built.
  select fixtures.seed_user('CA-ON', 'media_alice', true, 'en-CA', false) into v_alice;
  select fixtures.seed_user('CA-ON', 'media_bob', true, 'en-CA', false) into v_bob;
  perform set_config('pg_temp.alice', v_alice::text, false);
  perform set_config('pg_temp.bob', v_bob::text, false);
end;
$$;

-- ---------------------------------------------------------------- A. taxonomy
do $$
declare v_total integer;
begin
  select count(*) into v_total from app.interest_tags where active;
  perform pg_temp.ok(
    'A1 the approved taxonomy is seeded — 84 active tags (M1)',
    v_total = 84
  );

  -- CORRECTED (M11-D, 2026-11-19; rule 58 — why this test changed). A2 and A3 pinned the M6 state:
  -- French labels ABSENT, so nothing could be faked. Migration 0088 imported all 84 under the product
  -- owner's editorial approval (l10n/fr-review/ledger.json), so "absent" is no longer true. The intent is
  -- kept: no gap, and an English label copied into the French column is still refused — except the
  -- eleven APPROVED cognates, which are the same word in both languages and are named here so the list
  -- cannot grow silently.
  perform pg_temp.ok(
    'A2 every active tag has its approved French label (0088)',
    (select unreviewed from app.interest_taxonomy_fr_gap) = 0
  );

  perform pg_temp.ok(
    'A3 no tag carries its English label in the French column, beyond the approved cognates',
    not exists (
      select 1 from app.interest_tags
       where label_fr is not null and label_fr = label_en
         and code not in ('architecture', 'bbq', 'brunch', 'camping', 'cocktails', 'design',
                          'festivals', 'golf', 'gym', 'pilates', 'yoga')
    )
  );
end;
$$;

-- ---------------------------------------------------------------- B. interests
do $$
declare
  v_alice uuid := current_setting('pg_temp.alice')::uuid;
  v_ok    boolean;
begin
  begin
    perform app.set_profile_interests(v_alice, array['hiking', 'cooking']);
    v_ok := false;
  exception when check_violation then v_ok := true;
  end;
  perform pg_temp.ok('B1 fewer than three interests is refused (M1 §3)', v_ok);

  begin
    perform app.set_profile_interests(
      v_alice,
      array['hiking','cooking','wine','dogs','yoga','museums','reading','bbq',
            'golf','trivia','comedy']
    );
    v_ok := false;
  exception when check_violation then v_ok := true;
  end;
  perform pg_temp.ok('B2 more than ten interests is refused (M1 §3)', v_ok);

  begin
    perform app.set_profile_interests(
      v_alice, array['hiking', 'cooking', 'not_a_real_tag']
    );
    v_ok := false;
  exception when foreign_key_violation then v_ok := true;
  end;
  perform pg_temp.ok('B3 a tag outside the approved taxonomy is refused', v_ok);

  -- THE POSITIVE CONTROL. B1-B3 would all pass against a function that refused
  -- everything.
  perform pg_temp.ok(
    'B4 three valid tags are accepted — the refusals above are not blanket',
    app.set_profile_interests(v_alice, array['hiking', 'cooking', 'wine']) = 3
  );

  -- Replacement, not accumulation: a profile has the interests it last chose.
  perform app.set_profile_interests(v_alice, array['dogs', 'yoga', 'museums']);
  perform pg_temp.ok(
    'B5 setting interests REPLACES the previous set',
    (select count(*) from app.profile_interests where user_id = v_alice) = 3
      and not exists (
        select 1 from app.profile_interests
         where user_id = v_alice and tag_code = 'hiking'
      )
  );
end;
$$;

-- ---------------------------------------------------------------- C. the review gate
do $$
declare
  v_alice uuid := current_setting('pg_temp.alice')::uuid;
  v_bob   uuid := current_setting('pg_temp.bob')::uuid;
  v_id    uuid;
  v_slot  smallint;
  v_ok    boolean;
begin
  select id, slot into v_id, v_slot
    from app.claim_media_slot(v_alice, 'alice/one.jpg', 'image/jpeg', 120000);
  perform pg_temp.ok('C1 a media slot is claimed at position 0', v_slot = 0);

  perform pg_temp.ok(
    'C2 a claimed slot is pending_review, not approved',
    (select state from app.profile_media where id = v_id) = 'pending_review'
  );

  -- NOT YET UPLOADED. A row without bytes is not servable even to its owner.
  perform pg_temp.ok(
    'C3 media whose upload never completed is served to nobody, including its owner',
    not exists (select 1 from app.servable_media(v_alice, v_alice))
  );

  perform pg_temp.ok('C4 the upload is confirmed', app.confirm_media_upload(v_alice, v_id));

  -- THE RULE THIS SUITE EXISTS FOR.
  perform pg_temp.ok(
    'C5 an UNREVIEWED photo is not served to another user',
    not exists (select 1 from app.servable_media(v_bob, v_alice))
  );

  perform pg_temp.ok(
    'C6 but its OWNER can see it — somebody has to be able to look at it',
    exists (select 1 from app.servable_media(v_alice, v_alice))
  );

  -- A review names its reviewer, and a rejection states a reason.
  begin
    perform app.review_media(v_id, true, '');
    v_ok := false;
  exception when check_violation then v_ok := true;
  end;
  perform pg_temp.ok('C7 a review with no named reviewer is refused', v_ok);

  begin
    perform app.review_media(v_id, false, 'reviewer-1', null);
    v_ok := false;
  exception when check_violation then v_ok := true;
  end;
  perform pg_temp.ok('C8 a rejection with no reason is refused', v_ok);

  -- Called first, then read. SQL does not promise to evaluate the left side of
  -- an AND before the subquery on the right, and a test that depends on that
  -- is testing the planner.
  v_ok := app.review_media(v_id, true, 'reviewer-1');
  perform pg_temp.ok(
    'C9 approval is recorded with its reviewer',
    v_ok and (select reviewed_by from app.profile_media where id = v_id) = 'reviewer-1'
  );

  -- THE PAIRED POSITIVE CONTROL for C5.
  perform pg_temp.ok(
    'C10 once approved, the same photo IS served to another user',
    exists (select 1 from app.servable_media(v_bob, v_alice))
  );

  perform pg_temp.ok(
    'C11 a decided photo cannot be reviewed again',
    not app.review_media(v_id, false, 'reviewer-2', 'changed my mind')
  );
end;
$$;

-- ---------------------------------------------------------------- D. boundaries
do $$
declare
  v_alice uuid := current_setting('pg_temp.alice')::uuid;
  v_bob   uuid := current_setting('pg_temp.bob')::uuid;
  v_id    uuid;
  v_ok    boolean;
begin
  -- Another user cannot remove someone else's photo.
  select id into v_id from app.profile_media where user_id = v_alice limit 1;
  perform pg_temp.ok(
    'D1 one user cannot remove another user''s photo',
    not app.remove_media(v_bob, v_id)
  );
  perform pg_temp.ok(
    'D2 the owner can — the refusal above is about WHO, not about removal',
    app.remove_media(v_alice, v_id)
  );
  perform pg_temp.ok(
    'D3 a removed photo is served to nobody',
    not exists (select 1 from app.servable_media(v_bob, v_alice))
      and not exists (select 1 from app.servable_media(v_alice, v_alice))
  );

  -- Six is the limit, and it counts live media only.
  for i in 1..6 loop
    perform app.claim_media_slot(
      v_alice, 'alice/bulk-' || i || '.jpg', 'image/jpeg', 1000
    );
  end loop;
  begin
    perform app.claim_media_slot(v_alice, 'alice/seven.jpg', 'image/jpeg', 1000);
    v_ok := false;
  exception when check_violation then v_ok := true;
  end;
  perform pg_temp.ok('D4 a seventh live photo is refused', v_ok);
end;
$$;

-- ---------------------------------------------------------------- E. completeness
do $$
declare
  v_bob uuid := current_setting('pg_temp.bob')::uuid;
  v_id  uuid;
  r     record;
begin
  select * into r from app.profile_completeness(v_bob);
  perform pg_temp.ok(
    'E1 a profile with no interests and no photo is not complete',
    not r.is_complete
  );

  perform app.set_profile_interests(v_bob, array['dogs', 'yoga', 'museums']);
  select * into r from app.profile_completeness(v_bob);
  perform pg_temp.ok(
    'E2 interests alone are not enough — a photo is still required',
    not r.is_complete and r.interest_count = 3
  );

  select id into v_id
    from app.claim_media_slot(v_bob, 'bob/one.jpg', 'image/jpeg', 90000);
  perform app.confirm_media_upload(v_bob, v_id);
  select * into r from app.profile_completeness(v_bob);
  perform pg_temp.ok(
    'E3 an UPLOADED but unreviewed photo does not complete a profile',
    not r.is_complete and r.pending_media = 1 and r.approved_media = 0
  );

  perform app.review_media(v_id, true, 'reviewer-1');
  select * into r from app.profile_completeness(v_bob);
  -- Rule 58: E4 asserted that ONE approved photo completes a profile. CR-075 (product owner, 2026-12-05) changed the
  -- product: six approved photos and three answers. The assertion follows the approved rule; E5 is its positive control.
  perform pg_temp.ok(
    'E4 one APPROVED photo is no longer enough (CR-075)',
    not r.is_complete and r.approved_media = 1
  );

  for i in 2 .. 6 loop
    select id into v_id
      from app.claim_media_slot(v_bob, 'bob/more-' || i || '.jpg', 'image/jpeg', 90000);
    perform app.confirm_media_upload(v_bob, v_id);
    perform app.review_media(v_id, true, 'reviewer-1');
  end loop;
  perform app.set_profile_prompts(v_bob, '[{"question":"ideal_sunday","answer":"A walk."},
    {"question":"ask_me_about","answer":"Bread."},{"question":"small_joy","answer":"Snow."}]'::jsonb);
  -- Rule 58, CR-079 (owner, 2026-12-09): "Looking for" is now also part of complete (suite 670 tests it); it is set so
  -- this positive control keeps testing what it tested — six approved photos and three answers.
  perform app.set_profile_details(v_bob, '{"intent":"long_term"}'::jsonb);
  select * into r from app.profile_completeness(v_bob);
  perform pg_temp.ok(
    'E4b six APPROVED photos and three answers complete it — the positive control for E3 and E4',
    r.is_complete and r.approved_media = 6
  );
end;
$$;

-- ---------------------------------------------------------------- E2. the feed
do $$
declare
  v_alice uuid := current_setting('pg_temp.alice')::uuid;
  v_bob   uuid := current_setting('pg_temp.bob')::uuid;
  v_id    uuid;
begin
  -- THE SERVER ENFORCES IT, NOT THE CLIENT (0036). Before that migration a
  -- half-built profile was kept out of Discover only by the client choosing to
  -- ask — which is not a control (rule 6).
  -- Section D filled Alice's six slots. Cleared through the owner's own
  -- removal path rather than by writing state, so this stays a test of the
  -- product rather than of the table.
  for v_id in select m.id from app.profile_media m where m.user_id = v_alice loop
    perform app.remove_media(v_alice, v_id);
  end loop;

  perform app.set_user_location(v_alice, 43.65, -79.38);
  perform app.set_user_location(v_bob, 43.66, -79.39);
  update app.profile_preferences set seeking_genders = '{}' where user_id in (v_alice, v_bob);

  -- Alice has interests but no approved photo at this point in the suite.
  perform pg_temp.ok(
    'E5 a profile with no approved photo is NOT served to Discover',
    not exists (
      select 1 from app.discovery_feed(v_bob) f where f.subject_id = v_alice
    )
  );

  select id into v_id
    from app.claim_media_slot(v_alice, 'alice/feed.jpg', 'image/jpeg', 1000);
  perform app.confirm_media_upload(v_alice, v_id);

  perform pg_temp.ok(
    'E6 nor does an uploaded one that no human has reviewed',
    not exists (
      select 1 from app.discovery_feed(v_bob) f where f.subject_id = v_alice
    )
  );

  perform app.review_media(v_id, true, 'reviewer-1');
  perform app.set_profile_interests(v_alice, array['dogs', 'yoga', 'museums']);

  -- CR-075 (rule 58: added when the product rule changed): one approved photo no longer reaches the feed; six approved
  -- photos and three answers do. E7 below stays the positive control.
  perform pg_temp.ok(
    'E6b one approved photo and no answers is NOT served (CR-075)',
    not exists (
      select 1 from app.discovery_feed(v_bob) f where f.subject_id = v_alice
    )
  );
  for i in 2 .. 6 loop
    select id into v_id
      from app.claim_media_slot(v_alice, 'alice/feed-' || i || '.jpg', 'image/jpeg', 1000);
    perform app.confirm_media_upload(v_alice, v_id);
    perform app.review_media(v_id, true, 'reviewer-1');
  end loop;
  perform app.set_profile_prompts(v_alice, '[{"question":"ideal_sunday","answer":"A walk."},
    {"question":"ask_me_about","answer":"Bread."},{"question":"small_joy","answer":"Snow."}]'::jsonb);
  -- Rule 58, CR-079: "Looking for" is now also part of complete (suite 670); set so E7 tests what it always tested.
  perform app.set_profile_details(v_alice, '{"intent":"long_term"}'::jsonb);

  -- THE PAIRED POSITIVE CONTROL. E5 and E6 would both pass against a feed that
  -- returned nothing to anybody.
  perform pg_temp.ok(
    'E7 once the profile is complete, the SAME feed serves it',
    exists (
      select 1 from app.discovery_feed(v_bob) f where f.subject_id = v_alice
    )
  );
end;
$$;

-- ---------------------------------------------------------------- F. grants
do $$
begin
  perform pg_temp.ok(
    'F1 no profile-domain function is executable by a client role',
    not exists (
      select 1
        from information_schema.routine_privileges
       where specific_schema = 'app'
         and grantee in ('anon', 'authenticated')
         and routine_name in (
           'set_profile_interests', 'claim_media_slot', 'confirm_media_upload',
           'remove_media', 'review_media', 'servable_media',
           'profile_completeness'
         )
    )
  );

  perform pg_temp.ok(
    'F2 profile_media is not readable or writable by a client role directly',
    not exists (
      select 1 from information_schema.table_privileges
       where table_schema = 'app'
         and table_name = 'profile_media'
         and grantee in ('anon', 'authenticated')
    )
  );
end;
$$;

rollback;
