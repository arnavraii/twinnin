-- 060_observability.sql
-- Segmented metrics, the M0 6.3 conversion guardrails, latency by country, and the
-- requirement that observability adds no new personal data.

\set ON_ERROR_STOP on

begin;

do $$
declare v_ver uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-QC', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted');
  insert into policy.locales (version_id, locale, required)
  values (v_ver, 'fr-CA', true), (v_ver, 'en-CA', false);
  insert into policy.retention (version_id, data_category, retention_class, retention_period, legal_basis)
  values (v_ver, 'operational_logs', 'short', interval '14 days', 'test fixture');
end;
$$;

-- ---------------------------------------------------------------- no new personal data
do $$
declare v_bad text;
begin
  -- The latency table must carry no user reference at all: it answers "how slow is the
  -- US?", never "how slow is this person?".
  select string_agg(column_name, ', ') into v_bad
    from information_schema.columns
   where table_schema = 'app' and table_name = 'latency_samples'
     and column_name ~* '(user|account|profile|session|device|ip|email)';
  if v_bad is not null then
    raise exception 'app.latency_samples carries a user reference: %', v_bad;
  end if;

  -- Guardrail views must be aggregates. A user id in a "metric" is a tracking table.
  select string_agg(table_name || '.' || column_name, ', ') into v_bad
    from information_schema.columns
   where table_schema = 'app'
     and table_name like 'guardrail_%'
     and column_name ~* '^(user_id|id|email|display_name)$';
  if v_bad is not null then
    raise exception 'a guardrail view exposes an individual: %', v_bad;
  end if;

  raise notice 'PASS: observability adds no new personal data';
end;
$$;

-- ---------------------------------------------------------------- not client-exposed
do $$
begin
  if exists (
    select 1 from information_schema.role_table_grants
     where table_schema = 'app'
       and (table_name like 'guardrail_%' or table_name in ('latency_samples', 'latency_by_country'))
       and grantee in ('anon', 'authenticated')
  ) then
    raise exception 'observability is operator tooling and must not be client-readable';
  end if;
  raise notice 'PASS: observability is not client-readable';
end;
$$;

-- ---------------------------------------------------------------- conversion guardrails
do $$
declare
  v_rate numeric;
  v_signups bigint;
  i integer;
  u uuid;
begin
  -- Ten signups in CA-QC; six reach verified.
  for i in 1..10 loop
    u := gen_random_uuid();
    insert into auth.users (id) values (u);
    insert into app.users (id, jurisdiction_code, locale) values (u, 'CA-QC', 'fr-CA');
    if i <= 6 then
      perform app.set_verification_state(u, 'pending', 'service');
      perform app.set_verification_state(u, 'verified', 'service', null,
        (select id from policy.versions where jurisdiction_code='CA-QC' and version=1), 1,
        'test');
    end if;
  end loop;

  select signups, verified_and_discoverable_rate into v_signups, v_rate
    from app.guardrail_verification_funnel
   where jurisdiction_code = 'CA-QC' and locale = 'fr-CA'
     and cohort_day = date_trunc('day', now());

  if v_signups <> 10 then
    raise exception 'funnel counted % signups, expected 10', v_signups;
  end if;
  if v_rate <> 0.6000 then
    raise exception 'verified-and-discoverable rate was %, expected 0.6', v_rate;
  end if;

  raise notice 'PASS: M0 6.3 verified-and-discoverable rate is computed, segmented by jurisdiction and locale';
end;
$$;

-- ---------------------------------------------------------------- assurance completion
do $$
declare v_rate numeric; v_attempts bigint;
begin
  select attempts, completion_rate into v_attempts, v_rate
    from app.guardrail_assurance_completion
   where jurisdiction_code = 'CA-QC' and method_class = 'credit_reference'
     and day = date_trunc('day', now());

  -- No assurance results were recorded in this fixture, only direct state changes, so the
  -- completion view should be empty rather than reporting a misleading zero.
  if v_attempts is not null then
    raise exception 'completion view invented rows with no assurance results';
  end if;

  raise notice 'PASS: assurance completion reports nothing rather than a misleading zero';
end;
$$;

-- ---------------------------------------------------------------- latency by country
do $$
declare v_p95 integer; v_ca integer; v_us integer;
begin
  -- Canadian users: fast. US users: slower, because they cross the border on every
  -- authoritative call (TDD E3). This is the measurement that answers the M11 question.
  for i in 1..20 loop
    perform app.record_latency('CA', 'assurance.start', 40 + i, 'ca-central-1');
    perform app.record_latency('US', 'assurance.start', 120 + i * 2, 'ca-central-1');
  end loop;

  select p95_ms into v_ca from app.latency_by_country
   where country = 'CA' and operation = 'assurance.start'
     and hour = date_trunc('hour', now());
  select p95_ms into v_us from app.latency_by_country
   where country = 'US' and operation = 'assurance.start'
     and hour = date_trunc('hour', now());

  if v_ca is null or v_us is null then
    raise exception 'latency percentiles not computed';
  end if;
  if v_us <= v_ca then
    raise exception 'fixture error: US latency should exceed CA in this sample';
  end if;

  -- An unknown country is bucketed, never stored raw.
  perform app.record_latency('GB', 'assurance.start', 300, 'ca-central-1');
  if not exists (select 1 from app.latency_samples where country = 'other') then
    raise exception 'an out-of-scope country was not bucketed as other';
  end if;
  if exists (select 1 from app.latency_samples where country = 'GB') then
    raise exception 'a raw out-of-scope country code was stored';
  end if;

  raise notice 'PASS: latency is measured and segmented by country, CA and US separately';
end;
$$;

-- ---------------------------------------------------------------- telemetry retention
do $$
declare v_deleted integer; v_failed boolean := false;
begin
  insert into app.latency_samples (observed_at, country, operation, duration_ms, region)
  values (now() - interval '30 days', 'CA', 'old.sample', 50, 'ca-central-1');

  v_deleted := app.prune_latency_samples();
  if v_deleted < 1 then
    raise exception 'prune did not remove a sample older than the retention period';
  end if;

  -- With no established period, the prune must refuse rather than assume one (rule 52).
  delete from policy.retention where data_category = 'operational_logs';
  begin
    perform app.prune_latency_samples();
  exception when others then
    v_failed := true;
  end;
  if not v_failed then
    raise exception 'telemetry prune ran with no established retention period';
  end if;

  raise notice 'PASS: telemetry retention is policy-driven and fails closed';
end;
$$;

-- ---------------------------------------------------------------- locale readiness
do $$
declare v_locales text[];
begin
  select required_locales into v_locales
    from app.guardrail_locale_requirements where jurisdiction_code = 'CA-QC';
  if v_locales is null or not ('fr-CA' = any (v_locales)) then
    raise exception 'Quebec does not report fr-CA as a required locale';
  end if;
  raise notice 'PASS: required locales are reported per jurisdiction as a count, not a judgement';
end;
$$;

rollback;
