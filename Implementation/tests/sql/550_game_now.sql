-- 550_game_now.sql — functional completion (2026-11-25): migration 0110. FDD 5.5, M0 S2, M1 PL-04..07, PL-10.
--
--   E. ELIGIBILITY: a compatible pair is compatible (positive control); an ineligible, blocked or passed-on person
--      never is; nor is a pair kept apart after a pairing that did not start.
--   P. POOL: entering searches; a second compatible person is paired with whoever waited longest, on their game;
--      both leave the pool; an inert account cannot enter; leaving is never refused; an expired entry is
--      `unavailable` (PL-07).
--   D. DECISION PRIVACY (rule 29): each person sees only their own decision before the window ends; a decline is
--      NOT revealed early; at the end both see the same `closed`; answers are final.
--   S. START: two accepts start an ordinary session at Icebreaker with no match, the policy versions recorded.
--   G. GRANTS, RLS, inventory.
--
-- Fixture: suite 130's discoverable-profile helpers (m6.mk_user, m6.place), spliced verbatim.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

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
  al uuid; bo uuid; ca uuid; da uuid; ev uuid; fi uuid;
  st record; st2 record; v_err text; o text; pid uuid; sess app.game_sessions;
begin
  al := m6.mk_user('alice', 'CA-ON', 'eligible', date '1995-03-04');
  bo := m6.mk_user('bob',   'CA-ON', 'eligible', date '1994-07-19');
  ca := m6.mk_user('carol', 'CA-ON', 'unknown',  date '1996-01-30');
  da := m6.mk_user('dan',   'CA-ON', 'eligible', date '1990-11-02');
  ev := m6.mk_user('eve',   'CA-ON', 'eligible', date '1992-02-02');
  fi := m6.mk_user('finn',  'CA-ON', 'eligible', date '1991-06-06');
  perform m6.place(al, 0, 0); perform m6.place(bo, 0, 0); perform m6.place(ca, 0, 0);
  perform m6.place(da, 0, 0); perform m6.place(ev, 0, 0); perform m6.place(fi, 0, 0);

  -- ================================================================ E. eligibility
  perform pg_temp.chk('E1 POSITIVE CONTROL: two eligible, complete, mutually preferred people are compatible',
    app.game_now_compatible(al, bo));
  perform pg_temp.chk('E2 an account that is not eligible never is (rule 63)', not app.game_now_compatible(al, ca));
  perform app.block_user(ev, fi);
  perform pg_temp.chk('E3 a blocked pair never is, in either direction',
    not app.game_now_compatible(ev, fi) and not app.game_now_compatible(fi, ev));
  perform app.record_discovery_decision(fi, da, 'pass');
  perform pg_temp.chk('E4 a pair where one passed on the other never is', not app.game_now_compatible(da, fi));

  -- ================================================================ P. pool
  begin perform app.game_now_enter(ca, 'would_you_rather'); v_err := null;
  exception when insufficient_privilege then v_err := 'refused'; end;
  perform pg_temp.chk('P1 an inert account cannot enter the pool', v_err = 'refused');
  select * into st from app.game_now_enter(al, 'guess_me');
  perform pg_temp.chk('P2 entering alone is `searching`', st.state = 'searching' and st.game_type = 'guess_me');
  perform pg_temp.chk('P3 ...and the pool holds the entry with an expiry from POLICY',
    (select expires_at - entered_at from app.game_now_pool where user_id = al)
      = (select make_interval(mins => pool_minutes) from policy.game_now_settings));
  select * into st from app.game_now_enter(bo, 'would_you_rather');
  perform pg_temp.chk('P4 a compatible second person is PAIRED, on the game of whoever waited longer',
    st.state = 'found' and st.game_type = 'guess_me' and st.counterparty_name = 'alice', st.state || '/' || coalesce(st.counterparty_name, ''));
  pid := st.pairing_id;
  perform pg_temp.chk('P5 both leave the pool', not exists (select 1 from app.game_now_pool where user_id in (al, bo)));

  -- ================================================================ D. decision privacy
  select * into st from app.game_now_status(al);
  perform pg_temp.chk('D1 the first person sees the card too, naming the other', st.state = 'found' and st.counterparty_name = 'bob');
  o := app.game_now_respond(al, pid, true);
  select * into st from app.game_now_status(al);
  select * into st2 from app.game_now_status(bo);
  perform pg_temp.chk('D2 after answering, the caller sees only their OWN decision', st.state = 'decided' and o = 'recorded');
  perform pg_temp.chk('D3 the other still sees `found`: nothing about the first answer', st2.state = 'found' and not st2.decided);
  o := app.game_now_respond(bo, pid, false);
  select * into st from app.game_now_status(al);
  perform pg_temp.chk('D4 a decline is NOT revealed before the window ends (rule 29)', st.state = 'decided' and o = 'recorded');
  begin perform app.game_now_respond(bo, pid, true); v_err := null; exception when check_violation then v_err := 'final'; end;
  perform pg_temp.chk('D5 an answer is final', v_err = 'final');
  -- End the window (test-only, rolled back), then both read the outcome.
  update app.game_now_pairings set decide_by = now() - interval '1 second' where id = pid;
  select * into st from app.game_now_status(al);
  select * into st2 from app.game_now_status(bo);
  perform pg_temp.chk('D6 at the end of the window, both see the SAME `closed`, naming nobody',
    st.state = 'closed' and st2.state = 'closed' and st.counterparty_name is null and st2.counterparty_name is null);
  perform pg_temp.chk('D7 no session was created', (select session_id is null from app.game_now_pairings where id = pid));
  -- D8's first draft re-sent Alice's SAME answer, which is idempotent by design and correctly did not raise
  -- (rule 58: the test was wrong). A CHANGED answer after the window is what must be refused.
  begin perform app.game_now_respond(al, pid, false); v_err := null; exception when check_violation then v_err := 'final'; end;
  perform pg_temp.chk('D8 a changed answer after the window is refused', v_err = 'final');
  perform pg_temp.chk('E5 a pair that did not start is kept apart for the policy period', not app.game_now_compatible(al, bo));

  -- ================================================================ S. start
  select * into st from app.game_now_enter(al, 'would_you_rather');
  perform pg_temp.chk('P6 trying again is `searching` again, not the last result', st.state = 'searching');
  select * into st from app.game_now_enter(da, 'chemistry_cards');
  pid := st.pairing_id;
  perform pg_temp.chk('S0 POSITIVE CONTROL: a new compatible person is paired', st.state = 'found');
  perform app.game_now_respond(da, pid, true);
  perform app.game_now_respond(al, pid, true);
  select * into st from app.game_now_status(al);
  select * into st2 from app.game_now_status(da);
  perform pg_temp.chk('S1 two accepts START it, revealed to both at once',
    st.state = 'started' and st2.state = 'started' and st.session_id = st2.session_id and st.session_id is not null);
  select * into sess from app.game_sessions where id = st.session_id;
  perform pg_temp.chk('S2 an ordinary session, at Icebreaker (rule 15), with NO match',
    sess.intensity_level = 'icebreaker' and sess.match_id is null and sess.status = 'active' and sess.game_type = 'would_you_rather');
  perform pg_temp.chk('S3 the session records both policy versions (rule 45)',
    sess.policy_a_id is not null and sess.policy_b_version is not null);
  perform pg_temp.chk('S4 a pair already playing is not compatible again', not app.game_now_compatible(al, da));

  -- ================================================================ P. leave and expiry
  perform app.game_now_enter(ev, 'would_you_rather');
  perform app.game_now_leave(ev);
  perform pg_temp.chk('P7 leaving removes the entry', not exists (select 1 from app.game_now_pool where user_id = ev));
  perform app.game_now_enter(ev, 'would_you_rather');
  update app.game_now_pool set entered_at = now() - interval '2 hours', expires_at = now() - interval '1 second' where user_id = ev;
  select * into st from app.game_now_status(ev);
  perform pg_temp.chk('P8 an expired entry is `unavailable` (PL-07), and is removed',
    st.state = 'unavailable' and not exists (select 1 from app.game_now_pool where user_id = ev));
  select * into st from app.game_now_status(ev);
  perform pg_temp.chk('P9 ...after which the person is `idle`', st.state = 'idle');

  -- ================================================================ G. grants, RLS, inventory
  perform pg_temp.chk('G1 no client role may execute any 0110 function', not exists (
    select 1 from unnest(array['app.game_now_compatible(uuid,uuid)', 'app.game_now_status(uuid)',
                               'app.game_now_enter(uuid,app.game_type)', 'app.game_now_leave(uuid)',
                               'app.game_now_respond(uuid,uuid,boolean)',
                               'app.game_now_start_session(app.game_now_pairings)']) f,
                  unnest(array['anon', 'authenticated', 'public']) rl
     where has_function_privilege(rl, f::regprocedure, 'execute')));
  perform pg_temp.chk('G2 RLS on both tables', (select bool_and(relrowsecurity) from pg_class
    where oid in ('app.game_now_pool'::regclass, 'app.game_now_pairings'::regclass)));
  perform pg_temp.chk('G3 classified, and exported without the other person''s id or answer',
    (select count(*) from privacy.table_inventory where table_name in ('app.game_now_pool', 'app.game_now_pairings', 'policy.game_now_settings')) = 3
      and not exists (select 1 from privacy.export_rules where table_name = 'app.game_now_pairings'
                        and (columns && array['user_lo', 'user_hi', 'lo_accept', 'hi_accept'])));
  -- AMENDED 2026-11-26 (rule 58): the product owner APPROVED 10 min / 45 s / 24 h (M11-H decision 2); 0113 moved the
  -- row from provisional to approved with the decision recorded. The check still protects that the timings are POLICY
  -- DATA with their decision beside them, never compiled in.
  perform pg_temp.chk('G4 the timings are policy data, approved by a recorded decision',
    (select not provisional and review_due is not null and decision_ref like '%2026-11-26%'
       from policy.game_now_settings));
end $$;

select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '550_game_now: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 or (select count(*) from t) < 30 then
    raise exception '550_game_now FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: Game Now pairs only compatible people and keeps every decision private';
end $$;

rollback;
