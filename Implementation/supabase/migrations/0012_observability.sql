-- 0012_observability.sql
-- Jurisdiction- and locale-segmented metrics, the M0 6.3 conversion guardrails, and
-- latency measurement segmented by user country.
--
-- Spec: M0 6.1, M0 6.3, TDD E3 (latency measured per country from M5), D-M5-02.
--
-- Design constraint: observability adds NO new personal data. The guardrails are VIEWS
-- over data that already exists, and the latency table holds a country and a bucket, with
-- no user reference at all. An observability store that accumulates its own copy of
-- personal data is the commonest way a privacy position quietly degrades.

begin;

-- ---------------------------------------------------------------- conversion guardrails
-- M0 6.3: verified-and-discoverable rate per signup, and age-assurance completion rate by
-- jurisdiction and method. Monitored against the approved 33-tap onboarding baseline
-- (rule 19) — structural validity was explicitly not accepted as adequacy.

create or replace view app.guardrail_verification_funnel as
  select u.jurisdiction_code,
         u.locale,
         date_trunc('day', u.created_at) as cohort_day,
         count(*)                                                        as signups,
         count(*) filter (where u.verification_state = 'verified')       as verified,
         count(*) filter (where u.verification_state = 'pending')        as pending,
         count(*) filter (where u.verification_state = 'rejected')       as rejected,
         count(*) filter (where u.verification_state = 'unverified')     as unverified,
         -- the guardrail itself
         round(
           count(*) filter (where u.verification_state = 'verified')::numeric
           / nullif(count(*), 0), 4
         ) as verified_and_discoverable_rate
    from app.users u
   where u.deleted_at is null
   group by 1, 2, 3;

comment on view app.guardrail_verification_funnel is
  'M0 6.3 guardrail: verified-and-discoverable rate per signup, segmented by jurisdiction
   and locale (M0 6.1). Aggregate only — no user is identifiable in a row.';

create or replace view app.guardrail_assurance_completion as
  select r.jurisdiction_code,
         r.method_class,
         date_trunc('day', r.created_at) as day,
         count(*)                                             as attempts,
         count(*) filter (where r.outcome = 'passed')          as passed,
         count(*) filter (where r.outcome = 'failed')          as failed,
         count(*) filter (where r.outcome = 'inconclusive')    as inconclusive,
         count(*) filter (where r.outcome = 'abandoned')       as abandoned,
         round(count(*) filter (where r.outcome = 'passed')::numeric
               / nullif(count(*), 0), 4)                       as completion_rate
    from app.assurance_results r
   group by 1, 2, 3;

comment on view app.guardrail_assurance_completion is
  'M0 6.3 guardrail: age-assurance completion rate BY JURISDICTION AND METHOD. Segmenting
   by method is what will show whether the non-biometric path (M0 C4) is usable in
   practice or merely present.';

-- Compliance posture, as a number rather than an assertion.
create or replace view app.guardrail_destruction_posture as
  select count(*) filter (where artefact_destroyed_at is not null)      as destroyed,
         count(*) filter (where artefact_destroyed_at is null
                            and artefact_custody <> 'none_captured')    as outstanding,
         count(*) filter (where artefact_destroyed_at is null
                            and artefact_custody <> 'none_captured'
                            and artefact_destroy_due_at < now())        as overdue,
         max(now() - artefact_destroy_due_at) filter (
           where artefact_destroyed_at is null
             and artefact_custody <> 'none_captured'
             and artefact_destroy_due_at < now())                       as worst_overdue_by
    from app.assurance_results;

-- Quebec readiness as a count, not a judgement (D-M4-19 reasoning, applied to locales).
create or replace view app.guardrail_locale_requirements as
  select j.code as jurisdiction_code,
         rel.state as release_state,
         array_agg(l.locale order by l.locale) filter (where l.required) as required_locales
    from policy.jurisdictions j
    join policy.jurisdiction_release rel on rel.jurisdiction_code = j.code
    left join policy.versions v
      on v.jurisdiction_code = j.code and v.effective_to is null
    left join policy.locales l on l.version_id = v.id
   group by 1, 2;

-- ---------------------------------------------------------------- latency
-- TDD E3 / D-M5-02: latency measured for Canadian and US users SEPARATELY from M5.
-- No user reference, by design: this table answers "how slow is the US?", never
-- "how slow is this person?".
create table app.latency_samples (
  id            bigint generated always as identity primary key,
  observed_at   timestamptz not null default now(),
  -- segmentation axes only
  country       text not null,
  operation     text not null,
  duration_ms   integer not null,
  region        text not null,

  constraint latency_country_known check (country in ('CA', 'US', 'other')),
  constraint latency_duration_sane check (duration_ms between 0 and 120000),
  constraint latency_operation_fmt check (operation ~ '^[a-z][a-z0-9_.-]{2,63}$')
);

comment on table app.latency_samples is
  'Deliberately carries NO user id. Segmented by country because the Canadian primary
   region means US users traverse the border on every authoritative call, and whether
   that meets the SLO is an M11 validation that needs M5 instrumentation to answer.';

create index latency_samples_lookup
  on app.latency_samples (country, operation, observed_at desc);

create or replace view app.latency_by_country as
  select country,
         operation,
         date_trunc('hour', observed_at) as hour,
         count(*)                                                    as samples,
         percentile_disc(0.50) within group (order by duration_ms)    as p50_ms,
         percentile_disc(0.95) within group (order by duration_ms)    as p95_ms,
         percentile_disc(0.99) within group (order by duration_ms)    as p99_ms,
         max(duration_ms)                                            as max_ms
    from app.latency_samples
   group by 1, 2, 3;

comment on view app.latency_by_country is
  'The M11 question, instrumented at M5: does a US user served from ca-central-1 meet the
   approved SLOs? If not, the response is a CR against the objective or the architecture,
   never undocumented cross-border replication (TDD E3).';

create or replace function app.record_latency(
  p_country     text,
  p_operation   text,
  p_duration_ms integer,
  p_region      text
)
returns void
language sql
security definer
set search_path = app, pg_temp
as $$
  insert into app.latency_samples (country, operation, duration_ms, region)
  values (case when p_country in ('CA','US') then p_country else 'other' end,
          p_operation, least(greatest(p_duration_ms, 0), 120000), p_region)
$$;

revoke all on function app.record_latency from public, anon, authenticated;

-- Retention: samples are operational telemetry, not records. Bounded, policy-driven.
create or replace function app.prune_latency_samples()
returns integer
language plpgsql
security definer
set search_path = app, policy, pg_temp
as $$
declare
  v_period interval;
  v_count  integer;
begin
  -- Operational logs category: a null period means the period is not established, and
  -- the job refuses rather than assuming one (rule 52).
  select r.retention_period into v_period
    from policy.retention r
    join policy.versions v on v.id = r.version_id
   where r.data_category = 'operational_logs'
     and v.effective_to is null
   order by v.effective_from desc
   limit 1;

  if v_period is null then
    raise exception
      'no established retention period for operational_logs (M0 C16)'
      using errcode = 'restrict_violation';
  end if;

  delete from app.latency_samples where observed_at < now() - v_period;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function app.prune_latency_samples from public, anon, authenticated;

-- ---------------------------------------------------------------- exposure
alter table app.latency_samples enable row level security;
-- No policies and no grants: observability is operator tooling under the service role.
revoke all on app.latency_samples from anon, authenticated;
revoke all on app.guardrail_verification_funnel from anon, authenticated;
revoke all on app.guardrail_assurance_completion from anon, authenticated;
revoke all on app.guardrail_destruction_posture from anon, authenticated;
revoke all on app.guardrail_locale_requirements from anon, authenticated;
revoke all on app.latency_by_country from anon, authenticated;

commit;
