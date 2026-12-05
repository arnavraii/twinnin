-- 0005_location_cells.sql
-- Location minimization. No persistent exact user coordinate. No location history.
--
-- Spec: FDD E2 / TDD E4 (Amendment E). Rule 43. D-M5-07 (modified), D-M5-08, D-M5-09.
--
-- D-M5-07 as modified: ~3 km-equivalent cells are the INITIAL TEST CONFIGURATION.
-- Cell resolution is configurable data, NOT a permanent schema or business-rule
-- assumption, and privacy/utility must be validated before M6 exit.
-- Raw cell identifiers are NEVER exposed to another user.

begin;

-- ---------------------------------------------------------------- configuration
create table app.location_cell_configs (
  id              smallint primary key generated always as identity,
  label           text not null unique,
  -- the knob: changing resolution is a configuration change, not a migration
  resolution_m    integer not null,
  active          boolean not null default false,
  created_at      timestamptz not null default now(),
  validated_at    timestamptz,
  validation_note text,

  constraint cell_resolution_range check (resolution_m between 500 and 50000)
);

comment on table app.location_cell_configs is
  'D-M5-07 (modified): cell resolution is configurable, never encoded as a permanent
   assumption. Exactly one config is active. Changing the active config re-derives
   stored cells (app.rederive_location_cells) and is an audited operation.';
comment on column app.location_cell_configs.validated_at is
  'Privacy/utility validation. REQUIRED BEFORE M6 EXIT for the active configuration
   (D-M5-07 as modified). A config that has not been validated is permitted in dev only.';

create unique index location_cell_configs_one_active
  on app.location_cell_configs (active) where active;

-- Initial TEST configuration: ~3 km equivalent. Not validated yet, by design.
insert into app.location_cell_configs (label, resolution_m, active, validation_note)
values ('initial-test-3km', 3000, true,
        'Initial test configuration per D-M5-07 as modified. Privacy/utility validation
         outstanding; required before M6 exit.');

-- ---------------------------------------------------------------- distance bands
-- Bands are computed FROM THE CELL, never from a precise distance. Serving a band
-- computed from a precise distance still leaks precision at the boundary: an attacker
-- who can move until the band flips has learned the boundary circle to high accuracy.
create table app.distance_bands (
  id          smallint primary key generated always as identity,
  config_id   smallint not null references app.location_cell_configs(id),
  lower_m     integer not null,
  upper_m     integer,              -- null = unbounded
  label_key   text not null,        -- i18n key; never a rendered string (rule 9)
  sort_order  smallint not null,

  constraint bands_ordered check (upper_m is null or upper_m > lower_m),
  constraint bands_lower_quantised check (lower_m % 1000 = 0)
);

comment on constraint bands_lower_quantised on app.distance_bands is
  'Band thresholds are fixed and quantised so that boundary-crossing cannot be used to
   binary-search a precise position (TDD E4).';

insert into app.distance_bands (config_id, lower_m, upper_m, label_key, sort_order)
select c.id, b.lower_m, b.upper_m, b.label_key, b.sort_order
  from app.location_cell_configs c
 cross join (values
    (0,     5000,  'distance.under_5km',  1),
    (5000,  10000, 'distance.5_10km',     2),
    (10000, 25000, 'distance.10_25km',    3),
    (25000, 50000, 'distance.25_50km',    4),
    (50000, null,  'distance.over_50km',  5)
 ) as b(lower_m, upper_m, label_key, sort_order)
 where c.label = 'initial-test-3km';

-- ---------------------------------------------------------------- stored cells
-- CURRENT VALUE ONLY. There is deliberately no history table (D-M5-08): a current-value
-- column cannot be mined for a pattern of life.
create table app.user_location_cells (
  user_id     uuid primary key references app.users(id) on delete cascade,
  config_id   smallint not null references app.location_cell_configs(id),
  cell_lat_idx integer not null,
  cell_lon_idx integer not null,
  updated_at  timestamptz not null default now()
);

comment on table app.user_location_cells is
  'One row per user, replaced on update. NO HISTORY (D-M5-08). Cell indices are never
   exposed to another user (D-M5-07 as modified) — only server-computed bands leave the
   domain layer.';

create index user_location_cells_lookup
  on app.user_location_cells (config_id, cell_lat_idx, cell_lon_idx);

-- No trigger history, no audit of ordinary movement: an audit trail of location changes
-- would reconstruct exactly the history D-M5-08 removes.

-- ---------------------------------------------------------------- quantisation
create type app.cell_index as (
  lat_idx integer,
  lon_idx integer
);

create or replace function app.quantise_to_cell(
  p_lat        double precision,
  p_lon        double precision,
  p_resolution integer
)
returns app.cell_index
language plpgsql
immutable
as $$
declare
  deg_lat double precision;
  deg_lon double precision;
  r       app.cell_index;
begin
  if p_lat < -90 or p_lat > 90 or p_lon < -180 or p_lon > 180 then
    raise exception 'coordinate out of range' using errcode = 'data_exception';
  end if;

  -- ~111_320 m per degree of latitude; longitude degrees shrink with latitude.
  deg_lat := p_resolution / 111320.0;
  deg_lon := p_resolution / (111320.0 * greatest(cos(radians(p_lat)), 0.01));

  r.lat_idx := floor(p_lat / deg_lat)::integer;
  r.lon_idx := floor(p_lon / deg_lon)::integer;

  return r;
end;
$$;

comment on function app.quantise_to_cell is
  'The only place a precise coordinate is handled. It is a transient argument: the
   coordinate is quantised and discarded in the same statement, never stored (FDD E2).';

-- Upsert a user cell from a transient coordinate. The coordinate is not retained.
create or replace function app.set_user_location(
  p_user_id uuid,
  p_lat     double precision,
  p_lon     double precision
)
returns void
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare
  v_cfg app.location_cell_configs;
  v_cell app.cell_index;
begin
  select * into v_cfg from app.location_cell_configs where active;
  if v_cfg.id is null then
    raise exception 'no active location cell configuration' using errcode = 'restrict_violation';
  end if;

  v_cell := app.quantise_to_cell(p_lat, p_lon, v_cfg.resolution_m);

  insert into app.user_location_cells (user_id, config_id, cell_lat_idx, cell_lon_idx)
  values (p_user_id, v_cfg.id, v_cell.lat_idx, v_cell.lon_idx)
  on conflict (user_id) do update
    set config_id = excluded.config_id,
        cell_lat_idx = excluded.cell_lat_idx,
        cell_lon_idx = excluded.cell_lon_idx,
        updated_at = now();
  -- previous value is overwritten, not versioned (D-M5-08)
end;
$$;

revoke all on function app.set_user_location from public, anon, authenticated;

-- ---------------------------------------------------------------- banded distance
-- Server-side only. Returns a band key, never a figure, and never a cell index.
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
  v_cell_m double precision;
  v_dist_m double precision;
  v_label text;
begin
  select * into a from app.user_location_cells where user_id = p_user_a;
  select * into b from app.user_location_cells where user_id = p_user_b;

  if a.user_id is null or b.user_id is null then
    return null;  -- unknown, never guessed
  end if;

  if a.config_id <> b.config_id then
    return null;  -- mid-reconfiguration; refuse rather than compare across resolutions
  end if;

  select * into v_cfg from app.location_cell_configs where id = a.config_id;
  v_cell_m := v_cfg.resolution_m;

  -- Distance between CELL CENTRES, in cell units. No precise input exists to leak.
  v_dist_m := sqrt(
      power((a.cell_lat_idx - b.cell_lat_idx) * v_cell_m, 2) +
      power((a.cell_lon_idx - b.cell_lon_idx) * v_cell_m, 2)
  );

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

revoke all on function app.distance_band_between from public, anon, authenticated;

comment on function app.distance_band_between is
  'Returns an i18n band key. Never a distance, never a coordinate, never a cell index
   (D-M5-07 as modified). Returns null where unknown rather than guessing.';

-- Re-derive stored cells when the active configuration changes. Requires a precise
-- coordinate we do not have, so by design it cannot be done retroactively: cells are
-- re-derived as users next report position. Stated explicitly so nobody looks for a
-- backfill that cannot exist.
create or replace function app.rederive_location_cells()
returns void
language plpgsql
as $$
begin
  raise exception
    'cells cannot be re-derived: no precise coordinate is retained (FDD E2). Changing the
     active configuration invalidates existing cells, which are replaced as users next
     report position. Clear app.user_location_cells instead.'
    using errcode = 'feature_not_supported';
end;
$$;

-- ---------------------------------------------------------------- RLS
alter table app.user_location_cells enable row level security;
alter table app.location_cell_configs enable row level security;
alter table app.distance_bands enable row level security;

-- A user may confirm their own cell exists. No policy grants any access to another
-- user's row, at any precision (rule 43).
create policy location_select_own on app.user_location_cells
  for select to authenticated using (user_id = app.current_user_id());

-- No insert/update policy: location is written only through app.set_user_location.
grant select on app.user_location_cells to authenticated;

-- Band definitions are reference data the client needs in order to render a label.
create policy bands_read on app.distance_bands for select to authenticated using (true);
grant select on app.distance_bands to authenticated;

-- Configs are not client-readable: resolution is an attack-relevant parameter.
revoke all on app.location_cell_configs from anon, authenticated;

commit;
