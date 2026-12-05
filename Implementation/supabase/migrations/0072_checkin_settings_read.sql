-- 0072_checkin_settings_read.sql — M9-C follow-up (product owner, 2026-11-18).
--
-- "Make the approved provisional timings centrally configurable policy rather than scattered
-- constants." The SERVER already read every one from app.date_schedule_settings (0071). The
-- CLIENT did not: the check-in form compiled in a default grace (30), its choices
-- (15/30/60/120) and a default check-in time (date + 3 h). Those were a second copy of policy
-- that would silently disagree the first time a row changed.
--
-- This adds the one missing value as a row, and a single reader the gateway serves, so the
-- form is built from the same rows the server enforces. Forward-only (rule 53): 0071 is
-- applied and is not edited.
--
-- WRAPPER ADDED AFTER THE DEV APPLY (2026-11-18), recorded rather than hidden: the first apply
-- lacked the begin/commit that migration_lint requires. It ran through the Management API as
-- one multi-statement simple query, which PostgreSQL executes as ONE implicit transaction, so
-- the wrapper changes neither what was applied nor its atomicity. No DDL changed.

begin;

insert into app.date_schedule_settings (key, minutes, review_due, note) values
  ('checkin_due_default_after_date', 180, '2027-03-01',
   'The check-in time the form suggests: this long after the date starts. A suggestion only; the person chooses.');

-- The values a check-in form needs, in minutes. GRACE CHOICES are derived here, once: the
-- shortest allowed, the default, then doublings of the default up to the longest allowed —
-- with the 0071 rows that is 15 / 30 / 60 / 120, the approved set.
create or replace function app.checkin_settings()
returns table (
  grace_default    integer,
  grace_min        integer,
  grace_max        integer,
  grace_choices    integer[],
  due_default_after integer,
  window_after     integer
)
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  with s as (
    select app.schedule_minutes('checkin_grace_default') d,
           app.schedule_minutes('checkin_grace_min') lo,
           app.schedule_minutes('checkin_grace_max') hi
  )
  select s.d, s.lo, s.hi,
         (select array_agg(distinct m order by m)
            from (select s.lo m
                  union all
                  select s.d * (2 ^ g)::integer from generate_series(0, 8) g
                   where s.d * (2 ^ g)::integer between s.lo and s.hi) x),
         app.schedule_minutes('checkin_due_default_after_date'),
         app.schedule_minutes('checkin_window_after_date')
    from s
$fn$;

revoke all on function app.checkin_settings() from public, anon, authenticated;

comment on function app.checkin_settings is
  'The check-in form''s values, read from app.date_schedule_settings — the same rows
   schedule_checkin enforces, so the client holds no copy of policy (M9-C follow-up).';

commit;
