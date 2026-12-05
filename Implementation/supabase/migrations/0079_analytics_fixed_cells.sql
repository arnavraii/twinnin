-- 0079_analytics_fixed_cells.sql — M10-C approval condition (product owner, 2026-11-18):
-- "Suppressed cells must not be recoverable through totals or overlapping filters."
--
-- 0078 summed ANY closed day range. Two overlapping ranges then differ by exactly the days
-- one has and the other lacks — so a day hidden as "too few" could be recovered by
-- subtraction (recorded as a limitation in the M10-C checkpoint; now a requirement).
--
-- THE FIX IS A FIXED GRID, NOT A CLEVERER FILTER:
--   * the dashboard serves only CLOSED ISO WEEKS (Monday..Sunday, UTC). A request must start on
--     a Monday and end on a Sunday; a day range is refused;
--   * every (week, metric, jurisdiction, locale) cell is computed and suppressed ON ITS OWN,
--     and the SAME cell always has the SAME answer, however the request is framed — two
--     overlapping requests return identical cells, so subtracting them recovers nothing;
--   * NO TOTAL of any kind is served — not across weeks, segments or metrics — because a total
--     minus the visible cells is the hidden one.
--
-- FLAG POPULATION gets the same treatment: per-variant counts are ROUNDED DOWN to a multiple of
-- the minimum cell count, and if any variant is a small cell, EVERY variant is suppressed — the
-- sum of variants is a jurisdiction population, and two flags with different scopes could
-- otherwise be subtracted.

begin;

drop function if exists app.analytics_dashboard(uuid, date, date);

create or replace function app.analytics_dashboard(p_operator uuid, p_from date, p_to date)
returns table (
  week_start date, metric text, kind text, jurisdiction_code text, locale text,
  value bigint, suppressed boolean
)
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare s policy.analytics_settings; d date;
begin
  perform app.require_operator_permission(p_operator, 'analytics.read');
  select * into s from policy.analytics_settings;
  if p_from is null or p_to is null or p_from > p_to
     or extract(isodow from p_from) <> 1           -- a Monday
     or extract(isodow from p_to) <> 7             -- a Sunday
     or p_to >= (now() at time zone 'UTC')::date   -- the whole week is closed
     or (p_to - p_from + 1) > s.max_range_days then
    raise exception 'range_invalid' using errcode = 'invalid_parameter_value';
  end if;

  for d in select g::date from generate_series(p_from, p_to, interval '1 day') g loop
    if not exists (select 1 from app.metric_rollups r where r.day = d) then
      perform app.rollup_metrics(d);
    end if;
  end loop;

  return query
  with cells as (
    select date_trunc('week', md.day::timestamp)::date as wk,
           md.metric, md.jurisdiction_code, md.locale, sum(md.value)::bigint as total
      from app.metric_daily md
     where md.day between p_from and p_to
     group by 1, md.metric, md.jurisdiction_code, md.locale
  )
  select c.wk, c.metric, m.kind, c.jurisdiction_code, c.locale,
         case when c.total < s.min_cell_count then null else c.total end,
         c.total < s.min_cell_count
    from cells c join policy.metric_definitions m on m.key = c.metric
   where c.total > 0
   order by c.metric, c.jurisdiction_code, c.locale, c.wk;
end;
$fn$;

revoke all on function app.analytics_dashboard(uuid, date, date) from public, anon, authenticated;

comment on function app.analytics_dashboard(uuid, date, date) is
  'M10-C (0079). Closed ISO-week cells only, each suppressed independently; no totals. The same
   cell has the same answer under any request, so overlapping requests recover nothing.';

create or replace function app.flag_population(p_operator uuid, p_key text, p_version integer)
returns table (variant text, people bigint, suppressed boolean)
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
declare f policy.flags; k integer;
begin
  perform app.require_operator_permission(p_operator, 'flags.read');
  select * into f from policy.flags where key = p_key and version = p_version;
  if f.key is null then
    raise exception 'unknown flag' using errcode = 'no_data_found';
  end if;
  select min_cell_count into k from policy.analytics_settings;

  return query
  with b as (
    select app.flag_bucket(f.salt, u.id) as bucket
      from app.users u
     where u.deleted_at is null and app.is_interactive(u.id)
       and (f.jurisdictions is null or u.jurisdiction_code = any (f.jurisdictions))
  ), cuts as (
    select i, f.variants[i] as v,
           coalesce(sum(f.weights[j]) filter (where j < i), 0) as lo,
           sum(f.weights[j]) filter (where j <= i) as hi
      from generate_subscripts(f.variants, 1) i
     cross join generate_subscripts(f.weights, 1) j
     group by i
  ), counts as (
    select c.i, c.v, count(b.bucket) as n
      from cuts c left join b on b.bucket >= c.lo and b.bucket < c.hi
     group by c.i, c.v
  ), flagged as (
    -- ALL OR NOTHING: one small variant suppresses every variant.
    select counts.*, bool_or(counts.n between 1 and k - 1) over () as small from counts
  )
  select fl.v, case when fl.small then null else (fl.n / k) * k end, fl.small
    from flagged fl order by fl.i;
end;
$fn$;

revoke all on function app.flag_population(uuid, text, integer) from public, anon, authenticated;

comment on function app.flag_population(uuid, text, integer) is
  'M10-C (0079). People per variant, ROUNDED DOWN to a multiple of the minimum cell count; if
   any variant is a small cell, every variant is suppressed.';

commit;
