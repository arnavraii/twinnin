-- 0021 — Segmented analytics, and the location privacy/utility validation.
--
-- Two M6 obligations from the tracker:
--
--   * **M0 6.1** — analytics segmented by jurisdiction and locale.
--   * **D-M5-07 as modified (rule 51)** — the active cell resolution's privacy/utility
--     trade-off must be **validated before M6 exit**. Not asserted: measured.


begin;

-- ---------------------------------------------------------------- M0 6.1
-- Counters, not events. There is no row here that could identify a user, because the
-- grain IS (jurisdiction, locale, metric, day) and the only value is a count.
--
-- That is a deliberate design choice rather than a convenience: an event table with a
-- user column would be a second, unaudited record of who did what, sitting outside the
-- audit ledger's append-only guarantees and inside the primary backup set.
create table app.metric_daily (
  day               date not null,
  jurisdiction_code text not null references policy.jurisdictions(code),
  locale            text not null,
  metric            text not null,
  value             bigint not null default 0,

  primary key (day, jurisdiction_code, locale, metric),
  constraint metric_name_fmt check (metric ~ '^[a-z][a-z0-9_.]{2,63}$'),
  constraint metric_locale_fmt check (locale ~ '^[a-z]{2}-[A-Z]{2}$')
);

comment on table app.metric_daily is
  'M0 6.1 jurisdiction- and locale-segmented analytics. Counters at (day, jurisdiction,
   locale, metric) grain. NOT personal data and deliberately NOT an event log: a user
   column here would be a second unaudited record of who did what, outside the audit
   ledger and inside the primary backup set. Purpose: product analytics. Retention:
   aggregate, no per-user retention class applies.';

create or replace function app.record_metric(
  p_metric text,
  p_jurisdiction text,
  p_locale text,
  p_count bigint default 1,
  p_at timestamptz default now()
)
returns void
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $$
begin
  insert into app.metric_daily (day, jurisdiction_code, locale, metric, value)
  values ((p_at at time zone 'UTC')::date, p_jurisdiction, p_locale, p_metric, p_count)
  on conflict (day, jurisdiction_code, locale, metric)
    do update set value = app.metric_daily.value + excluded.value;
end;
$$;

revoke all on function app.record_metric from public, anon, authenticated;

comment on function app.record_metric is
  'Increments a segmented counter. Takes no user id and has no parameter that could carry
   one — the signature is the control, not a convention (rule 50).';

alter table app.metric_daily enable row level security;
-- No policy, no grant. Read through the domain layer or by an operator, never by a client.

-- ---------------------------------------------------------------- D-M5-07 / rule 51
-- The privacy/utility validation required before M6 exit.
--
-- The question the product owner set: is the active resolution coarse enough to protect
-- a user, and fine enough to be useful? Both halves are measurable, so neither is
-- asserted here.
--
-- Privacy is measured as the **k-anonymity of an occupied cell** — how many users share
-- the coarsest position we hold. A cell occupied by one person is a location disclosure
-- waiting for a correlation attack, whatever the band says.
--
-- Utility is measured as **band spread**: if every candidate falls in one band, the band
-- carries no information and the resolution is useless for discovery.
create table app.location_resolution_validations (
  id                uuid primary key default gen_random_uuid(),
  config_id         smallint not null references app.location_cell_configs(id),
  validated_at      timestamptz not null default now(),

  occupied_cells    integer not null,
  users_placed      integer not null,
  min_cell_k        integer not null,
  median_cell_k     numeric(10,2) not null,
  singleton_cells   integer not null,
  distinct_bands    integer not null,

  k_threshold       integer not null,
  passed            boolean not null,
  note              text not null,

  constraint validation_counts_sane check (
    occupied_cells >= 0 and users_placed >= 0 and singleton_cells >= 0)
);

comment on table app.location_resolution_validations is
  'D-M5-07 as modified / rule 51: the active cell resolution must be validated for
   privacy AND utility before M6 exit. Measured, not asserted. One row per validation
   run; history is kept because a later run on a larger population is the evidence that
   matters, and overwriting would hide a regression.';

create or replace function app.validate_location_resolution(
  p_k_threshold integer default 5
)
returns app.location_resolution_validations
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $$
declare
  v_cfg_id      smallint;
  v_occupied    integer;
  v_placed      integer;
  v_min_k       integer;
  v_median_k    numeric(10,2);
  v_singletons  integer;
  v_bands       integer;
  v_passed      boolean;
  v_note        text;
  v_row         app.location_resolution_validations;
begin
  select id into v_cfg_id from app.location_cell_configs where active;
  if v_cfg_id is null then
    raise exception 'no active location cell configuration'
      using errcode = 'no_data_found';
  end if;

  with occupancy as (
    select cell_lat_idx, cell_lon_idx, count(*)::integer as k
      from app.user_location_cells
     where config_id = v_cfg_id
     group by cell_lat_idx, cell_lon_idx
  )
  select count(*)::integer,
         coalesce(sum(k), 0)::integer,
         coalesce(min(k), 0)::integer,
         coalesce(percentile_cont(0.5) within group (order by k), 0)::numeric(10,2),
         coalesce(count(*) filter (where k = 1), 0)::integer
    into v_occupied, v_placed, v_min_k, v_median_k, v_singletons
    from occupancy;

  select count(distinct label_key)::integer into v_bands
    from app.distance_bands where config_id = v_cfg_id;

  -- A run with no placed users measures nothing. It is recorded as a FAILURE rather than
  -- a pass, because "we had no data" must never read as "the resolution is fine" —
  -- that is precisely how an unvalidated control reaches production (rule 58).
  if v_placed = 0 then
    v_passed := false;
    v_note := 'No users placed in the active configuration. Nothing was measured, so '
           || 'nothing passed. Re-run against a populated environment before M6 exit.';
  elsif v_min_k < p_k_threshold then
    v_passed := false;
    v_note := format(
      'Privacy: the sparsest occupied cell holds %s user(s), below the k-threshold of '
      '%s. %s cell(s) hold exactly one user. A singleton cell is a location disclosure '
      'whatever band is served from it. Coarsen the resolution or restrict discovery '
      'in sparse regions.', v_min_k, p_k_threshold, v_singletons);
  elsif v_bands < 2 then
    v_passed := false;
    v_note := format(
      'Utility: only %s distance band(s) are configured, so the band carries no '
      'information. The resolution is private but useless for discovery.', v_bands);
  else
    v_passed := true;
    v_note := format(
      'Privacy: sparsest occupied cell holds %s users (threshold %s); median %s; %s '
      'singleton cell(s). Utility: %s distance bands across %s occupied cells. Both '
      'halves measured on %s placed users.',
      v_min_k, p_k_threshold, v_median_k, v_singletons, v_bands, v_occupied, v_placed);
  end if;

  insert into app.location_resolution_validations (
      config_id, occupied_cells, users_placed, min_cell_k, median_cell_k,
      singleton_cells, distinct_bands, k_threshold, passed, note)
  values (
      v_cfg_id, v_occupied, v_placed, v_min_k, v_median_k,
      v_singletons, v_bands, p_k_threshold, v_passed, v_note)
  returning * into v_row;

  return v_row;
end;
$$;

revoke all on function app.validate_location_resolution from public, anon, authenticated;

comment on function app.validate_location_resolution is
  'Measures both halves of D-M5-07: privacy as the k-anonymity of the sparsest occupied
   cell, utility as the number of distinct bands. A run with no placed users is recorded
   as a FAILURE, because "nothing measured" must never read as "passed" (rule 58).';

alter table app.location_resolution_validations enable row level security;
-- No policy, no grant: operator and domain layer only.

commit;
