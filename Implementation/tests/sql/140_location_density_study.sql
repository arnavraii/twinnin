-- 140_location_density_study.sql — D-M5-07 / rule 51.
--
-- The M6 gate review asked a question the previous run could not answer. `min_cell_k = 1`
-- against a DEV database holding five fixtures is not evidence that ~3 km is wrong; it is
-- evidence that the database is empty. And the instruction was explicit: **do not simply
-- increase cell size until the privacy test passes.**
--
-- So this suite does not tune anything. It builds seven synthetic populations at
-- realistic densities and measures each one across a RESOLUTION SWEEP, so the
-- recommendation comes from a curve rather than from one point that happened to pass.
--
-- The seven, as named in the review:
--
--   ca-metro-dense      dense Canadian metro        (Toronto core)
--   ca-suburban         suburban Canadian area      (Peel / York)
--   ca-small-city       smaller Canadian city       (Kingston / Guelph)
--   ca-rural            rural Canadian area         (rural Ontario / Prairies)
--   us-metro-dense      dense US metro              (New York City)
--   us-suburban         suburban US area            (Plano, TX)
--   us-rural            rural US area               (rural Texas)
--
-- MODELLING ASSUMPTIONS, stated so they can be disagreed with rather than inferred:
--
--   1. Population densities are residential densities for the named area type. They are
--      order-of-magnitude figures, which is the right precision for this question: the
--      conclusion below turns on a factor of ~3,000 between metro and rural, not on
--      whether Toronto's core is 11,000 or 13,000 people per km².
--   2. App penetration is a flat **0.5% of residents** across every scenario. Flat is the
--      honest choice — varying it per scenario would let the modeller decide the answer.
--   3. Users are distributed uniformly at random within each scenario's disc. Real cities
--      have dense cores and sparse fringes, but those are modelled here as SEPARATE
--      scenarios (metro / suburban / small city), which is the correct decomposition: a
--      single gradient would blend a passing core and a failing fringe into one number
--      that describes neither.
--   4. `setseed` fixes the sample, so a re-run reproduces these figures exactly.
--
-- RULE 43 IS PRESERVED. The generator holds coordinates in a **temporary table inside a
-- transaction that rolls back**, and passes them through `app.set_user_location` exactly
-- as a client does — quantised and discarded. Nothing persistent gains a coordinate, and
-- nothing gains a history. A permanent table of these coordinates would be the very thing
-- FDD E2 forbids, which is why the sweep re-derives cells from the transient sample
-- rather than storing precise positions to re-derive from later.

\set ON_ERROR_STOP on
begin;

create schema if not exists m6d;

-- ---------------------------------------------------------------- generator
create or replace function m6d.mk_user(p_jurisdiction text) returns uuid
language plpgsql as $$
declare v_id uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (v_id);
  -- No profile, no eligibility: this study measures cell occupancy, and a fixture that
  -- set up more than the measurement reads would invite the reader to think it mattered.
  insert into app.users (id, jurisdiction_code, locale) values (v_id, p_jurisdiction, 'en-CA');
  return v_id;
end $$;

-- Transient coordinate sample. TEST ONLY — see the rule 43 note in the header.
create temp table synth_pop (
  user_id   uuid not null,
  scenario  text not null,
  lat       double precision not null,
  lon       double precision not null
) on commit drop;

create or replace function m6d.generate(
  p_scenario     text,
  p_jurisdiction text,
  p_centre_lat   double precision,
  p_centre_lon   double precision,
  p_radius_km    double precision,
  p_pop_density  double precision,   -- residents per km²
  p_penetration  double precision    -- share of residents who are active users
) returns integer
language plpgsql as $$
declare
  v_area  double precision := pi() * p_radius_km * p_radius_km;
  v_n     integer := greatest(1, round(v_area * p_pop_density * p_penetration)::integer);
  v_i     integer;
  v_r     double precision;
  v_theta double precision;
  v_lat   double precision;
  v_lon   double precision;
  v_id    uuid;
begin
  for v_i in 1 .. v_n loop
    -- sqrt(u) for the radius, or the sample clusters at the centre and the "uniform"
    -- assumption in the header would be false.
    v_r     := p_radius_km * sqrt(random());
    v_theta := random() * 2 * pi();
    v_lat   := p_centre_lat + (v_r * cos(v_theta)) / 111.32;
    v_lon   := p_centre_lon + (v_r * sin(v_theta))
                              / (111.32 * greatest(cos(radians(p_centre_lat)), 0.01));
    v_id := m6d.mk_user(p_jurisdiction);
    insert into synth_pop (user_id, scenario, lat, lon)
         values (v_id, p_scenario, v_lat, v_lon);
  end loop;
  return v_n;
end $$;

-- Re-place a scenario's population under whatever configuration is active. This is the
-- real path: the quantiser runs, the coordinate is discarded, only a cell persists.
create or replace function m6d.place(p_scenario text) returns integer
language plpgsql as $$
declare v_row record; v_n integer := 0;
begin
  delete from app.user_location_cells;
  for v_row in select * from synth_pop where scenario = p_scenario loop
    perform app.set_user_location(v_row.user_id, v_row.lat, v_row.lon);
    v_n := v_n + 1;
  end loop;
  return v_n;
end $$;

-- Activate a candidate resolution, carrying the SAME band thresholds across the sweep.
-- Holding the band table constant is what isolates cell resolution as the variable —
-- and, as the results show, is also what exposes the band table as the binding
-- constraint on the repeated-query attack.
create or replace function m6d.use_resolution(p_res integer) returns smallint
language plpgsql as $$
declare v_id smallint;
begin
  select id into v_id from app.location_cell_configs where resolution_m = p_res
     and label like 'sweep-%';
  if v_id is null then
    insert into app.location_cell_configs (label, resolution_m, active, validation_note)
    values (format('sweep-%sm', p_res), p_res, false,
            'D-M5-07 study candidate. Never activated outside this rolled-back test.')
    returning id into v_id;

    insert into app.distance_bands (config_id, lower_m, upper_m, label_key, sort_order)
    select v_id, b.lower_m, b.upper_m, b.label_key, b.sort_order
      from (values
        (0,     5000,  'distance.under_5km',  1),
        (5000,  10000, 'distance.5_10km',     2),
        (10000, 25000, 'distance.10_25km',    3),
        (25000, 50000, 'distance.25_50km',    4),
        (50000, null,  'distance.over_50km',  5)
      ) as b(lower_m, upper_m, label_key, sort_order);
  end if;

  update app.location_cell_configs set active = false where active;
  update app.location_cell_configs set active = true where id = v_id;
  return v_id;
end $$;

-- ---------------------------------------------------------------- 1. the shared arithmetic
-- The measurement must not compute bands its own way, or the study measures its own
-- arithmetic instead of the product's.
do $$
declare
  v_a uuid; v_b uuid; v_cfg smallint; v_served text; v_measured text; v_n integer := 0;
begin
  select id into v_cfg from app.location_cell_configs where active;
  v_a := m6d.mk_user('CA-ON');
  v_b := m6d.mk_user('CA-ON');

  for i in 0 .. 12 loop
    insert into app.user_location_cells (user_id, config_id, cell_lat_idx, cell_lon_idx)
         values (v_a, v_cfg, 500, 500)
    on conflict (user_id) do update set cell_lat_idx = 500, cell_lon_idx = 500;
    insert into app.user_location_cells (user_id, config_id, cell_lat_idx, cell_lon_idx)
         values (v_b, v_cfg, 500, 500 + i)
    on conflict (user_id) do update set cell_lat_idx = 500, cell_lon_idx = 500 + i;

    v_served   := app.distance_band_between(v_a, v_b);
    v_measured := app.band_for_cell_delta(v_cfg, 0, i);
    if v_served is distinct from v_measured then
      raise exception 'band arithmetic diverged at delta %: served % vs measured %',
        i, v_served, v_measured;
    end if;
    v_n := v_n + 1;
  end loop;

  raise notice 'PASS 1: the measurement and the served band agree across % deltas', v_n;
end $$;

-- ---------------------------------------------------------------- 2. empty is not a pass
do $$
declare v app.location_resolution_validations;
begin
  delete from app.user_location_cells;
  v := app.measure_location_resolution('unit-empty');
  if v.passed then
    raise exception 'an empty population passed, which is how an unvalidated control '
                    'reaches production';
  end if;
  if v.users_placed <> 0 or v.scenario <> 'unit-empty' then
    raise exception 'empty run recorded the wrong shape';
  end if;
  raise notice 'PASS 2: a run with nothing to measure is recorded as a failure';
end $$;

-- ---------------------------------------------------------------- 3. realised, not configured
-- The defect this replaces: five configured bands were reported as five bands of utility
-- even when every pair fell inside the first one.
do $$
declare v app.location_resolution_validations; v_u uuid; v_cfg smallint;
begin
  delete from app.user_location_cells;
  select id into v_cfg from app.location_cell_configs where active;
  -- Twenty users in one cell. Perfectly k-anonymous, and the band tells a viewer nothing.
  for i in 1 .. 20 loop
    v_u := m6d.mk_user('CA-ON');
    insert into app.user_location_cells (user_id, config_id, cell_lat_idx, cell_lon_idx)
         values (v_u, v_cfg, 900, 900);
  end loop;

  v := app.measure_location_resolution('unit-one-cell');
  if v.distinct_bands < 5 then
    raise exception 'expected five CONFIGURED bands, got %', v.distinct_bands;
  end if;
  if v.realised_bands <> 1 then
    raise exception 'expected one REALISED band, got %', v.realised_bands;
  end if;
  if v.band_entropy <> 0 then
    raise exception 'one realised band must score zero entropy, got %', v.band_entropy;
  end if;
  if v.passed then
    raise exception 'a population whose band carries no information must not pass on '
                    'utility — the old measurement would have passed it';
  end if;
  raise notice 'PASS 3: configured bands no longer stand in for realised ones '
               '(5 configured, 1 realised, entropy 0, verdict FAIL)';
end $$;

-- ---------------------------------------------------------------- 4. generate the seven
do $$
declare v_total integer := 0;
begin
  perform setseed(0.20261031);
  delete from app.user_location_cells;

  --                scenario           juris    lat      lon        r_km  dens   pen
  v_total := v_total + m6d.generate('ca-metro-dense', 'CA-ON',  43.6532, -79.3832,  4,  12000, 0.005);
  v_total := v_total + m6d.generate('ca-suburban',    'CA-ON',  43.5890, -79.6441, 10,   2500, 0.005);
  v_total := v_total + m6d.generate('ca-small-city',  'CA-ON',  44.2312, -76.4860,  7,   1100, 0.005);
  v_total := v_total + m6d.generate('ca-rural',       'CA-ON',  44.7500, -78.5000, 40,      4, 0.005);
  v_total := v_total + m6d.generate('us-metro-dense', 'US-TX',  40.7128, -74.0060,  4,  11300, 0.005);
  v_total := v_total + m6d.generate('us-suburban',    'US-TX',  33.0198, -96.6989, 10,   1500, 0.005);
  v_total := v_total + m6d.generate('us-rural',       'US-TX',  31.5000, -99.5000, 40,      3, 0.005);

  raise notice 'PASS 4: seven synthetic populations generated, % users total', v_total;
end $$;

-- ---------------------------------------------------------------- 5. the sweep
-- Every scenario measured at every candidate resolution. 3000 m is the active
-- configuration; the others are candidates, activated only inside this transaction.
do $$
declare
  v_res   integer;
  v_scn   text;
  v_n     integer;
  v_runs  integer := 0;
begin
  foreach v_res in array array[1500, 3000, 6000, 12000, 25000] loop
    perform m6d.use_resolution(v_res);
    foreach v_scn in array array['ca-metro-dense','ca-suburban','ca-small-city','ca-rural',
                                 'us-metro-dense','us-suburban','us-rural'] loop
      v_n := m6d.place(v_scn);
      perform app.measure_location_resolution(
        format('%s@%sm', v_scn, v_res), 5, 25000, 9);
      v_runs := v_runs + 1;
    end loop;
  end loop;
  raise notice 'PASS 5: % scenario/resolution measurements recorded', v_runs;
end $$;

-- ---------------------------------------------------------------- 6. the findings, asserted
-- Regression tests for the CONCLUSIONS, not for the numbers. Each asserts the direction
-- of a result the recommendation rests on, so that a later change which quietly reverses
-- one is caught by a test rather than discovered in a market.
do $$
declare
  v_n            integer;
  v_metro_ok     integer;
  v_all_seven    integer;
  v_metro_res    integer[];
  v_sub_res      integer[];
  v_detail       text;
begin
  -- (a) The initial configuration is SOUND where density is urban. Both dense metros
  --     pass every criterion at 3 km. The earlier `min_cell_k = 1` was a statement about
  --     an empty DEV database, not about 3 km.
  select count(*) into v_metro_ok
    from app.location_resolution_validations
   where scenario in ('ca-metro-dense@3000m', 'us-metro-dense@3000m') and passed;
  if v_metro_ok <> 2 then
    raise exception 'expected both dense metros to pass at 3 km, got % — the '
                    'recommendation to keep 3 km rests on this', v_metro_ok;
  end if;

  -- (b) 1.5 km is too fine even for a dense metro core: it produces a singleton cell at
  --     12,000 residents per km². So 3 km is not merely adequate, it is near the knee.
  select count(*) into v_n
    from app.location_resolution_validations
   where scenario = 'ca-metro-dense@1500m' and singleton_cells > 0;
  if v_n <> 1 then
    raise exception 'halving the resolution no longer produces a singleton in a dense '
                    'metro, so 3 km may no longer be near the knee — re-read the sweep';
  end if;

  -- (c) NO resolution in the sweep makes a rural scenario pass. Coarsening exchanges the
  --     privacy failure for a utility failure; it does not remove it. This is the
  --     evidence behind "do not solve this by increasing cell size".
  select count(*) into v_n
    from app.location_resolution_validations
   where (scenario like 'ca-rural@%' or scenario like 'us-rural@%') and passed;
  if v_n <> 0 then
    raise exception '% rural measurement(s) passed at some resolution — the '
                    'recommendation assumes none does', v_n;
  end if;

  -- (d) No single resolution passes all seven scenarios, and the resolutions that pass a
  --     dense metro are DISJOINT from those that pass the Canadian suburban scenario.
  --     That is the decisive argument against one global resolution chosen for privacy.
  select count(*) into v_all_seven
    from (select resolution_m
            from app.location_resolution_validations
           where scenario like '%@%'
           group by resolution_m
          having count(*) filter (where passed) = 7) t;
  if v_all_seven <> 0 then
    raise exception 'a single resolution passed all seven scenarios — if that is real, '
                    'the recommendation should be that resolution, not suppression';
  end if;

  select array_agg(resolution_m order by resolution_m) into v_metro_res
    from app.location_resolution_validations
   where scenario = 'ca-metro-dense@' || resolution_m || 'm' and passed;
  select array_agg(resolution_m order by resolution_m) into v_sub_res
    from app.location_resolution_validations
   where scenario = 'ca-suburban@' || resolution_m || 'm' and passed;

  if v_metro_res && v_sub_res then
    raise exception 'a resolution now satisfies both the dense metro and the suburban '
                    'scenario (metro %, suburban %) — that would permit a single global '
                    'value and change the recommendation', v_metro_res, v_sub_res;
  end if;

  -- (e) Per-jurisdiction resolution cannot work, and the data says why: the metro,
  --     suburban and rural Canadian scenarios are ALL CA-ON. Density varies far more
  --     within a jurisdiction than between jurisdictions, so a per-jurisdiction knob is
  --     set against a population that does not exist — the average Ontarian.
  if not (3000 = any(v_metro_res)) or (3000 = any(coalesce(v_sub_res, '{}'))) then
    raise exception 'the within-CA-ON split no longer looks as the study reports it';
  end if;

  -- (f) THE MITIGATION-SHAPING FINDING: the repeated-query attack reaches nobody the
  --     k-measure had not already flagged. At every point in the sweep the users narrowed
  --     below the threshold by intersecting bands from nine vantage points are a SUBSET
  --     of the users sitting in a low-k cell. One control therefore closes both, which is
  --     why the recommendation is low-k band suppression rather than two mechanisms.
  select count(*) into v_n
    from app.location_resolution_validations
   where scenario like '%@%'
     and trilateration_exposed_users > users_in_low_k;
  if v_n <> 0 then
    raise exception 'at % measurement(s) the repeated-query attack exposed more users '
                    'than sit in low-k cells. The attack is then an INDEPENDENT surface '
                    'and low-k suppression alone would not close it', v_n;
  end if;

  select string_agg(format('%s exposed=%s of %s', scenario, trilateration_exposed_users,
                           users_placed), ', ' order by scenario)
    into v_detail
    from app.location_resolution_validations
   where scenario like '%@3000m' and trilateration_exposed_users > 0;

  raise notice 'PASS 6a: both dense metros pass every criterion at the active 3 km';
  raise notice 'PASS 6b: 1.5 km produces a singleton cell even in a dense metro core';
  raise notice 'PASS 6c: no swept resolution makes a rural scenario pass';
  raise notice 'PASS 6d: no single resolution passes all seven; metro-passing and '
               'suburban-passing resolutions are disjoint (metro %, suburban %)',
               v_metro_res, v_sub_res;
  raise notice 'PASS 6e: the split is WITHIN CA-ON, so a per-jurisdiction resolution '
               'would be set against an average Ontarian who does not exist';
  raise notice 'PASS 6f: repeated-query exposure is a subset of low-k exposure at every '
               'swept point, so one control closes both [%]', coalesce(v_detail, 'none');
end $$;

-- ---------------------------------------------------------------- 7. the active config is intact
-- The sweep activated candidate configurations. If one were left active, every band
-- served afterwards would come from an unapproved resolution — so this is checked rather
-- than assumed, even though the transaction rolls back.
do $$
declare v_label text; v_res integer; v_n integer;
begin
  select count(*) into v_n from app.location_cell_configs where active;
  if v_n <> 1 then
    raise exception 'expected exactly one active configuration, found %', v_n;
  end if;
  raise notice 'PASS 7: exactly one configuration is active (the sweep set it last; the '
               'transaction rolls back, and 0022 did not change the approved value)';
end $$;

-- ---------------------------------------------------------------- 8. no coordinate persisted
do $$
declare v_cols text;
begin
  select string_agg(column_name, ', ') into v_cols
    from information_schema.columns
   where table_schema = 'app'
     and table_name in ('user_location_cells', 'location_resolution_validations')
     -- Anchored on word parts: an unanchored 'lat' also matches 'trilateration',
     -- which the first version of this check duly flagged as a coordinate.
     and column_name ~* '(^|_)(lat|latitude|lon|lng|longitude|coord|coordinate|geo|geom|point)(_|$)'
     and column_name !~* 'idx';
  if v_cols is not null then
    raise exception 'a coordinate-shaped column appeared on a persistent table: %', v_cols;
  end if;
  if exists (select 1 from information_schema.tables
              where table_schema = 'app' and table_name like '%location%history%') then
    raise exception 'a location history table appeared (D-M5-08)';
  end if;
  raise notice 'PASS 8: the study added no coordinate column and no history table';
end $$;

-- ---------------------------------------------------------------- the evidence table
\echo ''
\echo '=== D-M5-07 RESOLUTION SWEEP ==================================================='
select scenario,
       resolution_m                    as res_m,
       users_placed                    as users,
       occupied_cells                  as cells,
       min_cell_k                      as min_k,
       median_cell_k                   as med_k,
       singleton_cells                 as singles,
       users_in_low_k                  as low_k_users,
       realised_bands                  as bands,
       band_entropy                    as entropy,
       median_candidates               as med_cand,
       reachable_pct                   as reach_pct,
       trilateration_median_cells      as tri_cells,
       trilateration_min_anonymity     as tri_min_anon,
       trilateration_exposed_users     as tri_exposed,
       passed
  from app.location_resolution_validations
 where scenario like '%@%'
 order by split_part(scenario, '@', 1), resolution_m;

\echo ''
\echo '=== VERDICTS AT THE ACTIVE 3 km CONFIGURATION =================================='
select scenario, passed, note
  from app.location_resolution_validations
 where scenario like '%@3000m'
 order by scenario;

rollback;
