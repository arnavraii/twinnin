-- 0038_cell_distance_correction.sql
--
-- Cell distance was computed on an index grid that is not uniform.
--
-- CR-041. FDD E2 / TDD E4 / rule 43. Corrects 0005 and 0019 forward (rule 53);
-- neither is edited.
--
-- THE DEFECT. `app.quantise_to_cell` sizes a longitude cell by the latitude of
-- the point being quantised:
--
--     deg_lon := resolution / (111320 * cos(radians(lat)))
--
-- which is right — a degree of longitude is shorter further from the equator.
-- But it means **a longitude index is only comparable to another index computed
-- at the same latitude.** `app.within_distance` and `app.distance_band_between`
-- both multiplied a raw index delta by `resolution_m` as though the grid were
-- uniform, so a pair at different latitudes had their east-west separation
-- overstated.
--
-- Measured, with the active 3 km configuration: Toronto (43.65) to Ottawa
-- (45.42) is about 352 km, and the old arithmetic returned 522 km — 48% high.
-- It cost a correct result in `tests/sql/240_discovery_expansion.sql`, which is
-- how it was found. Within one city the latitudes barely differ and the error
-- is under a couple of percent, which is why it survived M6.
--
-- WHAT IT COST THE PRODUCT. Distance was **overstated, never understated**, so
-- nobody was ever shown as closer than they are and no position was leaked: the
-- failure mode is wrongly excluding a candidate who is inside the distance the
-- user asked for, and showing a band one or two steps too far. That is a
-- matching-quality defect, not a privacy one — stated plainly so the severity
-- is not argued either up or down later.
--
-- THE FIX, AND WHAT IT DOES NOT ADD. Each cell index is converted back to its
-- own cell-centre degrees, using the same longitude scaling the quantiser used,
-- and the distance is computed from those. **No precision is added and nothing
-- new is stored**: a cell centre is what a cell already is, the reconstruction
-- is in-memory, and no caller receives anything but a boolean or a band key
-- (rule 43). There is still no persistent coordinate and no history.
--
-- ONE FORMULA, ONE PLACE. The arithmetic lived in two functions and was wrong
-- in both. It is now a single helper they share, so the next correction cannot
-- land in one and miss the other.

begin;

create or replace function app.cell_distance_m(
  p_lat_idx_a    integer,
  p_lon_idx_a    integer,
  p_lat_idx_b    integer,
  p_lon_idx_b    integer,
  p_resolution_m integer
)
returns double precision
language plpgsql
immutable
as $$
declare
  deg_lat  double precision;
  lat_a    double precision;
  lat_b    double precision;
  lon_a    double precision;
  lon_b    double precision;
  mean_lat double precision;
  dy_m     double precision;
  dx_m     double precision;
begin
  deg_lat := p_resolution_m / 111320.0;

  -- Cell CENTRES. The half-cell offset matters only in that it is consistent:
  -- comparing centre to centre cannot bias a pair in either direction.
  lat_a := (p_lat_idx_a + 0.5) * deg_lat;
  lat_b := (p_lat_idx_b + 0.5) * deg_lat;

  -- The same longitude scaling app.quantise_to_cell applied, re-derived from
  -- each cell's OWN latitude. This is the step the old arithmetic skipped.
  lon_a := (p_lon_idx_a + 0.5)
           * (p_resolution_m / (111320.0 * greatest(cos(radians(lat_a)), 0.01)));
  lon_b := (p_lon_idx_b + 0.5)
           * (p_resolution_m / (111320.0 * greatest(cos(radians(lat_b)), 0.01)));

  -- Equirectangular, at the mean latitude. Accurate to well under a cell over
  -- the distances a dating product filters on, and a cell is the floor on
  -- meaningful precision here anyway.
  mean_lat := (lat_a + lat_b) / 2.0;
  dy_m := (lat_a - lat_b) * 111320.0;
  dx_m := (lon_a - lon_b) * 111320.0 * greatest(cos(radians(mean_lat)), 0.01);

  return sqrt(dx_m * dx_m + dy_m * dy_m);
end;
$$;

comment on function app.cell_distance_m is
  'Metres between two cell CENTRES (CR-041). The only place cell distance is
   computed. Reconstructs each cell''s own longitude scaling, because a
   longitude index is comparable only to one computed at the same latitude.
   Adds no precision: the value never leaves the domain layer, and callers
   receive a boolean or a band key (rule 43).';

revoke all on function app.cell_distance_m from public, anon, authenticated;

-- ---------------------------------------------------------------- the two callers
create or replace function app.within_distance(
  p_a uuid,
  p_b uuid,
  p_max_km smallint
)
returns boolean
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $$
declare
  a app.user_location_cells;
  b app.user_location_cells;
  v_cfg app.location_cell_configs;
begin
  select * into a from app.user_location_cells where user_id = p_a;
  select * into b from app.user_location_cells where user_id = p_b;

  -- Unknown position is not a match. Serving someone whose distance we cannot
  -- establish would quietly ignore the filter the user set.
  if a.user_id is null or b.user_id is null then
    return false;
  end if;
  if a.config_id <> b.config_id then
    return false;  -- mid-reconfiguration; refuse rather than compare resolutions
  end if;

  select * into v_cfg from app.location_cell_configs where id = a.config_id;

  return app.cell_distance_m(
           a.cell_lat_idx, a.cell_lon_idx,
           b.cell_lat_idx, b.cell_lon_idx,
           v_cfg.resolution_m
         ) <= (p_max_km::double precision * 1000.0);
end;
$$;

comment on function app.within_distance is
  'Server-side distance filter on cell centres. The computed metre value NEVER
   leaves this function — callers receive a boolean, and viewers receive a band
   key. Returns false on unknown position rather than passing the filter.
   Distance arithmetic is app.cell_distance_m (CR-041).';

revoke all on function app.within_distance from public, anon, authenticated;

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
  v_cfg app.location_cell_configs;
  v_dist_m double precision;
  v_label text;
begin
  select * into a from app.user_location_cells where user_id = p_user_a;
  select * into b from app.user_location_cells where user_id = p_user_b;

  if a.user_id is null or b.user_id is null then
    return null;  -- unknown, never guessed
  end if;
  if a.config_id <> b.config_id then
    return null;  -- mid-reconfiguration; refuse rather than compare resolutions
  end if;

  select * into v_cfg from app.location_cell_configs where id = a.config_id;

  v_dist_m := app.cell_distance_m(
                a.cell_lat_idx, a.cell_lon_idx,
                b.cell_lat_idx, b.cell_lon_idx,
                v_cfg.resolution_m);

  select d.label_key into v_label
    from app.distance_bands d
   where d.config_id = a.config_id
     and v_dist_m >= d.lower_m
     and (d.upper_m is null or v_dist_m < d.upper_m)
   order by d.sort_order
   limit 1;

  return v_label;
end;
$$;

comment on function app.distance_band_between is
  'Returns an i18n band key. Never a distance, never a coordinate, never a cell
   index (D-M5-07 as modified). Returns null where unknown rather than guessing.
   Distance arithmetic is app.cell_distance_m (CR-041).';

revoke all on function app.distance_band_between from public, anon, authenticated;

commit;
