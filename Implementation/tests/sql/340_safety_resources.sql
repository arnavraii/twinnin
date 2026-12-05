-- 340_safety_resources.sql — M9-D. Per-jurisdiction safety resources (M0 C10).
--
-- WHAT THIS SUITE DEFENDS:
--
--   A. RESOLUTION IS BY JURISDICTION, decided by the server: a person sees their country's
--      resources and their own province's or state's, the specific first, and nothing of
--      another country.
--   B. A DATE IN ANOTHER JURISDICTION adds that jurisdiction's resources (M0 9.4) — only for a
--      confirmed plan the caller is IN, and only when it differs from home.
--   C. VERSIONED AND APPEND-ONLY: a correction is a new version and the newest wins; an
--      inactive or not-yet-effective version resolves to nothing; an edit is refused.
--   D. NOTHING IS PRESENTED AS VERIFIED: every seeded row cites an official https source and
--      is `cited_unverified`; production designation is answered mechanically and is false;
--      `verified` requires a named person.
--   E. NOT CLIENT SURFACE: no client role reads the table or calls the resolver.
--
-- M0 C10 / 9.4; FDD 5.13; rules 6, 7, 45.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare
  v_ver uuid; v_a uuid; v_b uuid; v_c uuid; v_conv uuid; v_plan uuid; v_venue uuid;
  v_opt uuid; v_us uuid; v_us_opt uuid; v_when timestamptz;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 940, now() - interval '1 day', now() - interval '1 day', 'sr-test')
  returning id into v_ver;
  v_a := gen_random_uuid(); v_b := gen_random_uuid(); v_c := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b), (v_c);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version,
                         declared_birth_date, timezone)
  values (v_a, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 940, '1996-01-01', 'America/Toronto'),
         (v_b, 'CA-ON', 'fr-CA', 'eligible', now(), v_ver, 940, '1995-05-05', 'America/Toronto'),
         (v_c, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 940, '1994-04-04', 'America/Toronto');
  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id) values (v_conv, v_a), (v_conv, v_b);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_a, v_b), greatest(v_a, v_b), v_conv);

  select plan_id into v_plan from app.create_date_plan(v_a, v_conv);
  v_when := now() + interval '3 days';
  select id into v_venue from app.venues where name = 'Dark Horse Espresso';
  select id into v_us from app.venues where name = 'Please Don''t Tell';
  select option_id into v_opt from app.add_date_option(v_a, v_plan, v_venue, 'coffee', v_when);
  select option_id into v_us_opt from app.add_date_option(v_a, v_plan, v_us, 'coffee', v_when);

  create temporary table ids(a uuid, b uuid, c uuid, plan uuid, opt uuid, us_opt uuid) on commit drop;
  insert into ids values (v_a, v_b, v_c, v_plan, v_opt, v_us_opt);
end $$;

-- ====================================================================== A. by jurisdiction
do $$
declare v record; v_keys text[];
begin
  select * into v from ids;
  select array_agg(resource_key order by resource_key) into v_keys
    from app.safety_resources_for(v.a);
  perform chk('A1 an Ontario person sees Canada''s resources', v_keys = array['ca-988', 'ca-emergency'],
              array_to_string(v_keys, ','));
  perform chk('A2 and none of another country''s',
              not exists (select 1 from app.safety_resources_for(v.a) where resource_key like 'us-%'));
  perform chk('A3 emergency comes first',
              (select resource_type from app.safety_resources_for(v.a) limit 1) = 'emergency');
  perform chk('A4 every row names its version and its jurisdiction (rule 45)',
              not exists (select 1 from app.safety_resources_for(v.a)
                           where version is null or jurisdiction_code is null));
  perform chk('A5 the jurisdiction''s own display names come with it',
              (select display_name_fr from app.safety_resources_for(v.a) limit 1) is not null);

  -- A PROVINCE'S OWN ROW comes before the country's within its type.
  insert into policy.safety_resources (resource_key, version, jurisdiction_code, resource_type,
    name_en, phone, languages, source_url, source_checked_on, effective_from, review_due)
  values ('t-on-crisis', 1, 'CA-ON', 'crisis', 'Test Ontario line', '5550100', array['en'],
          'https://example.invalid/source', current_date, current_date, current_date + 30);
  perform chk('A6 a province''s own resource is listed before the country''s of the same type',
              (select array_agg(resource_key) from app.safety_resources_for(v.a)
                where resource_type = 'crisis') = array['t-on-crisis', 'ca-988']);
  perform chk('A7 and another province''s is not listed',
              not exists (select 1 from app.safety_resources_in('CA-QC') where resource_key = 't-on-crisis'));
  perform chk('A8 POSITIVE CONTROL — a US jurisdiction resolves the US rows',
              (select array_agg(resource_key order by resource_key) from app.safety_resources_in('US-NY'))
                = array['us-988', 'us-emergency']);
end $$;

-- ====================================================================== B. the date's place
do $$
declare v record; v_err text;
begin
  select * into v from ids;
  perform chk('B1 an open plan adds nothing',
              not exists (select 1 from app.safety_resources_for(v.a, v.plan) where scope = 'date'));

  -- Confirmed at the Toronto café: same as home, so no second list.
  update app.date_plans set selected_option_id = v.opt, confirmed_at = now() where id = v.plan;
  perform chk('B2 a date in the home jurisdiction adds no duplicate list',
              not exists (select 1 from app.safety_resources_for(v.a, v.plan) where scope = 'date'));

  -- Confirmed in New York: the US list is added, labelled as the date's.
  update app.date_plans set selected_option_id = v.us_opt where id = v.plan;
  perform chk('B3 a cross-border date adds THAT jurisdiction''s resources (M0 9.4)',
              (select array_agg(resource_key order by resource_key) from app.safety_resources_for(v.a, v.plan)
                where scope = 'date') = array['us-988', 'us-emergency']);
  perform chk('B4 and keeps home''s',
              exists (select 1 from app.safety_resources_for(v.a, v.plan) where scope = 'home'));
  perform chk('B5 the other participant sees the same date list',
              exists (select 1 from app.safety_resources_for(v.b, v.plan) where scope = 'date'));

  begin
    perform * from app.safety_resources_for(v.c, v.plan);
    v_err := 'none';
  exception when no_data_found then v_err := 'not found';
  end;
  perform chk('B6 a plan the caller is not in is "not found"', v_err = 'not found', v_err);

  update app.date_plans set cancelled_at = now() where id = v.plan;
  perform chk('B7 a cancelled plan adds nothing',
              not exists (select 1 from app.safety_resources_for(v.a, v.plan) where scope = 'date'));
end $$;

-- ====================================================================== C. versions
do $$
declare v record; v_err text;
begin
  select * into v from ids;
  begin
    update policy.safety_resources set phone = '000' where resource_key = 'ca-988';
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('C1 an edit is refused — append-only', v_err = 'refused', v_err);
  begin
    delete from policy.safety_resources where resource_key = 'ca-988';
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('C2 and so is a delete', v_err = 'refused', v_err);

  insert into policy.safety_resources (resource_key, version, jurisdiction_code, resource_type,
    name_en, phone, languages, source_url, source_checked_on, effective_from, review_due)
  values ('t-on-crisis', 2, 'CA-ON', 'crisis', 'Test Ontario line, renamed', '5550101', array['en'],
          'https://example.invalid/source', current_date, current_date, current_date + 30);
  perform chk('C3 the newest version is what resolves',
              (select version from app.safety_resources_for(v.a) where resource_key = 't-on-crisis') = 2);

  insert into policy.safety_resources (resource_key, version, jurisdiction_code, resource_type,
    name_en, phone, languages, source_url, source_checked_on, effective_from, review_due, state)
  values ('t-on-crisis', 3, 'CA-ON', 'crisis', 'Test Ontario line, renamed', '5550101', array['en'],
          'https://example.invalid/source', current_date, current_date, current_date + 30, 'inactive');
  perform chk('C4 a withdrawn (inactive) newest version resolves to nothing',
              not exists (select 1 from app.safety_resources_for(v.a) where resource_key = 't-on-crisis'));

  insert into policy.safety_resources (resource_key, version, jurisdiction_code, resource_type,
    name_en, phone, languages, source_url, source_checked_on, effective_from, review_due)
  values ('t-future', 1, 'CA', 'support', 'Not yet', '5550102', array['en'],
          'https://example.invalid/source', current_date, current_date + 10, current_date + 40);
  perform chk('C5 a version not yet effective resolves to nothing',
              not exists (select 1 from app.safety_resources_for(v.a) where resource_key = 't-future'));
end $$;

-- ====================================================================== D. provenance
do $$
declare v_err text;
begin
  perform chk('D1 every seeded row cites an official https source and when it was read',
              not exists (select 1 from policy.safety_resources
                           where resource_key in ('ca-emergency', 'us-emergency', 'ca-988', 'us-988')
                             and (source_url !~ '^https://' or source_checked_on is null)));
  perform chk('D2 and NONE is presented as verified',
              not exists (select 1 from policy.safety_resources where status = 'verified'));
  perform chk('D3 production designation is answered mechanically, and is false',
              policy.safety_resources_verified() = false);
  begin
    insert into policy.safety_resources (resource_key, version, jurisdiction_code, resource_type,
      name_en, phone, languages, source_url, source_checked_on, effective_from, review_due, status)
    values ('t-v', 1, 'CA', 'support', 'X', '5550103', array['en'],
            'https://example.invalid/s', current_date, current_date, current_date + 1, 'verified');
    v_err := 'none';
  exception when check_violation then v_err := 'refused';
  end;
  perform chk('D4 "verified" without a named person and date is refused', v_err = 'refused', v_err);
  begin
    insert into policy.safety_resources (resource_key, version, jurisdiction_code, resource_type,
      name_en, phone, languages, source_url, source_checked_on, effective_from, review_due)
    values ('t-x', 1, 'CA', 'support', 'X', 'tel:911', array['en'],
            'https://example.invalid/s', current_date, current_date, current_date + 1);
    v_err := 'none';
  exception when check_violation then v_err := 'refused';
  end;
  perform chk('D5 a number that is not digits is refused — a launcher can only dial', v_err = 'refused', v_err);
  begin
    insert into policy.safety_resources (resource_key, version, jurisdiction_code, resource_type,
      name_en, url, languages, source_url, source_checked_on, effective_from, review_due)
    values ('t-y', 1, 'CA', 'support', 'X', 'http://plain.invalid', array['en'],
            'https://example.invalid/s', current_date, current_date, current_date + 1);
    v_err := 'none';
  exception when check_violation then v_err := 'refused';
  end;
  perform chk('D6 a link that is not https is refused', v_err = 'refused', v_err);
  perform chk('D7 the Canadian 988 row has NO invented French name',
              (select name_fr from policy.safety_resources where resource_key = 'ca-988' and version = 1) is null);
end $$;

-- ====================================================================== E. not client surface
do $$
begin
  perform chk('E1 no client role reads the table',
              not has_table_privilege('authenticated', 'policy.safety_resources', 'select')
              and not has_table_privilege('anon', 'policy.safety_resources', 'select'));
  perform chk('E2 no client role calls the resolver',
              not has_function_privilege('authenticated', 'app.safety_resources_for(uuid, uuid)', 'execute')
              and not has_function_privilege('anon', 'app.safety_resources_for(uuid, uuid)', 'execute'));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '340_safety_resources: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '340_safety_resources FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: resolution — by the server, by jurisdiction, country plus province or state, the specific first, nothing of another country';
  raise notice 'PASS: the date''s place — a cross-border confirmed date adds that jurisdiction, for participants only, never a duplicate';
  raise notice 'PASS: versions — append-only, newest wins, inactive and future versions resolve to nothing';
  raise notice 'PASS: provenance — cited, unverified, production designation false, verified needs a named person, digits and https only';
  raise notice 'PASS: not client surface';
end $$;

rollback;
