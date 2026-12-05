-- 080_two_user_e2e.sql
-- Two-user end-to-end, through the real domain path. Requires tests/ci/two_user_fixtures.sql.
--
-- M5 exit criterion 1. This is deliberately the M5 slice of the journey: signup,
-- assurance, becoming interactive, a cross-border pair ceiling, and a date plan
-- confirming on mutual agreement. Discovery and matching are M6; games are M7.

\set ON_ERROR_STOP on

begin;

select fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
select fixtures.seed_policy('CA-QC', 'chemistry', 18::smallint);
select fixtures.seed_policy('US-TX', 'romantic', 21::smallint);

-- ---------------------------------------------------------------- same-jurisdiction pair
do $$
declare
  p record;
  v_band text;
begin
  select * into p from fixtures.seed_connected_pair('CA-ON', 'CA-ON');

  -- Both arrived at verified through the real assurance path.
  if not app.is_interactive(p.user_a) or not app.is_interactive(p.user_b) then
    raise exception 'fixture pair is not interactive';
  end if;

  -- Both eligibility decisions name their policy version (FDD E4).
  if exists (
    select 1 from app.users
     where id in (p.user_a, p.user_b) and age_eligibility_policy_version is null
  ) then
    raise exception 'a fixture eligibility decision did not record its policy version';
  end if;

  -- CR-027: standard onboarding creates NO assurance attempt and NO artefact at all.
  if exists (select 1 from app.assurance_results
              where user_id in (p.user_a, p.user_b)) then
    raise exception 'standard onboarding produced an assurance result';
  end if;
  if exists (select 1 from app.assurance_consents
              where user_id in (p.user_a, p.user_b)) then
    raise exception 'standard onboarding produced a consent record';
  end if;

  -- Placed near each other, they see a BAND and nothing finer.
  perform fixtures.place_pair_nearby(p.user_a, p.user_b);
  v_band := app.distance_band_between(p.user_a, p.user_b);
  if v_band <> 'distance.under_5km' then
    raise exception 'two users ~1 km apart banded as %', v_band;
  end if;

  raise notice 'PASS: two users sign up, verify through the real path, and see a banded distance';
end;
$$;

-- ---------------------------------------------------------------- cross-border pair
do $$
declare
  p record;
  v_ceiling app.intensity_level;
  v_a_ver integer;
  v_b_ver integer;
begin
  -- Quebec (chemistry, drinking age 18) with Texas (romantic, drinking age 21).
  select * into p from fixtures.seed_connected_pair('CA-QC', 'US-TX');

  select effective_ceiling, policy_a_version, policy_b_version
    into v_ceiling, v_a_ver, v_b_ver
    from policy.pair_ceiling('CA-QC', 'US-TX', 'chemistry');

  -- Per-pair rules take the STRICTER of the two (rule 11).
  if v_ceiling <> 'romantic' then
    raise exception 'cross-border pair ceiling was %, expected romantic', v_ceiling;
  end if;
  if v_a_ver is null or v_b_ver is null then
    raise exception 'a cross-border decision did not name both policy versions';
  end if;

  -- Per-user rules follow each user's own jurisdiction: the drinking ages differ, and
  -- neither user inherits the other's.
  if (select drinking_age from policy.resolve('CA-QC')) <> 18
     or (select drinking_age from policy.resolve('US-TX')) <> 21 then
    raise exception 'per-user drinking age was not resolved per jurisdiction';
  end if;

  raise notice 'PASS: a cross-border pair takes the stricter ceiling while per-user rules stay per user';
end;
$$;

-- ---------------------------------------------------------------- date plan E2E
do $$
declare
  p record;
  v_plan uuid; o1 uuid; o2 uuid; v_sel uuid;
begin
  select * into p from fixtures.seed_connected_pair('CA-ON', 'CA-ON');

  insert into app.date_plans (connection_id, conversation_id, created_by)
  values (p.connection_id, p.conversation_id, p.user_a) returning id into v_plan;

  insert into app.date_plan_options
    (plan_id, proposed_by, sort_order, venue_name, venue_jurisdiction_code, date_type)
  values (v_plan, p.user_a, 1, 'Coffee Place', 'CA-ON', 'coffee') returning id into o1;
  insert into app.date_plan_options
    (plan_id, proposed_by, sort_order, venue_name, venue_jurisdiction_code, date_type)
  values (v_plan, p.user_b, 2, 'Wine Bar', 'CA-ON', 'drinks') returning id into o2;

  -- Unselected options stay visible and votable (rule 33).
  if (select count(*) from app.date_plan_options where plan_id = v_plan) <> 2 then
    raise exception 'both options should remain present';
  end if;

  insert into app.date_plan_option_votes (option_id, user_id) values (o2, p.user_a);
  insert into app.date_plan_option_votes (option_id, user_id) values (o2, p.user_b);

  v_sel := app.try_confirm_date_plan(v_plan);
  if v_sel is distinct from o2 then
    raise exception 'the plan did not confirm on the mutually voted option';
  end if;
  if (select confirmed_at from app.date_plans where id = v_plan) is null then
    raise exception 'confirmation timestamp not set';
  end if;

  -- The venue's jurisdiction governs drinking-age gating for BOTH users (M0 4.1, C11).
  if (select venue_jurisdiction_code from app.date_plan_options where id = o2) <> 'CA-ON' then
    raise exception 'venue jurisdiction not recorded on the option';
  end if;

  raise notice 'PASS: a two-user date plan confirms on mutual agreement, end to end';
end;
$$;

-- ---------------------------------------------------------------- unverified is inert
do $$
declare
  u uuid;
  p record;
begin
  select * into p from fixtures.seed_connected_pair('CA-ON', 'CA-ON');
  u := fixtures.seed_user('CA-ON', 'unverified_fixture', false);

  if app.is_interactive(u) then
    raise exception 'an unverified fixture user is interactive';
  end if;

  -- The vote policy requires the voter to be interactive, so an unverified user cannot
  -- vote even where they are somehow a participant.
  if exists (
    select 1 from pg_policies
     where schemaname = 'app' and tablename = 'date_plan_option_votes'
       and cmd = 'INSERT' and with_check not like '%is_interactive%'
  ) then
    raise exception 'the vote insert policy does not require an interactive user';
  end if;

  raise notice 'PASS: an unverified account is inert, including on date-plan votes';
end;
$$;

-- ---------------------------------------------------------------- guardrails populated
do $$
declare v_signups bigint;
begin
  select sum(signups) into v_signups from app.guardrail_verification_funnel;
  if coalesce(v_signups, 0) < 7 then
    raise exception 'the funnel guardrail did not observe the fixture signups';
  end if;

  -- CR-027: the assurance-completion guardrail is now empty by design in MVP, because
  -- standard onboarding runs no assurance attempt. Eligibility is observed instead.
  if not exists (select 1 from app.age_eligibility_evidence
                  where method_class = 'declared_dob' and satisfied) then
    raise exception 'no declared-DOB evidence was recorded for the fixture journey';
  end if;

  raise notice 'PASS: the conversion guardrails observe a real two-user journey';
end;
$$;

rollback;
