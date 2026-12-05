-- 130_discovery_matching.sql — M6 discovery and matching.
--
-- The milestone's exit gate is "two-user match E2E passes", so §6 is that walk end to
-- end. The rest guard the things that would quietly break it:
--
--   * age eligibility gating the feed in BOTH directions (rule 63);
--   * no coordinate, cell index or metre value escaping (rule 43);
--   * the stricter-of-two pair ceiling (rule 11);
--   * both policy versions recorded (rule 45);
--   * the domain layer as sole writer (rule 42);
--   * a refusal shaped like a non-match (TDD E2);
--   * D-M5-10 hiding the band without costing reach.
--
-- Fixtures are synthetic and addressed on `.invalid` (rule 59).

\set ON_ERROR_STOP on
begin;

create schema if not exists m6;

-- Two jurisdictions with DIFFERENT content ceilings, so the stricter-of-two rule has
-- something real to be stricter about. CA-ON permits `flirty`; US-TX permits `romantic`,
-- which is the stricter of the two.
do $$
declare v uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from,
                               published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'm6-test')
  returning id into v;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v, 18, 19, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v, 'declared_dob', 'required'), (v, 'platform_age_signal', 'permitted');
  insert into policy.age_assurance_requirements
    (version_id, require_declared_dob, require_account_verification,
     platform_signal_required_when_available, platform_signal_storage_permitted)
  values (v, true, false, true, false);

  insert into policy.versions (jurisdiction_code, version, effective_from,
                               published_at, published_by)
  values ('US-TX', 1, now() - interval '1 day', now() - interval '1 day', 'm6-test')
  returning id into v;
  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v, 18, 21, 'romantic');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v, 'declared_dob', 'required'), (v, 'platform_age_signal', 'permitted');
  insert into policy.age_assurance_requirements
    (version_id, require_declared_dob, require_account_verification,
     platform_signal_required_when_available, platform_signal_storage_permitted)
  values (v, true, false, true, false);
end $$;

-- ---------------------------------------------------------------- fixtures
create or replace function m6.mk_user(
  p_handle text,
  p_jurisdiction text,
  p_state app.age_eligibility_state,
  p_birth date,
  p_category text default 'cat_a'
) returns uuid
language plpgsql as $$
declare
  v_id uuid := gen_random_uuid();
  v_pol policy.resolved;
begin
  insert into auth.users (id) values (v_id);
  insert into app.users (id, jurisdiction_code, locale)
       values (v_id, p_jurisdiction, 'en-CA');

  -- Eligibility goes through the state machine, not a column write. An eligible user
  -- must name the policy that judged them (FDD E4 / rule 45), and the constraint that
  -- enforces that is the reason this fixture cannot take the shortcut.
  if p_state <> 'unknown' then
    v_pol := policy.resolve(p_jurisdiction);
    perform app.set_age_eligibility_state(
      p_user_id        => v_id,
      p_new_state      => p_state,
      p_actor_type     => 'service'::audit.actor_type,
      p_policy_id      => v_pol.policy_id,
      p_policy_version => v_pol.policy_version,
      p_reason         => 'synthetic fixture (rule 59)');
  end if;

  insert into app.profiles (user_id, display_name, birth_date,
                            gender_identity, matching_category)
       values (v_id, p_handle, p_birth, 'unspecified', p_category);
  insert into app.profile_preferences (user_id, seeking_genders, age_min, age_max,
                                       max_distance_km)
       values (v_id, array['cat_a'], 18, 99, 50);

  -- A FINISHED PROFILE. Since 0036 a profile reaches the feed only once it has
  -- three interests and an APPROVED photo, so a fixture that is meant to be
  -- discoverable has to be one. The interests and the review go through the
  -- same domain functions a person's would; nothing here writes a media state
  -- directly.
  perform app.set_profile_interests(v_id, array['hiking', 'cooking', 'wine']);
  declare
    v_media uuid;
  begin
    select id into v_media from app.claim_media_slot(
      v_id, v_id::text || '/fixture.jpg', 'image/jpeg', 1000);
    perform app.confirm_media_upload(v_id, v_media);
    perform app.review_media(v_media, true, 'fixtures');
  end;

  return v_id;
end $$;

-- Place a user in a cell directly. The real path goes through app.set_user_location with
-- a coordinate; here the cell IS the fixture, which keeps the test from depending on the
-- quantiser's arithmetic to assert a matching rule.
create or replace function m6.place(p_user uuid, p_lat_idx int, p_lon_idx int)
returns void language plpgsql as $$
declare v_cfg smallint;
begin
  select id into v_cfg from app.location_cell_configs where active;
  insert into app.user_location_cells (user_id, config_id, cell_lat_idx, cell_lon_idx)
       values (p_user, v_cfg, p_lat_idx, p_lon_idx)
  on conflict (user_id) do update
     set config_id = excluded.config_id,
         cell_lat_idx = excluded.cell_lat_idx,
         cell_lon_idx = excluded.cell_lon_idx;
end $$;

do $$
declare
  v_alice uuid; v_bob uuid; v_carol uuid; v_dan uuid;
  v_n integer; v_band text; v_matched boolean; v_match uuid;
  v_ceiling app.intensity_level; v_rec record; v_ok boolean;
  v_erin uuid;
begin
  v_alice := m6.mk_user('alice', 'CA-ON', 'eligible', date '1995-03-04');
  v_bob   := m6.mk_user('bob',   'CA-ON', 'eligible', date '1994-07-19');
  -- Carol is NOT eligible. She must be invisible and must see nothing.
  v_carol := m6.mk_user('carol', 'CA-ON', 'unknown',  date '1996-01-30');
  v_dan   := m6.mk_user('dan',   'CA-ON', 'eligible', date '1990-11-02');
  -- Erin is in the STRICTER jurisdiction, for the cross-border ceiling check.
  v_erin  := m6.mk_user('erin',  'US-TX', 'eligible', date '1993-05-21');

  perform m6.place(v_alice, 1000, 2000);
  perform m6.place(v_bob,   1000, 2001);   -- one cell away
  perform m6.place(v_carol, 1000, 2000);
  perform m6.place(v_dan,   1900, 2000);   -- far
  perform m6.place(v_erin,  1000, 2002);   -- near, but across the border

  -- ============================================================ 1. the gate
  raise notice '-- 1. age eligibility gates the feed in both directions';

  select count(*) into v_n from app.discovery_feed(v_alice);
  if v_n = 0 then
    raise exception 'FAIL 1.1: an eligible user got an empty feed';
  end if;
  raise notice 'PASS 1.1 eligible asker receives candidates (%)', v_n;

  if exists (select 1 from app.discovery_feed(v_alice) f
              where f.subject_id = v_carol) then
    raise exception 'FAIL 1.2: an INELIGIBLE user appeared in a feed';
  end if;
  raise notice 'PASS 1.2 an ineligible user is invisible to others';

  select count(*) into v_n from app.discovery_feed(v_carol);
  if v_n <> 0 then
    raise exception 'FAIL 1.3: an ineligible asker received % candidates', v_n;
  end if;
  raise notice 'PASS 1.3 an ineligible asker receives nothing (empty, not an error)';

  if app.pair_discoverable(v_alice, v_carol) then
    raise exception 'FAIL 1.4: pair_discoverable allowed an ineligible subject';
  end if;
  if app.pair_discoverable(v_carol, v_alice) then
    raise exception 'FAIL 1.5: pair_discoverable allowed an ineligible actor';
  end if;
  raise notice 'PASS 1.4/1.5 cross-border eligibility fails closed both ways (M0 9.2)';

  -- ============================================================ 2. location
  raise notice '-- 2. no coordinate, cell index or distance escapes';

  select f.distance_band into v_band
    from app.discovery_feed(v_alice) f where f.subject_id = v_bob;
  if v_band is null then
    raise exception 'FAIL 2.1: no band served for a placed pair';
  end if;
  if v_band ~ '^[0-9.]+$' then
    raise exception 'FAIL 2.2: the band looks like a number (%) — that is a distance',
      v_band;
  end if;
  raise notice 'PASS 2.1/2.2 an i18n band key is served, not a distance (%)', v_band;

  -- The feed's column list is the contract. A coordinate or cell column added later
  -- would pass every other test in this file silently.
  select count(*) into v_n
    from information_schema.routines r
    join information_schema.parameters p
      on p.specific_name = r.specific_name
   where r.routine_schema = 'app'
     and r.routine_name = 'discovery_feed'
     and p.parameter_mode = 'OUT'
     and (p.parameter_name ~* 'lat|lon|coord|cell|metre|meter|km|distance_m');
  if v_n <> 0 then
    raise exception 'FAIL 2.3: discovery_feed returns % positional column(s)', v_n;
  end if;
  raise notice 'PASS 2.3 discovery_feed exposes no coordinate, cell or metre column';

  -- Dan is 90 cells away, well beyond the 50 km preference at the test resolution.
  if exists (select 1 from app.discovery_feed(v_alice) f where f.subject_id = v_dan) then
    raise exception 'FAIL 2.4: a candidate beyond max_distance_km was served';
  end if;
  raise notice 'PASS 2.4 the distance filter runs server-side';

  -- ============================================================ 3. D-M5-10
  raise notice '-- 3. hide my distance suppresses the band without costing reach';

  update app.profile_preferences set hide_distance = true where user_id = v_bob;

  select count(*) into v_n from app.discovery_feed(v_alice) f where f.subject_id = v_bob;
  if v_n <> 1 then
    raise exception 'FAIL 3.1: hiding distance removed the user from results';
  end if;

  select f.distance_band into v_band
    from app.discovery_feed(v_alice) f where f.subject_id = v_bob;
  if v_band is not null then
    raise exception 'FAIL 3.2: the band was served despite hide_distance';
  end if;
  raise notice 'PASS 3.1/3.2 band suppressed, candidate still reachable (D-M5-10)';

  update app.profile_preferences set hide_distance = false where user_id = v_bob;

  -- ============================================================ 4. policy versioning
  raise notice '-- 4. both policy versions are recorded (rule 45)';

  select * into v_rec from app.discovery_feed(v_alice) f where f.subject_id = v_bob;
  if v_rec.policy_a_id is null or v_rec.policy_a_version is null
     or v_rec.policy_b_id is null or v_rec.policy_b_version is null then
    raise exception 'FAIL 4.1: a feed row could not name both policy versions';
  end if;
  if v_rec.effective_ceiling is null then
    raise exception 'FAIL 4.2: no effective ceiling on a feed row';
  end if;
  raise notice 'PASS 4.1/4.2 feed rows name both policies and the pair ceiling';

  -- Rule 11: per-pair rules take the STRICTER of the two. Alice (CA-ON, flirty) seeing
  -- Erin (US-TX, romantic) must be held at romantic — not at Alice's own ceiling, which
  -- is the mistake this asserts against.
  select f.effective_ceiling into v_ceiling
    from app.discovery_feed(v_alice) f where f.subject_id = v_erin;
  if v_ceiling is null then
    raise exception 'FAIL 4.3: no cross-border candidate served';
  end if;
  if v_ceiling <> 'romantic' then
    raise exception 'FAIL 4.4: pair ceiling is % — expected the STRICTER romantic, '
      'not the asker''s own flirty', v_ceiling;
  end if;
  raise notice 'PASS 4.3/4.4 the pair ceiling is the stricter of the two (%)', v_ceiling;

  -- And symmetrically: the stricter side sees the same ceiling, not a looser one.
  select f.effective_ceiling into v_ceiling
    from app.discovery_feed(v_erin) f where f.subject_id = v_alice;
  if v_ceiling <> 'romantic' then
    raise exception 'FAIL 4.5: the ceiling is not symmetric (% from the other side)',
      v_ceiling;
  end if;
  raise notice 'PASS 4.5 the pair ceiling is symmetric';

  -- ============================================================ 5. no self-decide
  raise notice '-- 5. a user may not decide on themselves';
  begin
    perform app.record_discovery_decision(v_alice, v_alice, 'like');
    raise exception 'FAIL 5.1: a self-decision was accepted';
  exception when check_violation then
    raise notice 'PASS 5.1 a self-decision is refused';
  end;

  if exists (select 1 from app.discovery_feed(v_alice) f where f.subject_id = v_alice)
  then
    raise exception 'FAIL 5.2: a user appeared in their own feed';
  end if;
  raise notice 'PASS 5.2 a user never appears in their own feed';

  -- ============================================================ 6. THE EXIT GATE
  raise notice '-- 6. two-user match E2E (the M6 exit gate)';

  select m.matched, m.match_id into v_matched, v_match
    from app.record_discovery_decision(v_alice, v_bob, 'like') m;
  if v_matched then
    raise exception 'FAIL 6.1: a one-sided like produced a match';
  end if;
  raise notice 'PASS 6.1 a one-sided like does NOT match';

  -- Bob no longer sees Alice? He should: HER decision does not consume HIS feed.
  if not exists (select 1 from app.discovery_feed(v_bob) f where f.subject_id = v_alice)
  then
    raise exception 'FAIL 6.2: one user''s decision removed them from the other''s feed';
  end if;
  raise notice 'PASS 6.2 a decision is one-directional in the feed';

  select m.matched, m.match_id, m.effective_ceiling
    into v_matched, v_match, v_ceiling
    from app.record_discovery_decision(v_bob, v_alice, 'like') m;
  if not v_matched or v_match is null then
    raise exception 'FAIL 6.3: a mutual like did NOT produce a match';
  end if;
  raise notice 'PASS 6.3 a mutual like produces a match (%)', v_match;

  select count(*) into v_n from app.matches
   where ended_at is null
     and user_lo = least(v_alice, v_bob) and user_hi = greatest(v_alice, v_bob);
  if v_n <> 1 then
    raise exception 'FAIL 6.4: % live match rows for one pair', v_n;
  end if;
  raise notice 'PASS 6.4 exactly one row for the pair, not one per side';

  -- Both sides see it, with the same match id.
  select count(*) into v_n from app.list_matches(v_alice) l where l.match_id = v_match;
  if v_n <> 1 then raise exception 'FAIL 6.5: actor cannot see the match'; end if;
  select count(*) into v_n from app.list_matches(v_bob) l where l.match_id = v_match;
  if v_n <> 1 then raise exception 'FAIL 6.6: counterparty cannot see the match'; end if;
  raise notice 'PASS 6.5/6.6 both users see the SAME match id';

  -- A match is not a connection (CN-03, FDD B3).
  select l.connected into v_ok from app.list_matches(v_alice) l
   where l.match_id = v_match;
  if v_ok then
    raise exception 'FAIL 6.7: a match reported itself as a connection';
  end if;
  raise notice 'PASS 6.7 a match is NOT a connection (CN-03; connections are M8)';

  -- The match is audited, in the same transaction as the state change (rule 44).
  if not exists (select 1 from audit.events
                  where event_type = 'match.created'
                    and subject_id = v_match::text) then
    raise exception 'FAIL 6.8: no audit row for the match';
  end if;
  raise notice 'PASS 6.8 the match is in the append-only audit ledger (rule 44)';

  -- Re-deciding is idempotent, not a second match.
  perform app.record_discovery_decision(v_bob, v_alice, 'like');
  select count(*) into v_n from app.matches
   where ended_at is null
     and user_lo = least(v_alice, v_bob) and user_hi = greatest(v_alice, v_bob);
  if v_n <> 1 then
    raise exception 'FAIL 6.9: re-deciding created a second match';
  end if;
  raise notice 'PASS 6.9 re-deciding is idempotent';

  -- ============================================================ 7. disclosure parity
  raise notice '-- 7. a refusal is shaped like a non-match (TDD E2)';

  select m.matched, m.match_id into v_matched, v_match
    from app.record_discovery_decision(v_carol, v_alice, 'like') m;
  if v_matched then
    raise exception 'FAIL 7.1: an ineligible actor produced a match';
  end if;
  if v_match is not null then
    raise exception 'FAIL 7.2: a refusal returned a match id';
  end if;
  raise notice 'PASS 7.1/7.2 an ineligible actor gets the same shape as a decline';

  if exists (select 1 from app.discovery_decisions
              where actor_id = v_carol and subject_id = v_alice) then
    raise exception 'FAIL 7.3: a refused decision was still recorded';
  end if;
  raise notice 'PASS 7.3 a refused decision writes nothing';

  -- ============================================================ 8. pass never matches
  raise notice '-- 8. a pass never matches';
  perform app.record_discovery_decision(v_alice, v_dan, 'like');
  select m.matched into v_matched
    from app.record_discovery_decision(v_dan, v_alice, 'pass') m;
  if v_matched then
    raise exception 'FAIL 8.1: a pass against a like produced a match';
  end if;
  raise notice 'PASS 8.1 a pass never produces a match';

  -- ============================================================ 9. ineligible vanishes
  raise notice '-- 9. a counterparty who becomes ineligible disappears';
  update app.users set age_eligibility_state = 'ineligible' where id = v_bob;
  if exists (select 1 from app.list_matches(v_alice) l where l.match_id = v_match) then
    raise exception 'FAIL 9.1: an ineligible counterparty still appears in matches';
  end if;
  raise notice 'PASS 9.1 an ineligible counterparty leaves the match list (rule 63)';
  update app.users set age_eligibility_state = 'eligible' where id = v_bob;

  raise notice '== 130 discovery and matching: all groups passed';
end $$;

-- ---------------------------------------------------------------- 10. sole writer
-- Outside the DO block so the grants are examined as the platform sees them.
do $$
declare v_n integer;
begin
  raise notice '-- 10. the domain layer is the sole writer (rule 42)';

  select count(*) into v_n
    from information_schema.role_table_grants
   where table_schema = 'app'
     and table_name in ('discovery_decisions', 'matches', 'metric_daily',
                        'location_resolution_validations')
     and grantee in ('authenticated', 'anon')
     and privilege_type in ('INSERT', 'UPDATE', 'DELETE');
  if v_n <> 0 then
    raise exception 'FAIL 10.1: % client write grant(s) on M6 tables', v_n;
  end if;
  raise notice 'PASS 10.1 no client INSERT/UPDATE/DELETE grant on any M6 table';

  select count(*) into v_n from pg_policies
   where schemaname = 'app'
     and tablename in ('discovery_decisions', 'matches')
     and cmd in ('INSERT', 'UPDATE', 'DELETE', 'ALL');
  if v_n <> 0 then
    raise exception 'FAIL 10.2: % write RLS policy on M6 tables', v_n;
  end if;
  raise notice 'PASS 10.2 no write RLS policy exists to be mistaken for a write path';

  select count(*) into v_n from pg_tables
   where schemaname = 'app'
     and tablename in ('discovery_decisions', 'matches', 'metric_daily',
                       'location_resolution_validations')
     and not rowsecurity;
  if v_n <> 0 then
    raise exception 'FAIL 10.3: % M6 table(s) without RLS', v_n;
  end if;
  raise notice 'PASS 10.3 RLS is on every M6 table';
end $$;

-- ---------------------------------------------------------------- 11. D-M5-07
do $$
declare v_row app.location_resolution_validations;
begin
  raise notice '-- 11. the location resolution validation (D-M5-07, rule 51)';

  v_row := app.validate_location_resolution(5);
  if v_row.id is null then
    raise exception 'FAIL 11.1: the validation produced no record';
  end if;
  raise notice 'PASS 11.1 the validation records a measurement, not an assertion';

  -- The fixtures place four users in three distinct cells, so k = 1 somewhere. The
  -- validation MUST fail on that. A test that only exercised the happy path would let
  -- an unvalidated control through, which is the thing rule 58 is about.
  if v_row.passed then
    raise exception 'FAIL 11.2: validation passed despite singleton cells (min k = %)',
      v_row.min_cell_k;
  end if;
  if v_row.singleton_cells = 0 then
    raise exception 'FAIL 11.3: singleton cells were not detected';
  end if;
  raise notice 'PASS 11.2/11.3 a singleton cell FAILS the privacy half (min k=%, % singletons)',
    v_row.min_cell_k, v_row.singleton_cells;

  if v_row.note not ilike '%privacy%' then
    raise exception 'FAIL 11.4: the failure does not say what failed';
  end if;
  raise notice 'PASS 11.4 the failure names which half failed and why';
end $$;

-- ---------------------------------------------------------------- 12. M0 6.1
do $$
declare v_v bigint; v_n integer; v_jur text;
begin
  raise notice '-- 12. jurisdiction- and locale-segmented analytics (M0 6.1)';
  select code into v_jur from policy.jurisdictions limit 1;

  perform app.record_metric('discovery.feed_served', v_jur, 'en-CA');
  perform app.record_metric('discovery.feed_served', v_jur, 'en-CA', 2);
  perform app.record_metric('discovery.feed_served', v_jur, 'fr-CA');

  select value into v_v from app.metric_daily
   where metric = 'discovery.feed_served' and jurisdiction_code = v_jur
     and locale = 'en-CA';
  if v_v <> 3 then raise exception 'FAIL 12.1: counter is % not 3', v_v; end if;

  select count(*) into v_n from app.metric_daily
   where metric = 'discovery.feed_served' and jurisdiction_code = v_jur;
  if v_n <> 2 then
    raise exception 'FAIL 12.2: locales were not segmented (% row(s))', v_n;
  end if;
  raise notice 'PASS 12.1/12.2 counters segment by jurisdiction AND locale';

  -- The signature is the control: there is no parameter that could carry a user id.
  select count(*) into v_n
    from information_schema.parameters p
    join information_schema.routines r on r.specific_name = p.specific_name
   where r.routine_schema = 'app' and r.routine_name = 'record_metric'
     and p.parameter_name ~* 'user|subject|actor|account';
  if v_n <> 0 then
    raise exception 'FAIL 12.3: record_metric accepts a user-shaped parameter';
  end if;
  raise notice 'PASS 12.3 record_metric cannot be passed a user id (rule 50)';

  select count(*) into v_n from information_schema.columns
   where table_schema = 'app' and table_name = 'metric_daily'
     and column_name ~* 'user|actor|subject|session|device';
  if v_n <> 0 then
    raise exception 'FAIL 12.4: metric_daily has a user-shaped column';
  end if;
  raise notice 'PASS 12.4 metric_daily holds no per-user column';
end $$;

rollback;
