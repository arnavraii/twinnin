-- 0022 — D-M5-07 density measurement.
--
-- The M6 gate review set a specific instruction: **do not tune the test green.** The
-- previous run reported `min_cell_k = 1` against a DEV population of a handful of users,
-- and that number says nothing about whether ~3 km is the right resolution — it says the
-- DEV database is nearly empty. Raising `resolution_m` until the assertion passes would
-- have been the worst available response: it would have degraded every user's distance
-- band in order to silence a measurement that was never about resolution.
--
-- So this migration does not change the resolution. It changes what is measured, because
-- the existing measurement was too weak to answer the question:
--
--   * **`distinct_bands` counted CONFIGURED bands, not realised ones.** Five rows in
--     `app.distance_bands` were reported as five bands of utility even if every pair in
--     the population fell inside the first one. That measured the configuration, not the
--     data, and it would have passed a population in which the band carried no
--     information at all. `realised_bands` and `band_entropy` replace it.
--
--   * **Nothing measured availability.** A resolution can be perfectly private and still
--     leave a user with nobody to discover. Privacy and utility are a trade-off, so
--     measuring one half and asserting the other is not a trade-off, it is an opinion.
--
--   * **Nothing measured the repeated-query attack.** k-anonymity answers "who shares my
--     cell". It does not answer "can someone who creates accounts at chosen positions
--     intersect the bands they are served and recover my cell". That is the attack that
--     matters for a dating product, and it is measurable.
--
-- Scope: measurement and evidence only. **No change to `resolution_m`, to the band
-- table, or to how a band is served.** The strategy question D-M5-07 asks — one global
-- resolution, per-jurisdiction resolution, or density-adaptive behaviour — is answered in
-- `Milestones/M6/M6-D-M5-07-Density-Study.md` from the evidence this produces, and any
-- resulting change goes through a change request first (rule 2).
--
-- Rule 43 is preserved throughout: nothing here stores a coordinate or a history. The
-- measurement reads `app.user_location_cells`, which is already the coarsest thing we
-- hold, and the scenario generator in `tests/sql/140_location_density_study.sql` passes
-- coordinates transiently through `app.set_user_location` exactly as a client does.

begin;

-- ---------------------------------------------------------------- expand the record
-- Expand/contract (rule 53): columns are added with defaults, nothing is dropped, and the
-- rows written by 0021 remain readable and comparable on the measures they did carry.
alter table app.location_resolution_validations
  add column if not exists scenario text not null default 'active-population',
  add column if not exists resolution_m integer,

  -- privacy, beyond the sparsest cell
  add column if not exists low_k_cells integer not null default 0,
  add column if not exists users_in_low_k integer not null default 0,

  -- utility: what the band actually distinguished, not what was configured
  add column if not exists realised_bands integer not null default 0,
  add column if not exists band_entropy numeric(6,4) not null default 0,

  -- availability: whether there is anyone to discover at all
  add column if not exists median_candidates numeric(10,2) not null default 0,
  add column if not exists p10_candidates integer not null default 0,
  add column if not exists reachable_pct numeric(5,2) not null default 0,
  add column if not exists availability_radius_m integer,

  -- repeated-query resistance
  add column if not exists trilateration_observers smallint,
  add column if not exists trilateration_median_cells integer,
  add column if not exists trilateration_unique_targets integer,
  add column if not exists trilateration_min_anonymity integer,
  add column if not exists trilateration_exposed_users integer;

comment on column app.location_resolution_validations.scenario is
  'Which population was measured. ''active-population'' is the live environment; a named
   scenario is a synthetic density fixture from the D-M5-07 study. Recorded so that a
   passing run against a synthetic metro can never be mistaken for a passing run against
   the environment it was meant to validate.';

comment on column app.location_resolution_validations.realised_bands is
  'Distinct bands ACTUALLY produced across the population''s pairs. Replaces the configured
   band count, which could report five bands of utility for a population whose every pair
   fell inside the first one.';

comment on column app.location_resolution_validations.band_entropy is
  'Shannon entropy of the realised band distribution, normalised against a uniform spread
   over the configured bands. 0 = every pair in one band, the band carries no information.
   1 = pairs spread evenly. A count of distinct bands cannot see a 99/1 split; this can.';

comment on column app.location_resolution_validations.trilateration_median_cells is
  'Repeated-query resistance. An adversary who can create accounts at chosen positions
   learns a BAND from each vantage point; intersecting those bands narrows where the
   target is. This is the median number of occupied cells still consistent with a
   target''s observed band vector. 1 means that target was pinpointed to a single cell.';

comment on column app.location_resolution_validations.trilateration_min_anonymity is
  'The measure the verdict turns on: the SMALLEST number of users still consistent with
   any target''s observed band vector. Cell uniqueness alone is not disclosure — a single
   cell holding three thousand users isolates nobody, and the first version of this
   measure scored exactly that case as a failure. What matters is how few people the
   adversary is left choosing between.';

comment on column app.location_resolution_validations.trilateration_exposed_users is
  'Users whose anonymity set, after intersecting the bands served from every vantage
   point, is smaller than the k-threshold. These are the users a repeated-query adversary
   has effectively located.';

comment on column app.location_resolution_validations.reachable_pct is
  'Share of placed users with at least three candidates inside the availability radius.
   The utility half of the trade-off: a resolution that protects a user perfectly and
   leaves them an empty feed has not been validated, it has been abandoned.';

-- ---------------------------------------------------------------- shared band arithmetic
-- Factored out of app.distance_band_between so that the measurement and the served value
-- cannot drift apart. A study that computed bands its own way would be measuring its own
-- arithmetic, not the product's. Suite 140 asserts the two agree.
create or replace function app.band_for_cell_delta(
  p_config_id smallint,
  p_dlat      integer,
  p_dlon      integer
)
returns text
language sql
stable
as $$
  with d as (
    select c.id,
           sqrt(power(p_dlat::double precision * c.resolution_m, 2)
              + power(p_dlon::double precision * c.resolution_m, 2)) as dist_m
      from app.location_cell_configs c
     where c.id = p_config_id
  )
  select b.label_key
    from d
    join app.distance_bands b on b.config_id = d.id
   where d.dist_m >= b.lower_m
     and (b.upper_m is null or d.dist_m < b.upper_m)
   order by b.sort_order
   limit 1;
$$;

revoke all on function app.band_for_cell_delta from public, anon, authenticated;

comment on function app.band_for_cell_delta is
  'Band key for a cell-index delta. The single implementation of the cell-to-band
   arithmetic, shared by the served value and the D-M5-07 measurement.';

-- Re-expressed in terms of the shared helper. Behaviour is unchanged — including the two
-- refusals, which are the load-bearing part: an unknown cell returns null rather than a
-- guess, and a cross-configuration comparison refuses rather than comparing two
-- different resolutions as though they were one.
create or replace function app.distance_band_between(
  p_user_a uuid,
  p_user_b uuid
)
returns text
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $$
declare
  a app.user_location_cells;
  b app.user_location_cells;
begin
  select * into a from app.user_location_cells where user_id = p_user_a;
  select * into b from app.user_location_cells where user_id = p_user_b;

  if a.user_id is null or b.user_id is null then
    return null;  -- unknown, never guessed
  end if;

  if a.config_id <> b.config_id then
    return null;  -- mid-reconfiguration; refuse rather than compare across resolutions
  end if;

  return app.band_for_cell_delta(
    a.config_id, a.cell_lat_idx - b.cell_lat_idx, a.cell_lon_idx - b.cell_lon_idx);
end;
$$;

revoke all on function app.distance_band_between from public, anon, authenticated;

-- ---------------------------------------------------------------- the measurement
create or replace function app.measure_location_resolution(
  p_scenario    text    default 'active-population',
  p_k_threshold integer default 5,
  p_radius_m    integer default 25000,
  p_observers   integer default 9
)
returns app.location_resolution_validations
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $$
declare
  v_cfg_id       smallint;
  v_res          integer;
  v_configured   integer;
  v_occupied     integer;
  v_placed       integer;
  v_min_k        integer;
  v_median_k     numeric(10,2);
  v_singletons   integer;
  v_low_k        integer;
  v_in_low_k     integer;
  v_realised     integer;
  v_entropy      numeric(6,4);
  v_median_cand  numeric(10,2);
  v_p10_cand     integer;
  v_reach_pct    numeric(5,2);
  v_tri_median   integer;
  v_tri_unique   integer;
  v_tri_min_anon integer;
  v_tri_exposed  integer;
  v_per_axis     integer;
  v_passed       boolean;
  v_note         text;
  v_fail         text[] := '{}';
  v_row          app.location_resolution_validations;
begin
  select id, resolution_m into v_cfg_id, v_res
    from app.location_cell_configs where active;
  if v_cfg_id is null then
    raise exception 'no active location cell configuration' using errcode = 'no_data_found';
  end if;

  select count(*)::integer into v_configured
    from app.distance_bands where config_id = v_cfg_id;

  -- Cell occupancy is the whole input. Note what is NOT here: no coordinate, no
  -- timestamp series, no per-user row. The measurement cannot see more than the product
  -- stores, which is the point — a study that needed finer data than the product keeps
  -- would be evidence that the product keeps too little, or the study too much.
  drop table if exists _occ;
  create temp table _occ as
    select cell_lat_idx as lat, cell_lon_idx as lon, count(*)::integer as k
      from app.user_location_cells
     where config_id = v_cfg_id
     group by 1, 2;

  select count(*)::integer,
         coalesce(sum(k), 0)::integer,
         coalesce(min(k), 0)::integer,
         coalesce(percentile_cont(0.5) within group (order by k), 0)::numeric(10,2),
         coalesce(count(*) filter (where k = 1), 0)::integer,
         coalesce(count(*) filter (where k < p_k_threshold), 0)::integer,
         coalesce(sum(k) filter (where k < p_k_threshold), 0)::integer
    into v_occupied, v_placed, v_min_k, v_median_k, v_singletons, v_low_k, v_in_low_k
    from _occ;

  if v_placed = 0 then
    -- Unchanged from 0021, and still the most important branch in the function: a run
    -- against an empty population measured nothing, so it passed nothing (rule 58).
    insert into app.location_resolution_validations (
        config_id, scenario, resolution_m, occupied_cells, users_placed, min_cell_k,
        median_cell_k, singleton_cells, distinct_bands, k_threshold, passed, note,
        availability_radius_m)
    values (
        v_cfg_id, p_scenario, v_res, 0, 0, 0, 0, 0, v_configured, p_k_threshold, false,
        'No users placed in the active configuration. Nothing was measured, so nothing '
        'passed. Re-run against a populated environment before M6 exit.',
        p_radius_m)
    returning * into v_row;
    return v_row;
  end if;

  -- ------------------------------------------------------------ utility: realised bands
  -- Over cell PAIRS weighted by occupancy, which is exact and costs m^2 rather than n^2.
  -- Same-cell pairs are included: two users in one cell are a real pair at the shortest
  -- band, and excluding them would flatter the spread.
  drop table if exists _bandmix;
  create temp table _bandmix as
    select app.band_for_cell_delta(v_cfg_id, a.lat - b.lat, a.lon - b.lon) as band,
           sum(case when a.lat = b.lat and a.lon = b.lon
                    then a.k::bigint * (a.k - 1)
                    else a.k::bigint * b.k end) as weight
      from _occ a
      join _occ b on true
     group by 1;

  delete from _bandmix where band is null or weight <= 0;

  select count(*)::integer into v_realised from _bandmix;

  -- Normalised against a uniform spread over the CONFIGURED bands, so that a population
  -- using three of five bands evenly scores below one using all five evenly. Normalising
  -- against the realised count instead would score a one-band population as perfect.
  select case
           when v_configured <= 1 or sum(weight) = 0 then 0
           else greatest(0, least(1,
             -sum((weight::numeric / s.total) * log(2.0, weight::numeric / s.total))
             / log(2.0, v_configured::numeric)))
         end
    into v_entropy
    from _bandmix
    cross join (select sum(weight)::numeric as total from _bandmix) s
   group by s.total;

  v_entropy := coalesce(v_entropy, 0);

  -- ------------------------------------------------------------ availability
  drop table if exists _avail;
  create temp table _avail as
    select a.lat, a.lon, a.k,
           greatest(0, (
             select coalesce(sum(b.k), 0)
               from _occ b
              where sqrt(power((a.lat - b.lat)::double precision * v_res, 2)
                       + power((a.lon - b.lon)::double precision * v_res, 2)) <= p_radius_m
           ) - 1)::integer as candidates
      from _occ a;

  -- Per USER, not per cell: a thousand users in one cell and one user alone must not
  -- average into "fine". The expansion is bounded by the placed population.
  with per_user as (
    select v.candidates
      from _avail v, generate_series(1, v.k)
  )
  select coalesce(percentile_cont(0.5) within group (order by candidates), 0)::numeric(10,2),
         coalesce(percentile_disc(0.10) within group (order by candidates), 0)::integer,
         coalesce(round(100.0 * count(*) filter (where candidates >= 3) / count(*), 2), 0)::numeric(5,2)
    into v_median_cand, v_p10_cand, v_reach_pct
    from per_user;

  -- ------------------------------------------------------------ repeated-query attack
  -- The adversary model: someone who can create accounts and place each at a position of
  -- their choosing, read the band served for a target from each, and intersect. They are
  -- not restricted to populated areas, so observers are laid on a grid across the
  -- populated bounding box rather than drawn from occupied cells.
  --
  -- The candidate space IS the occupied cells: the adversary's prior is that their target
  -- is a user, hence somewhere people are. That is the sharpest honest framing — scoring
  -- against every cell in the bounding box, most of them empty, would flatter us.
  v_per_axis := greatest(2, ceil(sqrt(p_observers::numeric))::integer);

  drop table if exists _obs;
  create temp table _obs as
    with box as (
      select min(lat) as lat0, max(lat) as lat1, min(lon) as lon0, max(lon) as lon1
        from _occ
    )
    select (box.lat0 + ((box.lat1 - box.lat0) * gi / greatest(1, v_per_axis - 1)))::integer as lat,
           (box.lon0 + ((box.lon1 - box.lon0) * gj / greatest(1, v_per_axis - 1)))::integer as lon
      from box,
           generate_series(0, v_per_axis - 1) gi,
           generate_series(0, v_per_axis - 1) gj;

  drop table if exists _sig;
  create temp table _sig as
    select c.lat, c.lon, c.k,
           string_agg(
             coalesce(app.band_for_cell_delta(v_cfg_id, c.lat - o.lat, c.lon - o.lon), '-'),
             '|' order by o.lat, o.lon) as vec
      from _occ c
      join _obs o on true
     group by c.lat, c.lon, c.k;

  -- The anonymity set, not the cell count. An adversary who narrows a target to one
  -- cell has learned nothing if that cell holds three thousand people; one who narrows a
  -- target to four cells holding one person each has learned a great deal.
  with consistent as (
    select vec,
           count(*)::integer as cells,
           sum(k)::integer   as anonymity
      from _sig
     group by vec
  ),
  per_target as (
    select c.cells, c.anonymity, s.k
      from _sig s
      join consistent c on c.vec = s.vec
  )
  select coalesce(percentile_disc(0.5) within group (order by cells), 0)::integer,
         coalesce(count(*) filter (where cells = 1), 0)::integer,
         coalesce(min(anonymity), 0)::integer,
         coalesce(sum(k) filter (where anonymity < p_k_threshold), 0)::integer
    into v_tri_median, v_tri_unique, v_tri_min_anon, v_tri_exposed
    from per_target;

  -- ------------------------------------------------------------ verdict
  -- Each half can fail independently and every failure is named, because "failed" with
  -- one reason attached invites fixing that reason and re-running.
  --
  -- The thresholds are PROVISIONAL CONFIGURATION with a review-due marker, in the sense
  -- rule 36 requires: k >= 5 is the parameter the caller supplies, and the rest are
  -- stated here so a later reviewer can disagree with a number rather than guess at one.
  if v_min_k < p_k_threshold then
    v_fail := v_fail || format(
      'PRIVACY: sparsest occupied cell holds %s user(s), below k=%s. %s cell(s) hold one '
      'user and %s user(s) sit in a cell below the threshold. A singleton cell is a '
      'location disclosure whatever band is served from it.',
      v_min_k, p_k_threshold, v_singletons, v_in_low_k);
  end if;

  if v_tri_min_anon < p_k_threshold then
    v_fail := v_fail || format(
      'REPEATED QUERY: intersecting the bands served from %s vantage points narrows the '
      'worst-case target to an anonymity set of %s user(s), below k=%s; %s user(s) are '
      'narrowed below the threshold. %s of %s occupied cells are isolated to a single '
      'cell (median %s cells consistent). Serving a band to someone who can place '
      'accounts at will is not the same as serving it once.',
      (v_per_axis * v_per_axis), v_tri_min_anon, p_k_threshold, v_tri_exposed,
      v_tri_unique, v_occupied, v_tri_median);
  end if;

  if v_realised < 2 then
    v_fail := v_fail || format(
      'UTILITY: pairs in this population realise %s band(s) of the %s configured, so the '
      'band carries no information here.', v_realised, v_configured);
  elsif v_entropy < 0.25 then
    v_fail := v_fail || format(
      'UTILITY: realised band entropy %s is below 0.25 — the bands are nominally present '
      'but almost every pair falls in one of them.', v_entropy);
  end if;

  if v_reach_pct < 60 then
    v_fail := v_fail || format(
      'AVAILABILITY: only %s%% of users have three or more candidates within %s m '
      '(median %s, p10 %s). Privacy that leaves an empty feed is not a trade-off.',
      v_reach_pct, p_radius_m, v_median_cand, v_p10_cand);
  end if;

  v_passed := cardinality(v_fail) = 0;
  v_note := case
    when v_passed then format(
      'PASS at %s m. Privacy: min k %s (threshold %s), median %s, %s singleton cell(s), '
      '%s user(s) below threshold. Repeated query: worst-case anonymity set %s from %s '
      'vantage points, %s cell(s) isolated. Utility: %s of %s bands realised, entropy '
      '%s. Availability: median %s candidates within %s m, p10 %s, %s%% reachable. '
      'Measured on %s users in %s cells.',
      v_res, v_min_k, p_k_threshold, v_median_k, v_singletons, v_in_low_k,
      v_tri_min_anon, (v_per_axis * v_per_axis), v_tri_unique,
      v_realised, v_configured, v_entropy,
      v_median_cand, p_radius_m, v_p10_cand, v_reach_pct, v_placed, v_occupied)
    else array_to_string(v_fail, ' ')
  end;

  insert into app.location_resolution_validations (
      config_id, scenario, resolution_m, occupied_cells, users_placed, min_cell_k,
      median_cell_k, singleton_cells, distinct_bands, k_threshold, passed, note,
      low_k_cells, users_in_low_k, realised_bands, band_entropy,
      median_candidates, p10_candidates, reachable_pct, availability_radius_m,
      trilateration_observers, trilateration_median_cells, trilateration_unique_targets,
      trilateration_min_anonymity, trilateration_exposed_users)
  values (
      v_cfg_id, p_scenario, v_res, v_occupied, v_placed, v_min_k,
      v_median_k, v_singletons, v_configured, p_k_threshold, v_passed, v_note,
      v_low_k, v_in_low_k, v_realised, v_entropy,
      v_median_cand, v_p10_cand, v_reach_pct, p_radius_m,
      (v_per_axis * v_per_axis), v_tri_median, v_tri_unique,
      v_tri_min_anon, v_tri_exposed)
  returning * into v_row;

  drop table if exists _occ;
  drop table if exists _bandmix;
  drop table if exists _avail;
  drop table if exists _obs;
  drop table if exists _sig;

  return v_row;
end;
$$;

revoke all on function app.measure_location_resolution from public, anon, authenticated;

comment on function app.measure_location_resolution is
  'D-M5-07 / rule 51. Measures all six criteria the M6 gate review named: k-anonymity,
   singleton and low-k exposure, candidate availability, realised band usefulness,
   repeated-query resistance, and discovery utility. Records one row per run, scenario
   named. Reads only cell occupancy — it cannot see more than the product stores.';

-- The 0021 entry point keeps its name and contract, and now delegates, so there is one
-- measurement implementation rather than two that can disagree.
create or replace function app.validate_location_resolution(
  p_k_threshold integer default 5
)
returns app.location_resolution_validations
language sql
volatile
security definer
set search_path = app, pg_temp
as $$
  select app.measure_location_resolution('active-population', p_k_threshold);
$$;

revoke all on function app.validate_location_resolution from public, anon, authenticated;

commit;
