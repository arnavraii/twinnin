-- 380_analytics_flags.sql — M10-C. Product analytics and experiment flags.
--
-- WHAT THIS SUITE DEFENDS:
--
--   A. THE CATALOGUE: record_metric refuses an unknown metric and a derived one; a catalogued
--      counter still counts (positive control). Still no user-shaped column or parameter.
--   B. DERIVED FROM AUTHORITATIVE STATE: a closed day's rollup counts accounts, eligibility,
--      blocks and reports per person's own segment; it is idempotent; an open day is refused.
--   C. SMALL CELLS ARE SUPPRESSED: a segment total below the minimum comes back with NO value;
--      one at or above it comes back exactly (positive control). Range is bounded and closed.
--   D. OPERATOR PERMISSIONS: product lead and safety lead read analytics; a moderator does not;
--      only a product lead manages flags.
--   E. FLAGS ARE POLICY DATA: protected namespaces and protected capabilities can never be
--      flagged; a version is immutable; state is one-way; one live version per key; every
--      change audited with a reason.
--   F. ASSIGNMENT: deterministic, stored nowhere, close to the weights; a person who is not
--      interactive (rule 63), out of scope, or under a flag that is not running gets the
--      CONTROL; an unknown key is an error.
--   G. NOT CLIENT SURFACE.
--
-- Rules 6, 7, 44, 45, 50, 63; M0 6.1; M10 scope.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

-- A fixed, long-closed test day nothing else in the database touches.
do $$
declare v_ver uuid; v_day timestamptz := timestamptz '2020-03-03 12:00:00+00'; i integer;
        v_u uuid; v_on uuid[] := '{}'; v_qc uuid[] := '{}'; v_mod uuid; v_lead uuid; v_prod uuid;
        v_inert uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 980, now() - interval '1 day', now() - interval '1 day', 'analytics-test')
  returning id into v_ver;

  -- Six CA-ON / en-CA accounts and two CA-QC / fr-CA, all created and made eligible on the day.
  for i in 1 .. 8 loop
    v_u := gen_random_uuid();
    insert into auth.users (id) values (v_u);
    insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                           age_eligibility_policy_id, age_eligibility_policy_version,
                           declared_birth_date, timezone, created_at)
    values (v_u, case when i <= 6 then 'CA-ON' else 'CA-QC' end,
            case when i <= 6 then 'en-CA' else 'fr-CA' end,
            'eligible', v_day, v_ver, 980, '1995-01-01', 'America/Toronto', v_day);
    if i <= 6 then v_on := v_on || v_u; else v_qc := v_qc || v_u; end if;
  end loop;

  -- An account that is NOT interactive (rule 63), created today.
  v_inert := gen_random_uuid();
  insert into auth.users (id) values (v_inert);
  insert into app.users (id, jurisdiction_code, locale, declared_birth_date, timezone)
  values (v_inert, 'CA-ON', 'en-CA', '1995-01-01', 'America/Toronto');

  -- Five blocks by ON people (unsuppressed), one report by a QC person (suppressed).
  for i in 1 .. 5 loop
    insert into app.user_blocks (blocker_id, blocked_id, created_at) values (v_on[i], v_on[i + 1], v_day);
  end loop;
  insert into app.user_reports (reporter_id, subject_id, reason, created_at)
  values (v_qc[1], v_on[1], 'other', v_day);

  -- Operators.
  for i in 1 .. 3 loop insert into auth.users (id) values (gen_random_uuid()); end loop;
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Mod', 'moderator' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_mod;
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Lead', 'safety_lead' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_lead;
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Product', 'product_lead' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_prod;

  create temporary table ids(day date, on_users uuid[], qc_users uuid[], inert uuid,
                             md uuid, lead uuid, prod uuid) on commit drop;
  insert into ids values (date '2020-03-03', v_on, v_qc, v_inert, v_mod, v_lead, v_prod);
end $$;

-- ====================================================================== A. catalogue
do $$
declare v_err text; v_before bigint; v_after bigint;
begin
  begin
    perform app.record_metric('discovery.made_up_metric', 'CA-ON', 'en-CA');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := 'refused';
  end;
  perform chk('A1 an UNCATALOGUED metric is refused', v_err = 'refused', v_err);
  begin
    perform app.record_metric('accounts.created', 'CA-ON', 'en-CA');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := 'refused';
  end;
  perform chk('A2 a DERIVED metric can never be incremented by hand', v_err = 'refused', v_err);

  select coalesce(sum(value), 0) into v_before from app.metric_daily
   where metric = 'discovery.feed_served' and day = date '2020-03-04';
  perform app.record_metric('discovery.feed_served', 'CA-ON', 'en-CA', 2, timestamptz '2020-03-04 10:00+00');
  select coalesce(sum(value), 0) into v_after from app.metric_daily
   where metric = 'discovery.feed_served' and day = date '2020-03-04';
  perform chk('A3 POSITIVE CONTROL — a catalogued counter still counts', v_after = v_before + 2,
              v_before || '->' || v_after);

  perform chk('A4 no new analytics table has a user-shaped column',
              not exists (select 1 from information_schema.columns
                           where (table_schema, table_name) in (('app', 'metric_rollups'), ('app', 'metric_daily'),
                                                                ('policy', 'metric_definitions'), ('policy', 'flags'))
                             and column_name ~ '(^|_)(user|actor|subject|person)(_id)?$'));
  perform chk('A5 every 0021 live counter is catalogued (discovery keeps counting)',
              (select count(*) from policy.metric_definitions
                where key in ('discovery.feed_served', 'discovery.decision_recorded', 'discovery.match_created')
                  and kind = 'counter') = 3);
end $$;

-- ====================================================================== B. rollup
do $$
declare v record; v_err text; v_n1 integer; v_n2 integer;
begin
  select * into v from ids;
  v_n1 := app.rollup_metrics(v.day);
  perform chk('B1 accounts.created counted in each person''s own segment',
              (select value from app.metric_daily where day = v.day and metric = 'accounts.created'
                 and jurisdiction_code = 'CA-ON' and locale = 'en-CA') = 6
              and (select value from app.metric_daily where day = v.day and metric = 'accounts.created'
                 and jurisdiction_code = 'CA-QC' and locale = 'fr-CA') = 2);
  perform chk('B2 accounts.age_eligible counted from the authoritative timestamp',
              (select sum(value) from app.metric_daily where day = v.day and metric = 'accounts.age_eligible') = 8);
  perform chk('B3 blocks counted for the blocker, reports for the reporter',
              (select value from app.metric_daily where day = v.day and metric = 'safety.blocks'
                 and jurisdiction_code = 'CA-ON') = 5
              and (select value from app.metric_daily where day = v.day and metric = 'safety.reports'
                 and jurisdiction_code = 'CA-QC') = 1);

  v_n2 := app.rollup_metrics(v.day);
  perform chk('B4 the rollup is IDEMPOTENT — re-running replaces, never adds',
              v_n1 = v_n2 and (select value from app.metric_daily where day = v.day
                                  and metric = 'accounts.created' and jurisdiction_code = 'CA-ON') = 6,
              v_n1 || '/' || v_n2);
  perform chk('B5 the run is recorded', exists (select 1 from app.metric_rollups where day = v.day));

  begin
    perform app.rollup_metrics((now() at time zone 'UTC')::date);
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('B6 an OPEN day (today) is refused — a partial day is not a number', v_err = 'day_not_closed', v_err);
end $$;

-- ====================================================================== C. suppression
-- REQUIREMENT CHANGE (product owner, M10-C approval, 2026-11-18): "Suppressed cells must not be
-- recoverable through totals or overlapping filters." 0078 summed any day range; 0079 serves
-- closed ISO-WEEK cells only, each suppressed on its own, with no totals. These checks were
-- rewritten for that requirement (rule 58) — the test day 2020-03-03 is a Tuesday, in the
-- week of Monday 2020-03-02.
do $$
declare v record; v_err text; v_w1 jsonb; v_w12 jsonb;
begin
  select * into v from ids;
  delete from app.metric_rollups where day between date '2020-03-02' and date '2020-03-08';
  perform chk('C1 POSITIVE CONTROL — a week cell at the minimum (6 >= 5) is returned exactly',
              exists (select 1 from app.analytics_dashboard(v.prod, date '2020-03-02', date '2020-03-08') d
                       where d.metric = 'accounts.created' and d.jurisdiction_code = 'CA-ON'
                         and d.week_start = date '2020-03-02' and d.value = 6 and not d.suppressed));
  perform chk('C2 a week cell BELOW the minimum (2) is suppressed with NO value',
              exists (select 1 from app.analytics_dashboard(v.prod, date '2020-03-02', date '2020-03-08') d
                       where d.metric = 'accounts.created' and d.jurisdiction_code = 'CA-QC'
                         and d.value is null and d.suppressed));
  perform chk('C3 a single report is suppressed — in a small segment one is a person',
              exists (select 1 from app.analytics_dashboard(v.prod, date '2020-03-02', date '2020-03-08') d
                       where d.metric = 'safety.reports' and d.value is null and d.suppressed));
  perform chk('C4 the dashboard rolled up every day of the week itself',
              (select count(*) from app.metric_rollups
                where day between date '2020-03-02' and date '2020-03-08') = 7);
  perform chk('C5 no suppressed row anywhere carries a value',
              not exists (select 1 from app.analytics_dashboard(v.prod, date '2020-03-02', date '2020-03-15') d
                           where d.suppressed and d.value is not null));

  -- OVERLAPPING REQUESTS RECOVER NOTHING: the week cells of a one-week request and of a
  -- two-week request covering it are IDENTICAL, so their difference is the other week's own
  -- (already independently suppressed) cells — never a hidden value.
  select jsonb_agg(to_jsonb(d) order by d.metric, d.jurisdiction_code, d.locale) into v_w1
    from app.analytics_dashboard(v.prod, date '2020-03-02', date '2020-03-08') d;
  select jsonb_agg(to_jsonb(d) order by d.metric, d.jurisdiction_code, d.locale) into v_w12
    from app.analytics_dashboard(v.prod, date '2020-03-02', date '2020-03-15') d
   where d.week_start = date '2020-03-02';
  perform chk('C6 the same week cell has the same answer under overlapping requests', v_w1 = v_w12);
  perform chk('C7 NO TOTAL is served — every row is one week, one metric, one segment',
              not exists (select 1 from app.analytics_dashboard(v.prod, date '2020-03-02', date '2020-03-15') d
                           where d.week_start is null or d.jurisdiction_code is null or d.locale is null)
              and (select count(*) from app.analytics_dashboard(v.prod, date '2020-03-02', date '2020-03-15') d
                    where d.metric = 'accounts.created')
                = (select count(distinct (d.week_start, d.jurisdiction_code, d.locale))
                     from app.analytics_dashboard(v.prod, date '2020-03-02', date '2020-03-15') d
                    where d.metric = 'accounts.created'));

  begin
    perform * from app.analytics_dashboard(v.prod, date '2020-03-03', date '2020-03-08');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('C8 a range not starting on a Monday is refused (no day-level slicing)', v_err = 'range_invalid', v_err);
  begin
    perform * from app.analytics_dashboard(v.prod, date '2020-03-02', date '2020-03-07');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('C9 a range not ending on a Sunday is refused', v_err = 'range_invalid', v_err);
  begin
    perform * from app.analytics_dashboard(v.prod, date '2020-03-02', date '2020-03-02' + 7 * 14 - 1);
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('C10 a range over the configured maximum is refused', v_err = 'range_invalid', v_err);
  begin
    perform * from app.analytics_dashboard(v.prod,
      date_trunc('week', now() at time zone 'UTC')::date,
      date_trunc('week', now() at time zone 'UTC')::date + 6);
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('C11 the current, unfinished week is refused', v_err = 'range_invalid', v_err);
  begin
    update policy.analytics_settings set min_cell_count = 1;
    v_err := 'none';
  exception when check_violation then v_err := 'refused';
  end;
  perform chk('C12 suppression cannot be configured below 3', v_err = 'refused', v_err);
end $$;

-- ====================================================================== D. permissions
do $$
declare v record; v_err text;
begin
  select * into v from ids;
  begin
    perform * from app.analytics_dashboard(v.md, date '2020-03-02', date '2020-03-08');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('D1 a MODERATOR cannot read analytics (least privilege)', v_err = 'refused', v_err);
  perform chk('D2 POSITIVE CONTROL — a safety lead can',
              (select count(*) from app.analytics_dashboard(v.lead, date '2020-03-02', date '2020-03-08')) > 0);
  begin
    perform app.flag_create(v.lead, 'discover.test_flag', 'x', array['control', 'b'], array[50, 50], null, 'r');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('D3 a safety lead can READ flags but not manage them', v_err = 'refused', v_err);
  begin
    perform * from app.flags_list(v.md);
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('D4 a moderator cannot even list flags', v_err = 'refused', v_err);
end $$;

-- ====================================================================== E. flags as policy
do $$
declare v record; v_err text; v_ver integer; v_audit integer;
begin
  select * into v from ids;
  select count(*) into v_audit from audit.events where event_type = 'flag.changed';

  -- Protected areas, by namespace and by capability.
  foreach v_err in array array['safety.new_button', 'eligibility.relax', 'consent.copy', 'pricing.tier',
                               'moderation.auto', 'location.precision', 'chemistry.formula'] loop
    begin
      perform app.flag_create(v.prod, v_err, 'x', array['control', 'b'], array[50, 50], null, 'r');
      perform chk('E1 protected namespace refused: ' || v_err, false, 'accepted');
    exception when insufficient_privilege then
      perform chk('E1 protected namespace refused: ' || v_err, sqlerrm like 'flag_protected%');
    end;
  end loop;

  begin
    perform app.flag_create(v.prod, 'discover.feed_copy', 'x', array['control', 'b'], array[50, 50], null, '');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('E2 creating a flag needs a reason', v_err = 'reason_required', v_err);
  begin
    perform app.flag_create(v.prod, 'discover.feed_copy', 'x', array['control', 'b'], array[50, 40], null, 'r');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('E3 weights that do not sum to 100 are refused', v_err = 'flag_shape_invalid', v_err);

  v_ver := app.flag_create(v.prod, 'discover.feed_copy', 'Feed intro copy', array['control', 'warm'],
                           array[50, 50], null, 'test hypothesis');
  perform chk('E4 POSITIVE CONTROL — an ordinary product flag is created as draft v1',
              v_ver = 1 and (select state from policy.flags where key = 'discover.feed_copy') = 'draft');
  begin
    perform app.flag_create(v.prod, 'discover.feed_copy', 'again', array['control', 'b'], array[50, 50], null, 'r');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('E5 one live version per key', v_err = 'flag_live_version_exists', v_err);
  begin
    update policy.flags set weights = array[10, 90] where key = 'discover.feed_copy';
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('E6 a flag version is immutable — weights cannot be edited in place', v_err = 'refused', v_err);
  begin
    delete from policy.flags where key = 'discover.feed_copy';
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('E7 flags are append-only — no delete', v_err = 'refused', v_err);

  perform app.flag_set_state(v.prod, 'discover.feed_copy', 1, 'running', 'start test');
  perform app.flag_set_state(v.prod, 'discover.feed_copy', 1, 'stopped', 'stop test');
  begin
    perform app.flag_set_state(v.prod, 'discover.feed_copy', 1, 'running', 'restart');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := 'refused';
  end;
  perform chk('E8 a stopped flag never restarts — a re-run is a new version', v_err = 'refused', v_err);
  -- Two statements, not one expression: the first draft created and counted in one AND, and
  -- SQL may evaluate the count first — it saw one salt and failed a correct implementation.
  v_ver := app.flag_create(v.prod, 'discover.feed_copy', 'Feed intro copy', array['control', 'warm'],
                           array[50, 50], null, 'rerun');
  perform chk('E9 a new version after stopping gets v2 and a NEW salt',
              v_ver = 2 and (select count(distinct salt) from policy.flags where key = 'discover.feed_copy') = 2,
              v_ver::text);
  perform chk('E10 every change was audited with its reason, as the operator',
              (select count(*) from audit.events where event_type = 'flag.changed') = v_audit + 4
              and not exists (select 1 from audit.events where event_type = 'flag.changed'
                                and (actor_type <> 'operator' or coalesce(reason, '') = '')));
  begin
    perform app.flag_create(v.prod, 'discover.region_copy', 'x', array['control', 'b'], array[50, 50],
                            array['ZZ-XX'], 'r');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('E11 an unknown jurisdiction in scope is refused', v_err = 'flag_jurisdiction_unknown', v_err);
end $$;

-- ====================================================================== F. assignment
do $$
declare v record; v_err text; v_hits integer := 0; i integer; v_var text; v_reason text;
begin
  select * into v from ids;
  -- Distribution over 4000 synthetic ids (no account needed — the bucket is pure).
  for i in 1 .. 4000 loop
    if app.flag_bucket('dist-test', gen_random_uuid()) < 30 then v_hits := v_hits + 1; end if;
  end loop;
  perform chk('F1 buckets are close to the weights (30% ± 4)', v_hits between 1040 and 1360, v_hits::text);
  perform chk('F2 assignment is DETERMINISTIC for the same salt and person',
              app.flag_bucket('s', v.on_users[1]) = app.flag_bucket('s', v.on_users[1]));

  perform app.flag_create(v.prod, 'play.invite_copy', 'x', array['control', 'treat'], array[0, 100], null, 'r');
  perform app.flag_create(v.prod, 'play.qc_only', 'x', array['control', 'treat'], array[0, 100], array['CA-QC'], 'r');
  perform app.flag_set_state(v.prod, 'play.invite_copy', 1, 'running', 'go');
  perform app.flag_set_state(v.prod, 'play.qc_only', 1, 'running', 'go');

  select variant, reason into v_var, v_reason from app.flag_variant(v.on_users[1], 'play.invite_copy');
  perform chk('F3 POSITIVE CONTROL — an interactive person in scope is assigned (100% treat)',
              v_var = 'treat' and v_reason = 'assigned', v_var || '/' || v_reason);
  select variant, reason into v_var, v_reason from app.flag_variant(v.inert, 'play.invite_copy');
  perform chk('F4 a person who is NOT interactive (rule 63) gets the CONTROL',
              v_var = 'control' and v_reason = 'not_eligible', v_var || '/' || v_reason);
  select variant, reason into v_var, v_reason from app.flag_variant(v.on_users[1], 'play.qc_only');
  perform chk('F5 out of scope gets the CONTROL', v_var = 'control' and v_reason = 'out_of_scope');
  select variant into v_var from app.flag_variant(v.qc_users[1], 'play.qc_only');
  perform chk('F6 POSITIVE CONTROL — in scope is assigned', v_var = 'treat');
  select variant, reason into v_var, v_reason from app.flag_variant(v.on_users[1], 'discover.feed_copy');
  perform chk('F7 a flag that is not running gives the CONTROL', v_var = 'control' and v_reason = 'not_running');
  begin
    perform * from app.flag_variant(v.on_users[1], 'never.defined');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := 'refused';
  end;
  perform chk('F8 an UNKNOWN flag is an error, never a silent default', v_err = 'refused', v_err);
  perform chk('F9 my_flags lists RUNNING flags only, with the version (rule 45)',
              (select array_agg(flag_key || '=' || variant || '@' || version order by flag_key)
                 from app.my_flags(v.on_users[1]))
              = array['play.invite_copy=treat@1', 'play.qc_only=control@1']);
  -- 0079: counts ROUNDED DOWN to a multiple of the minimum; ALL variants suppressed when any is
  -- a small cell (the sum of variants is a jurisdiction population). Rewritten for that
  -- requirement (rule 58).
  perform chk('F10 population: counts rounded to a multiple of the minimum, never exact',
              (select bool_and(case when p.variant = 'control' then p.people = 0
                                    else p.people >= 5 and p.people % 5 = 0 end and not p.suppressed)
                 from app.flag_population(v.prod, 'play.invite_copy', 1) p));
  perform chk('F10b one small variant suppresses EVERY variant, with no value',
              (select bool_and(p.suppressed and p.people is null)
                 from app.flag_population(v.prod, 'play.qc_only', 1) p));
  perform chk('F11 nothing stores an assignment — no table has a flag+user shape',
              not exists (select 1 from information_schema.columns c1
                            join information_schema.columns c2
                              on (c1.table_schema, c1.table_name) = (c2.table_schema, c2.table_name)
                           where c1.table_schema in ('app', 'policy')
                             and c1.column_name in ('flag_key', 'flag') and c2.column_name = 'user_id'));
end $$;

-- ====================================================================== G. not client surface
do $$
begin
  perform chk('G1 no client role reads flags, metrics or settings',
              not has_table_privilege('authenticated', 'policy.flags', 'select')
              and not has_table_privilege('authenticated', 'app.metric_daily', 'select')
              and not has_table_privilege('authenticated', 'policy.analytics_settings', 'select'));
  perform chk('G2 no client role calls the dashboard, flag management, the resolver or the rollup',
              not has_function_privilege('authenticated', 'app.analytics_dashboard(uuid, date, date)', 'execute')
              and not has_function_privilege('authenticated', 'app.flag_create(uuid, text, text, text[], integer[], text[], text)', 'execute')
              and not has_function_privilege('authenticated', 'app.flag_set_state(uuid, text, integer, app.flag_state, text)', 'execute')
              and not has_function_privilege('authenticated', 'app.flag_variant(uuid, text)', 'execute')
              and not has_function_privilege('authenticated', 'app.my_flags(uuid)', 'execute')
              and not has_function_privilege('anon', 'app.rollup_metrics(date)', 'execute')
              and not has_function_privilege('authenticated', 'app.record_metric(text, text, text, bigint, timestamptz)', 'execute'));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '380_analytics_flags: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '380_analytics_flags FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: the metric catalogue — unknown and derived metrics refused, counters still count';
  raise notice 'PASS: derived metrics from authoritative state, closed days only, idempotent';
  raise notice 'PASS: small cells suppressed with no value; range bounded and closed';
  raise notice 'PASS: operator permissions — moderators see neither; only a product lead manages flags';
  raise notice 'PASS: flags are versioned, append-only policy data that can never touch a protected area';
  raise notice 'PASS: deterministic assignment stored nowhere; control for inert, out-of-scope, not running';
  raise notice 'PASS: not client surface';
end $$;

rollback;
