-- 240_discovery_expansion.sql — a feed that widens, and what widening must not relax.
--
-- CR-040. The one rule this suite exists for: **widening relaxes distance and
-- nothing else.** A fallback that quietly also relaxed eligibility, a ceiling,
-- an age range or an already-made decision would be a safety failure wearing
-- the clothes of a helpful empty state.
--
-- Every negative here is paired with a positive control (rule 74). "A far
-- candidate outside the gender preference is absent" passes trivially against a
-- function that returns nothing, so each exclusion is shown alongside the same
-- person being found once only the excluding attribute changes.
--
-- Geography is real and fixed, so the rungs under test are unambiguous:
--   Toronto 43.6532,-79.3832   the actor
--   ~1 km away                 inside a default 25 km preference
--   Ottawa ~350 km             outside 150, inside the 400 rung
--   Montreal ~505 km           outside 400, inside the 1000 rung
--   Vancouver ~3350 km         outside the 3000 ceiling: genuinely nobody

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

select fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
select fixtures.seed_policy('CA-QC', 'flirty', 18::smallint);

-- The actor, and four people at known distances. All complete profiles: this
-- suite is about distance, so nothing else may be the reason somebody is absent.
do $$
declare
  v_actor uuid;
  v_near  uuid;
  v_mid   uuid;
  v_far   uuid;
  v_out   uuid;
begin
  select fixtures.seed_user('CA-ON', 'exp_actor') into v_actor;
  select fixtures.seed_user('CA-ON', 'exp_near')  into v_near;
  select fixtures.seed_user('CA-ON', 'exp_mid')   into v_mid;
  select fixtures.seed_user('CA-QC', 'exp_far')   into v_far;
  select fixtures.seed_user('CA-ON', 'exp_out')   into v_out;

  perform app.set_user_location(v_actor, 43.6532, -79.3832);   -- Toronto
  perform app.set_user_location(v_near,  43.6610, -79.3900);   -- ~1 km
  perform app.set_user_location(v_mid,   45.4215, -75.6972);   -- Ottawa ~350 km
  perform app.set_user_location(v_far,   45.5019, -73.5674);   -- Montreal ~505 km
  perform app.set_user_location(v_out,   49.2827, -123.1207);  -- Vancouver ~3350 km

  perform set_config('pg_temp.actor', v_actor::text, false);
  perform set_config('pg_temp.near',  v_near::text,  false);
  perform set_config('pg_temp.mid',   v_mid::text,   false);
  perform set_config('pg_temp.far',   v_far::text,   false);
  perform set_config('pg_temp.out',   v_out::text,   false);
end;
$$;

-- ---------------------------------------------------------------- A. the ladder is data
do $$
declare v_n integer;
begin
  select count(*) into v_n from app.discovery_expansion_configs where active;
  perform pg_temp.ok('A1 exactly one expansion configuration is active', v_n = 1);

  begin
    insert into app.discovery_expansion_configs (label, ladder_km)
    values ('descending', '{400,150}');
    perform pg_temp.ok('A2 a descending ladder is refused', false);
  exception when check_violation then
    perform pg_temp.ok('A2 a descending ladder is refused', true);
  end;

  begin
    insert into app.discovery_expansion_configs (label, ladder_km)
    values ('empty', '{}');
    perform pg_temp.ok('A3 an empty ladder is refused', false);
  exception when check_violation then
    perform pg_temp.ok('A3 an empty ladder is refused', true);
  end;

  -- The positive control for A2/A3: a well-formed ladder inserts, so the two
  -- refusals above are about the shape of the array and not about the table
  -- rejecting everything.
  insert into app.discovery_expansion_configs (label, ladder_km)
  values ('well-formed', '{10,20,30}');
  perform pg_temp.ok(
    'A4 a well-formed ladder is accepted (control for A2, A3)',
    exists (select 1 from app.discovery_expansion_configs
             where label = 'well-formed'));
  delete from app.discovery_expansion_configs where label = 'well-formed';
end;
$$;

-- ---------------------------------------------------------------- B. the user's own distance first
do $$
declare
  v_actor uuid := current_setting('pg_temp.actor')::uuid;
  v_near  uuid := current_setting('pg_temp.near')::uuid;
  v_rows  integer;
  v_beyond boolean;
  v_km    smallint;
begin
  select count(*) into v_rows
    from app.discovery_feed_expanding(v_actor);
  perform pg_temp.ok('B1 a nearby candidate is found', v_rows >= 1);

  select f.beyond_preference, f.searched_km into v_beyond, v_km
    from app.discovery_feed_expanding(v_actor) f
   where f.subject_id = v_near;
  perform pg_temp.ok(
    'B2 someone inside the stated distance is NOT flagged beyond_preference',
    v_beyond is false);
  perform pg_temp.ok(
    'B3 searched_km is the actor''s own stated distance, not a ladder rung',
    v_km = 25);

  -- THE POINT OF THE FALLBACK BEING A FALLBACK. Somebody with a candidate next
  -- door is never shown a stranger three provinces away.
  perform pg_temp.ok(
    'B4 with a near candidate present, nobody further out is served',
    not exists (
      select 1 from app.discovery_feed_expanding(v_actor) f
       where f.subject_id <> v_near));
end;
$$;

-- ---------------------------------------------------------------- C. widening, rung by rung
do $$
declare
  v_actor uuid := current_setting('pg_temp.actor')::uuid;
  v_near  uuid := current_setting('pg_temp.near')::uuid;
  v_mid   uuid := current_setting('pg_temp.mid')::uuid;
  v_far   uuid := current_setting('pg_temp.far')::uuid;
  v_beyond boolean;
  v_km    smallint;
begin
  -- The near candidate is decided on, the way a real user clears their feed.
  perform 1 from app.record_discovery_decision(v_actor, v_near, 'pass');

  select f.beyond_preference, f.searched_km into v_beyond, v_km
    from app.discovery_feed_expanding(v_actor) f
   where f.subject_id = v_mid;
  perform pg_temp.ok(
    'C1 with nobody inside the stated distance, the feed widens and finds Ottawa',
    v_km is not null);
  perform pg_temp.ok(
    'C2 a widened candidate IS flagged beyond_preference', v_beyond is true);
  perform pg_temp.ok(
    'C3 the rung used is the first ladder entry that reaches them, not the ceiling',
    v_km = 400);

  -- A rung below the stated distance is skipped rather than re-searched: the
  -- 150 km rung is never the answer for somebody who already asked for 25 km
  -- and found nobody, because 150 was searched on the way past.
  perform pg_temp.ok('C4 a passed candidate is not resurrected by widening',
    not exists (
      select 1 from app.discovery_feed_expanding(v_actor) f
       where f.subject_id = v_near));

  -- Next rung out. Ottawa is decided on, so only Montreal remains in range.
  perform 1 from app.record_discovery_decision(v_actor, v_mid, 'pass');
  select f.searched_km into v_km
    from app.discovery_feed_expanding(v_actor) f
   where f.subject_id = v_far;
  perform pg_temp.ok('C5 widening continues to the next rung', v_km = 1000);
end;
$$;

-- ---------------------------------------------------------------- D. what widening must NOT relax
do $$
declare
  v_actor uuid := current_setting('pg_temp.actor')::uuid;
  v_far   uuid := current_setting('pg_temp.far')::uuid;
begin
  -- Each of these makes Montreal — currently findable, proven in C5 — vanish
  -- for a reason that is not distance, then restores it. The restore is the
  -- paired positive control: without it, a function that had simply stopped
  -- returning anything would pass every exclusion here.

  -- GENDER PREFERENCE
  update app.profile_preferences set seeking_genders = '{women}' where user_id = v_actor;
  perform pg_temp.ok(
    'D1 widening does not relax the actor''s gender preference',
    not exists (select 1 from app.discovery_feed_expanding(v_actor) f
                 where f.subject_id = v_far));
  update app.profile_preferences set seeking_genders = '{}' where user_id = v_actor;
  perform pg_temp.ok(
    'D2 and they return once the preference admits them (control for D1)',
    exists (select 1 from app.discovery_feed_expanding(v_actor) f
             where f.subject_id = v_far));

  -- AGE RANGE
  update app.profile_preferences set age_min = 18, age_max = 19 where user_id = v_actor;
  perform pg_temp.ok(
    'D3 widening does not relax the actor''s age range',
    not exists (select 1 from app.discovery_feed_expanding(v_actor) f
                 where f.subject_id = v_far));
  update app.profile_preferences set age_max = 99 where user_id = v_actor;

  -- AGE ELIGIBILITY — rule 14: an account that is not eligible is inert and
  -- invisible, and a widened feed is not an exception to that.
  -- Routed to `additional_required`, not `ineligible`: rule 67 has no
  -- `ineligible -> eligible` edge, so a block is cleared by passing a check.
  perform app.set_age_eligibility_state(
    p_user_id    => v_far,
    p_new_state  => 'additional_required',
    p_actor_type => 'service',
    p_reason     => 'suite: proving widening respects eligibility');
  perform pg_temp.ok(
    'D4 widening does not serve an account that is not age eligible',
    not exists (select 1 from app.discovery_feed_expanding(v_actor) f
                 where f.subject_id = v_far));
  perform app.mark_account_verified(v_far);
  perform app.evaluate_age_eligibility(
    p_user_id => v_far,
    p_declared_dob => '1995-06-15'::date,
    p_signal_available => 'not_requested');
  perform pg_temp.ok(
    'D5 and they return once eligible again (control for D4)',
    exists (select 1 from app.discovery_feed_expanding(v_actor) f
             where f.subject_id = v_far));

  -- A FINISHED PROFILE (0036). An unreviewed photo reaching a stranger is the
  -- failure the review state exists to prevent; widening is not a way around it.
  update app.profile_media set state = 'removed' where user_id = v_far;
  perform pg_temp.ok(
    'D6 widening does not serve a profile with no approved photo',
    not exists (select 1 from app.discovery_feed_expanding(v_actor) f
                 where f.subject_id = v_far));
  update app.profile_media set state = 'approved' where user_id = v_far;
  perform pg_temp.ok(
    'D7 and they return once a photo is approved again (control for D6)',
    exists (select 1 from app.discovery_feed_expanding(v_actor) f
             where f.subject_id = v_far));
end;
$$;

-- ---------------------------------------------------------------- E. the ceiling
do $$
declare
  v_actor uuid := current_setting('pg_temp.actor')::uuid;
  v_far   uuid := current_setting('pg_temp.far')::uuid;
  v_out   uuid := current_setting('pg_temp.out')::uuid;
  v_rows  integer;
begin
  perform 1 from app.record_discovery_decision(v_actor, v_far, 'pass');

  -- Vancouver is past the 3000 km ceiling. This is a REAL empty result, and the
  -- feed says so by returning nothing rather than by searching the planet.
  select count(*) into v_rows from app.discovery_feed_expanding(v_actor);
  perform pg_temp.ok(
    'E1 beyond the ceiling the feed is empty rather than global', v_rows = 0);
  perform pg_temp.ok(
    'E2 the person past the ceiling is specifically not served',
    not exists (select 1 from app.discovery_feed_expanding(v_actor) f
                 where f.subject_id = v_out));

  -- THE CONTROL FOR THE CEILING. Raise it and the same person appears, so E1
  -- and E2 are about the configured ceiling and not about Vancouver being
  -- excluded for some other reason.
  update app.discovery_expansion_configs set ladder_km = '{150,400,1000,5000}'
   where active;
  perform pg_temp.ok(
    'E3 raising the ceiling reaches them (control for E1, E2)',
    exists (select 1 from app.discovery_feed_expanding(v_actor) f
             where f.subject_id = v_out));
  update app.discovery_expansion_configs set ladder_km = '{150,400,1000,3000}'
   where active;

  -- NO LADDER IS NOT A LICENCE TO SEARCH EVERYWHERE. With no configuration the
  -- feed behaves exactly as it did before CR-040.
  update app.discovery_expansion_configs set active = false where active;
  select count(*) into v_rows from app.discovery_feed_expanding(v_actor);
  perform pg_temp.ok(
    'E4 with no active ladder the feed does not widen at all', v_rows = 0);
  update app.discovery_expansion_configs set active = true
   where label = 'initial-launch-ladder';
end;
$$;

-- ---------------------------------------------------------------- F. reachability
do $$
begin
  perform pg_temp.ok(
    'F1 neither widening function is reachable by a client role (rule 73)',
    not exists (
      select 1 from information_schema.routine_privileges
       where routine_schema = 'app'
         and routine_name in ('discovery_candidates', 'discovery_feed_expanding')
         and grantee in ('anon', 'authenticated')
    ));

  perform pg_temp.ok(
    'F2 the expansion configuration is not client surface either',
    not exists (
      select 1 from information_schema.table_privileges
       where table_schema = 'app'
         and table_name = 'discovery_expansion_configs'
         and grantee in ('anon', 'authenticated')
    ));
end;
$$;

-- ---------------------------------------------------------------- G. readiness includes reachability
do $$
declare
  v_user uuid;
  v_r    record;
begin
  -- A finished profile with NO location. Complete by the 0036 definition, and
  -- reachable by nobody.
  select fixtures.seed_user('CA-ON', 'ready_nowhere') into v_user;

  select * into v_r from app.profile_readiness(v_user);
  perform pg_temp.ok('G1 a profile with no cell is still profile_complete',
    v_r.profile_complete is true);
  perform pg_temp.ok('G2 but has_location is false', v_r.has_location is false);
  perform pg_temp.ok(
    'G3 and it is NOT reported ready: without a cell it reaches nobody',
    v_r.is_ready is false);

  perform app.set_user_location(v_user, 43.6532, -79.3832);
  select * into v_r from app.profile_readiness(v_user);
  perform pg_temp.ok(
    'G4 once located it is ready (control for G2, G3)',
    v_r.has_location is true and v_r.is_ready is true);

  -- WHAT READINESS MUST NOT CONTAIN. `has_location` is a fact; a cell index is
  -- not served to anybody, its owner included (D-M5-07 as modified).
  perform pg_temp.ok(
    'G5 readiness exposes no cell index or resolution',
    not exists (
      select 1 from information_schema.columns
       where table_schema = 'app'
         and table_name = 'profile_readiness'
         and column_name in ('cell_lat_idx', 'cell_lon_idx', 'resolution_m')
    ));

  perform pg_temp.ok(
    'G6 readiness is not reachable by a client role (rule 73)',
    not exists (
      select 1 from information_schema.routine_privileges
       where routine_schema = 'app'
         and routine_name = 'profile_readiness'
         and grantee in ('anon', 'authenticated')
    ));

  -- LOCATION IS NOT ELIGIBILITY. A located, complete profile on an account that
  -- is not eligible is still inert and invisible (rules 14, 64).
  perform app.set_age_eligibility_state(
    p_user_id    => v_user,
    p_new_state  => 'additional_required',
    p_actor_type => 'service',
    p_reason     => 'suite: location is not eligibility');
  select * into v_r from app.profile_readiness(v_user);
  perform pg_temp.ok(
    'G7 readiness still reports ready, because it is not an eligibility claim',
    v_r.is_ready is true);
  perform pg_temp.ok(
    'G8 and the account is nonetheless not interactive',
    app.is_interactive(v_user) is false);
end;
$$;

rollback;
