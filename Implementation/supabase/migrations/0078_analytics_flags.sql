-- 0078_analytics_flags.sql — M10-C. Product analytics and experiment flags.
--
-- ANALYTICS stays what 0021 made it: COUNTERS at (day, jurisdiction, locale, metric) grain,
-- never an event log and never a user column. This migration adds:
--   * a CATALOGUE — `record_metric` now refuses a metric nobody defined, so a metric name can
--     never become a channel for something else;
--   * DERIVED metrics — the core-flow funnel counted from AUTHORITATIVE STATE by a rollup of a
--     CLOSED day, never reported by a client (rule 6). No vendor, no SDK, no subprocessor;
--   * SMALL-CELL SUPPRESSION — a segment total between 1 and the configured minimum is
--     returned as suppressed, never as a number: in a small jurisdiction a count of one is a
--     person.
--
-- EXPERIMENT FLAGS are VERSIONED POLICY DATA (rule 7, M10 scope: "never a vendor SDK deciding
-- eligibility"). Assignment is a deterministic hash of a per-version salt and the user id,
-- computed server-side and STORED NOWHERE — there is no per-user assignment table to retain,
-- export or leak. The catalogue ships EMPTY: no experiment is invented here.
--
-- WHAT A FLAG CAN NEVER TOUCH: a protected namespace (safety, eligibility, consent,
-- moderation, entitlement, policy, location …) or a never-gated capability (M10-A) — refused
-- by trigger. A person who is not interactive (rule 63) is never in an experiment: they get
-- the control variant. And no protected server function may consult a flag at all
-- (tests/ci/flags_never_decide.sh).
--
-- Operators: `product_lead` (0077) manages flags and reads analytics; `safety_lead` reads
-- both; `moderator` neither. Every flag change is audited in the same transaction (rule 44).

begin;

-- ---------------------------------------------------------------- operator permissions
insert into policy.operator_permissions (role, permission) values
  ('product_lead', 'analytics.read'),
  ('product_lead', 'flags.read'),
  ('product_lead', 'flags.manage'),
  ('safety_lead',  'analytics.read'),
  ('safety_lead',  'flags.read');

-- ---------------------------------------------------------------- analytics settings
-- Provisional configuration with a review-due marker (the rule-36 shape), never compiled in.
create table policy.analytics_settings (
  id              boolean primary key default true,
  min_cell_count  integer not null,
  max_range_days  integer not null,
  provisional     boolean not null default true,
  review_due      date not null,
  updated_at      timestamptz not null default now(),
  constraint analytics_settings_single check (id),
  -- Below 3 suppression stops meaning anything; a migration that wants that must say why.
  constraint analytics_min_cell_floor check (min_cell_count >= 3),
  constraint analytics_range_sane check (max_range_days between 1 and 366)
);

comment on table policy.analytics_settings is
  'M10-C. Small-cell suppression threshold and maximum dashboard range. PROVISIONAL, with a
   review-due date. No personal data. Retention: permanent policy configuration.';

insert into policy.analytics_settings (min_cell_count, max_range_days, review_due)
values (5, 92, date '2027-05-18');

alter table policy.analytics_settings enable row level security;
revoke all on policy.analytics_settings from public, anon, authenticated;

-- ---------------------------------------------------------------- the metric catalogue
create table policy.metric_definitions (
  key         text primary key,
  -- counter: incremented live by app.record_metric. derived: computed from authoritative
  -- state by app.rollup_metrics for a closed day, and never incremented.
  kind        text not null,
  description text not null,
  created_at  timestamptz not null default now(),
  constraint metric_key_fmt check (key ~ '^[a-z][a-z0-9_.]{2,63}$'),
  constraint metric_kind check (kind in ('counter', 'derived'))
);

comment on table policy.metric_definitions is
  'M10-C. Every metric that may exist. app.record_metric refuses anything else. A DERIVED
   metric counts PEOPLE-EVENTS in each person''s own jurisdiction and locale (a match counts
   once for each participant). No personal data. Retention: permanent policy configuration.';

insert into policy.metric_definitions (key, kind, description) values
  -- 0021's live counters, now catalogued (M6).
  ('discovery.feed_served',         'counter', 'A discovery feed was served'),
  ('discovery.decision_recorded',   'counter', 'A discovery decision that did not produce a match'),
  ('discovery.match_created',       'counter', 'A discovery decision that produced a match'),
  -- The core flow, from authoritative state.
  ('accounts.created',              'derived', 'Accounts created'),
  ('accounts.age_eligible',         'derived', 'Accounts that became age eligible'),
  ('matches.participants',          'derived', 'People in a new match'),
  ('games.completed_participants',  'derived', 'People in a completed game session'),
  ('connections.participants',      'derived', 'People in a new connection'),
  ('messages.sent',                 'derived', 'Messages sent (a count — never content)'),
  ('calls.connected_participants',  'derived', 'People in a call that connected'),
  ('dates.confirmed_participants',  'derived', 'People in a date plan that confirmed'),
  -- Operations: safety load, for staffing and for the stricter-of-two review standard.
  ('safety.blocks',                 'derived', 'Blocks made (counted for the blocker)'),
  ('safety.reports',                'derived', 'Reports made (counted for the reporter)'),
  ('moderation.reviews',            'derived', 'Report reviews recorded (counted for the subject''s segment)');

alter table policy.metric_definitions enable row level security;
revoke all on policy.metric_definitions from public, anon, authenticated;

-- A counter must be catalogued; a derived metric is never incremented by hand. Same
-- signature as 0021 — still no parameter that could carry a user id (rule 50).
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
set search_path = app, policy, pg_temp
as $$
declare v_kind text;
begin
  select kind into v_kind from policy.metric_definitions where key = p_metric;
  if v_kind is null then
    raise exception 'unknown metric %', p_metric using errcode = 'invalid_parameter_value';
  end if;
  if v_kind <> 'counter' then
    raise exception 'metric % is derived and is never recorded directly', p_metric
      using errcode = 'invalid_parameter_value';
  end if;
  insert into app.metric_daily (day, jurisdiction_code, locale, metric, value)
  values ((p_at at time zone 'UTC')::date, p_jurisdiction, p_locale, p_metric, p_count)
  on conflict (day, jurisdiction_code, locale, metric)
    do update set value = app.metric_daily.value + excluded.value;
end;
$$;

revoke all on function app.record_metric(text, text, text, bigint, timestamptz) from public, anon, authenticated;

-- ---------------------------------------------------------------- the rollup
create table app.metric_rollups (
  day          date primary key,
  computed_at  timestamptz not null default now(),
  rows_written integer not null
);

comment on table app.metric_rollups is
  'M10-C. Which closed days have had their derived metrics computed, and when. No personal
   data. Retention: aggregate, no per-user retention class applies.';

alter table app.metric_rollups enable row level security;
revoke all on app.metric_rollups from public, anon, authenticated;

-- Computes every DERIVED metric for one CLOSED UTC day, replacing that day's derived rows
-- (idempotent). Counts are taken from authoritative tables and grouped by each person's own
-- jurisdiction and locale; nothing per-person survives the GROUP BY.
--
-- KNOWN PROPERTY, recorded rather than hidden: a day is computed when it is first needed, so
-- an account deleted before then is not in it. A scheduled rollup at day close is a
-- production item (no scheduler may use serviceClient, rule 73).
create or replace function app.rollup_metrics(p_day date)
returns integer
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare
  v_from timestamptz := p_day::timestamp at time zone 'UTC';
  v_to   timestamptz := (p_day + 1)::timestamp at time zone 'UTC';
  v_rows integer;
begin
  if p_day is null or p_day >= (now() at time zone 'UTC')::date then
    raise exception 'day_not_closed' using errcode = 'invalid_parameter_value';
  end if;

  delete from app.metric_daily d
   using policy.metric_definitions m
   where d.day = p_day and d.metric = m.key and m.kind = 'derived';

  with ev(user_id, metric) as (
    select u.id, 'accounts.created' from app.users u
     where u.created_at >= v_from and u.created_at < v_to
    union all
    select u.id, 'accounts.age_eligible' from app.users u
     where u.age_eligible_at >= v_from and u.age_eligible_at < v_to
    union all
    select x.u, 'matches.participants' from app.matches m
     cross join lateral (values (m.user_lo), (m.user_hi)) x(u)
     where m.matched_at >= v_from and m.matched_at < v_to
    union all
    select x.u, 'games.completed_participants' from app.game_sessions s
     cross join lateral (values (s.user_lo), (s.user_hi)) x(u)
     where s.status = 'complete' and s.completed_at >= v_from and s.completed_at < v_to
    union all
    select x.u, 'connections.participants' from app.connections c
     cross join lateral (values (c.user_a), (c.user_b)) x(u)
     where c.created_at >= v_from and c.created_at < v_to
    union all
    select msg.sender_id, 'messages.sent' from app.messages msg
     where msg.created_at >= v_from and msg.created_at < v_to
    union all
    select x.u, 'calls.connected_participants' from app.calls k
     cross join lateral (values (k.initiator_id), (k.recipient_id)) x(u)
     where k.connected_at >= v_from and k.connected_at < v_to
    union all
    select x.u, 'dates.confirmed_participants' from app.date_plans p
      join app.connections c on c.id = p.connection_id
     cross join lateral (values (c.user_a), (c.user_b)) x(u)
     where p.confirmed_at >= v_from and p.confirmed_at < v_to
    union all
    select b.blocker_id, 'safety.blocks' from app.user_blocks b
     where b.created_at >= v_from and b.created_at < v_to
    union all
    select r.reporter_id, 'safety.reports' from app.user_reports r
     where r.created_at >= v_from and r.created_at < v_to
    union all
    select r.subject_id, 'moderation.reviews' from app.report_reviews rv
      join app.user_reports r on r.id = rv.report_id
     where rv.created_at >= v_from and rv.created_at < v_to
  )
  insert into app.metric_daily (day, jurisdiction_code, locale, metric, value)
  select p_day, u.jurisdiction_code, u.locale, ev.metric, count(*)
    from ev join app.users u on u.id = ev.user_id
   group by u.jurisdiction_code, u.locale, ev.metric;
  get diagnostics v_rows = row_count;

  insert into app.metric_rollups (day, computed_at, rows_written)
  values (p_day, now(), v_rows)
  on conflict (day) do update set computed_at = excluded.computed_at,
                                  rows_written = excluded.rows_written;
  return v_rows;
end;
$fn$;

revoke all on function app.rollup_metrics(date) from public, anon, authenticated;

-- ---------------------------------------------------------------- the dashboard
-- Totals over a CLOSED range per (metric, jurisdiction, locale). A total between 1 and the
-- minimum cell count comes back SUPPRESSED with no value — never the number, never zero.
-- Days in range without a rollup are rolled up first.
create or replace function app.analytics_dashboard(p_operator uuid, p_from date, p_to date)
returns table (
  metric text, kind text, jurisdiction_code text, locale text,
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
     or p_to >= (now() at time zone 'UTC')::date
     or (p_to - p_from + 1) > s.max_range_days then
    raise exception 'range_invalid' using errcode = 'invalid_parameter_value';
  end if;

  for d in select g::date from generate_series(p_from, p_to, interval '1 day') g loop
    if not exists (select 1 from app.metric_rollups r where r.day = d) then
      perform app.rollup_metrics(d);
    end if;
  end loop;

  return query
  with t as (
    select md.metric, md.jurisdiction_code, md.locale, sum(md.value)::bigint as total
      from app.metric_daily md
     where md.day between p_from and p_to
     group by md.metric, md.jurisdiction_code, md.locale
  )
  select t.metric, m.kind, t.jurisdiction_code, t.locale,
         case when t.total < s.min_cell_count then null else t.total end,
         t.total < s.min_cell_count
    from t join policy.metric_definitions m on m.key = t.metric
   where t.total > 0
   order by t.metric, t.jurisdiction_code, t.locale;
end;
$fn$;

revoke all on function app.analytics_dashboard(uuid, date, date) from public, anon, authenticated;

-- ---------------------------------------------------------------- flags: what they can't touch
create table policy.flag_protected_namespaces (
  namespace text primary key,
  rationale text not null
);

comment on table policy.flag_protected_namespaces is
  'M10-C. A flag key whose first segment is listed here is refused: these areas are decided
   by policy and law, never by an experiment. No personal data. Retention: permanent.';

insert into policy.flag_protected_namespaces (namespace, rationale) values
  ('safety',       'Block, report, resources, check-in — never experimented on'),
  ('account',      'Access and data rights (M10-A protected capabilities)'),
  ('age',          'Age eligibility is the interaction gate (rule 63)'),
  ('eligibility',  'Age eligibility is the interaction gate (rule 63)'),
  ('assurance',    'Age assurance (rules 55-57, 65)'),
  ('consent',      'Consent is recorded, never varied (rule 57)'),
  ('privacy',      'Privacy defaults are not a variant'),
  ('location',     'Location precision is policy (rules 43, 51)'),
  ('jurisdiction', 'Jurisdictional difference is policy data (rule 7)'),
  ('policy',       'Policy rows are resolved, never experimented on (rule 45)'),
  ('moderation',   'Moderation and enforcement (M10-B, CR-047)'),
  ('enforcement',  'Account restriction (CR-047)'),
  ('entitlement',  'Entitlement and pricing are a separate gate (M10-A)'),
  ('pricing',      'Pricing/packaging is a separate gate (M10-A)'),
  ('intensity',    'Content ceilings (rules 11, 15)'),
  ('chemistry',    'Scoring rules are approved, never A/B tested into existence (rule 77)');

alter table policy.flag_protected_namespaces enable row level security;
revoke all on policy.flag_protected_namespaces from public, anon, authenticated;

-- ---------------------------------------------------------------- flags
create type app.flag_state as enum ('draft', 'running', 'stopped');

-- Shape checks used by the table constraint: 2-5 distinct snake_case variants, the FIRST
-- being the control, integer percentage weights summing to exactly 100.
create or replace function policy.flag_shape_ok(p_variants text[], p_weights integer[])
returns boolean
language sql
immutable
as $fn$
  select coalesce(array_length(p_variants, 1), 0) between 2 and 5
     and array_length(p_variants, 1) = array_length(p_weights, 1)
     and (select count(distinct v) from unnest(p_variants) v) = array_length(p_variants, 1)
     and (select bool_and(v ~ '^[a-z][a-z0-9_]{0,31}$') from unnest(p_variants) v)
     and (select bool_and(w between 0 and 100) from unnest(p_weights) w)
     and (select sum(w) from unnest(p_weights) w) = 100
$fn$;

create table policy.flags (
  key           text not null,
  version       integer not null,
  description   text not null,
  variants      text[] not null,
  weights       integer[] not null,
  -- Null = every jurisdiction. A flag must never be the vehicle for a LEGAL difference —
  -- those are policy tables (rule 7); scoping only limits where an experiment runs.
  jurisdictions text[],
  salt          text not null,
  state         app.flag_state not null default 'draft',
  created_by    uuid not null references app.operators(id),
  created_at    timestamptz not null default now(),
  started_at    timestamptz,
  stopped_at    timestamptz,
  primary key (key, version),
  constraint flags_key_fmt check (key ~ '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$'),
  constraint flags_shape check (policy.flag_shape_ok(variants, weights)),
  constraint flags_description_len check (char_length(btrim(description)) between 1 and 300),
  constraint flags_started check ((state = 'draft') = (started_at is null) or state = 'stopped'),
  constraint flags_stopped check ((state = 'stopped') = (stopped_at is not null))
);

-- One live (draft or running) version per key. A change is a NEW version, with a new salt,
-- so a running experiment's assignment can never shift under it.
create unique index flags_one_live on policy.flags (key) where state <> 'stopped';

comment on table policy.flags is
  'M10-C. Experiment flags as VERSIONED POLICY DATA. Assignment is computed from salt + user
   id and stored nowhere. Append-only apart from the one-way state draft -> running ->
   stopped. No personal data (created_by is an operator id). Retention: permanent, so a past
   experiment stays explicable.';

create or replace function policy.flags_guard() returns trigger
language plpgsql as $fn$
declare v_ns text;
begin
  if tg_op = 'DELETE' then
    raise exception 'flags are append-only; stop a flag instead' using errcode = 'insufficient_privilege';
  end if;

  if tg_op = 'INSERT' then
    v_ns := split_part(new.key, '.', 1);
    if exists (select 1 from policy.flag_protected_namespaces n where n.namespace = v_ns)
       or exists (select 1 from policy.capabilities c where c.key = new.key and c.never_gated) then
      raise exception 'flag_protected: % is a protected area and can never be flagged', new.key
        using errcode = 'insufficient_privilege';
    end if;
    if new.jurisdictions is not null and (
         coalesce(array_length(new.jurisdictions, 1), 0) = 0
         or exists (select 1 from unnest(new.jurisdictions) j
                     where not exists (select 1 from policy.jurisdictions pj where pj.code = j))) then
      raise exception 'flag_jurisdiction_unknown' using errcode = 'invalid_parameter_value';
    end if;
    return new;
  end if;

  -- UPDATE: only the one-way state transition and its timestamp may change.
  if (new.key, new.version, new.description, new.variants, new.weights, new.jurisdictions,
      new.salt, new.created_by, new.created_at)
     is distinct from
     (old.key, old.version, old.description, old.variants, old.weights, old.jurisdictions,
      old.salt, old.created_by, old.created_at) then
    raise exception 'a flag version is immutable; create a new version' using errcode = 'insufficient_privilege';
  end if;
  if not ((old.state = 'draft' and new.state in ('running', 'stopped'))
          or (old.state = 'running' and new.state = 'stopped')
          or old.state = new.state) then
    raise exception 'flag_transition: % -> % is not allowed', old.state, new.state
      using errcode = 'invalid_parameter_value';
  end if;
  if old.state = new.state and (new.started_at, new.stopped_at) is distinct from (old.started_at, old.stopped_at) then
    raise exception 'a flag version is immutable; create a new version' using errcode = 'insufficient_privilege';
  end if;
  return new;
end;
$fn$;

create trigger flags_guard
  before insert or update or delete on policy.flags
  for each row execute function policy.flags_guard();

alter table policy.flags enable row level security;
revoke all on policy.flags from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('flag.changed', 'An operator created, started or stopped an experiment flag (a policy edit)')
on conflict (event_type) do nothing;

-- ---------------------------------------------------------------- assignment
-- 0..99, deterministic, uniform enough for percentage weights. Pure, so it is testable over
-- synthetic ids without any account existing.
create or replace function app.flag_bucket(p_salt text, p_user uuid)
returns integer
language sql
immutable
strict
as $fn$
  select (('x' || substr(encode(sha256(convert_to(p_salt || ':' || p_user::text, 'UTF8')), 'hex'), 1, 8))::bit(32)::bigint % 100)::int
$fn$;

revoke all on function app.flag_bucket(text, uuid) from public, anon, authenticated;

-- The variant for one person, with the version that produced it (rule 45) and why. Unknown
-- key: an error, never a silent default. Not running, not interactive, out of scope: the
-- CONTROL (the first variant).
create or replace function app.flag_variant(p_user uuid, p_key text)
returns table (variant text, version integer, reason text)
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
declare f policy.flags; v_latest policy.flags; v_b integer; v_acc integer := 0; i integer; u app.users;
begin
  select * into v_latest from policy.flags where key = p_key order by version desc limit 1;
  if v_latest.key is null then
    raise exception 'unknown flag %', p_key using errcode = 'invalid_parameter_value';
  end if;
  select * into f from policy.flags where key = p_key and state = 'running';
  if f.key is null then
    return query select v_latest.variants[1], v_latest.version, 'not_running'::text;
    return;
  end if;
  select * into u from app.users where id = p_user and deleted_at is null;
  if u.id is null or not app.is_interactive(p_user) then
    return query select f.variants[1], f.version, 'not_eligible'::text;
    return;
  end if;
  if f.jurisdictions is not null and not (u.jurisdiction_code = any (f.jurisdictions)) then
    return query select f.variants[1], f.version, 'out_of_scope'::text;
    return;
  end if;
  v_b := app.flag_bucket(f.salt, p_user);
  for i in 1 .. array_length(f.variants, 1) loop
    v_acc := v_acc + f.weights[i];
    if v_b < v_acc then
      return query select f.variants[i], f.version, 'assigned'::text;
      return;
    end if;
  end loop;
  return query select f.variants[1], f.version, 'assigned'::text;   -- unreachable: weights sum to 100
end;
$fn$;

revoke all on function app.flag_variant(uuid, text) from public, anon, authenticated;

-- The person's own running flags: key, variant, version. Never the reason, the weights,
-- the scope or anyone else's assignment.
create or replace function app.my_flags(p_actor uuid)
returns table (flag_key text, variant text, version integer)
language sql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
  select f.key, v.variant, v.version
    from policy.flags f
   cross join lateral app.flag_variant(p_actor, f.key) v
   where f.state = 'running'
   order by f.key
$fn$;

revoke all on function app.my_flags(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- operator management
create or replace function app.flags_list(p_operator uuid)
returns table (
  flag_key text, version integer, description text, variants text[], weights integer[],
  jurisdictions text[], state text, created_by text, created_at timestamptz,
  started_at timestamptz, stopped_at timestamptz
)
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
begin
  perform app.require_operator_permission(p_operator, 'flags.read');
  return query
  select f.key, f.version, f.description, f.variants, f.weights, f.jurisdictions,
         f.state::text, o.display_name, f.created_at, f.started_at, f.stopped_at
    from policy.flags f join app.operators o on o.id = f.created_by
   order by (f.state = 'stopped'), f.key, f.version desc;
end;
$fn$;

revoke all on function app.flags_list(uuid) from public, anon, authenticated;

create or replace function app.flag_create(
  p_operator      uuid,
  p_key           text,
  p_description   text,
  p_variants      text[],
  p_weights       integer[],
  p_jurisdictions text[],
  p_reason        text
)
returns integer
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare o app.operators; v_version integer;
begin
  o := app.require_operator_permission(p_operator, 'flags.manage');
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  if not policy.flag_shape_ok(p_variants, p_weights) then
    raise exception 'flag_shape_invalid' using errcode = 'invalid_parameter_value';
  end if;
  if exists (select 1 from policy.flags where key = p_key and state <> 'stopped') then
    raise exception 'flag_live_version_exists' using errcode = 'invalid_parameter_value';
  end if;
  select coalesce(max(version), 0) + 1 into v_version from policy.flags where key = p_key;

  insert into policy.flags (key, version, description, variants, weights, jurisdictions, salt, created_by)
  values (p_key, v_version, btrim(p_description), p_variants, p_weights, p_jurisdictions,
          -- pg_catalog only: pgcrypto lives in a different schema locally and hosted (0053).
          p_key || ':' || v_version || ':' || replace(gen_random_uuid()::text, '-', ''), o.id);

  perform app.audit_write(
    p_event_type   => 'flag.changed',
    p_subject_type => 'flag',
    p_subject_id   => p_key || '@' || v_version,
    p_actor_type   => 'operator',
    p_actor_id     => o.id,
    p_after        => jsonb_build_object('change', 'created', 'variants', p_variants,
                                         'weights', p_weights, 'jurisdictions', p_jurisdictions),
    p_reason       => btrim(p_reason));
  return v_version;
end;
$fn$;

revoke all on function app.flag_create(uuid, text, text, text[], integer[], text[], text)
  from public, anon, authenticated;

-- draft -> running, draft -> stopped, running -> stopped. Never back: a stopped experiment is
-- re-run as a new version with a new salt.
create or replace function app.flag_set_state(
  p_operator uuid, p_key text, p_version integer, p_state app.flag_state, p_reason text
)
returns void
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare o app.operators; f policy.flags;
begin
  o := app.require_operator_permission(p_operator, 'flags.manage');
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  select * into f from policy.flags where key = p_key and version = p_version for update;
  if f.key is null then
    raise exception 'unknown flag' using errcode = 'no_data_found';
  end if;
  update policy.flags
     set state = p_state,
         started_at = case when p_state = 'running' then now() else started_at end,
         stopped_at = case when p_state = 'stopped' then now() else stopped_at end
   where key = p_key and version = p_version;

  perform app.audit_write(
    p_event_type   => 'flag.changed',
    p_subject_type => 'flag',
    p_subject_id   => p_key || '@' || p_version,
    p_actor_type   => 'operator',
    p_actor_id     => o.id,
    p_before       => jsonb_build_object('state', f.state),
    p_after        => jsonb_build_object('change', 'state', 'state', p_state),
    p_reason       => btrim(p_reason));
end;
$fn$;

revoke all on function app.flag_set_state(uuid, text, integer, app.flag_state, text)
  from public, anon, authenticated;

-- How many interactive, in-scope people each variant holds right now — the sample-ratio check
-- an experiment needs. Small cells suppressed like the dashboard.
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
  )
  select counts.v, case when counts.n between 1 and k - 1 then null else counts.n end,
         counts.n between 1 and k - 1
    from counts order by counts.i;
end;
$fn$;

revoke all on function app.flag_population(uuid, text, integer) from public, anon, authenticated;

commit;
