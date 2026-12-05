-- 320_provider_venues.sql — M9-B / M9-B.1. Google Places as a venue SOURCE, never as our
-- venue database, and never as our authority on jurisdiction.
--
-- FIVE PROPERTIES THIS SUITE DEFENDS:
--
--   1. A PROVIDER ROW HOLDS A PLACE ID, A TWINNIN AREA AND TWINNIN'S DETERMINATIONS ONLY.
--      Every display field is refused by the TABLE, proven reachable by a row that passes.
--   2. THE AREA DECIDES THE JURISDICTION AND CURRENCY. Google's address can REFUSE a
--      selection; it can never set or override a jurisdiction (M9-B.1).
--   3. GOOGLE'S TYPES ARE TRANSIENT. They decide the venue override for one evaluation and
--      are never stored — not raw, and not as a venue-level classification. A deferred
--      guard refuses to commit one.
--   4. THE MULTI-TYPE RULE HOLDS: a venue Google lists first as a restaurant and ALSO as a
--      bar cannot be talked down by a "no alcohol" declaration (0068) — at proposal AND at
--      confirmation, where the venue row no longer remembers why (0069).
--   5. NOTHING IS A SEARCH LOG, AND NO COORDINATE EXISTS.
--
-- Rules 7, 43, 45, 54, 81. FDD 5.12 / A5 / E2.
--
-- NOTE ON THE DEFERRED GUARD: this suite rolls back, so a commit-time check never fires on
-- its own. `set constraints ... immediate` runs it at the point of the assertion instead.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$ insert into t values (p_name, p_ok, p_detail) $$;

do $$
declare
  v_a uuid; v_b uuid; v_inert uuid; v_conv uuid; v_conn uuid; v_ver uuid; v_plan uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at,
                               published_by)
  values ('CA-ON', 920, now() - interval '1 day', now() - interval '1 day', 'pv-test')
  returning id into v_ver;

  v_a := gen_random_uuid();
  v_b := gen_random_uuid();
  v_inert := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b), (v_inert);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state,
                         age_eligible_at, age_eligibility_policy_id,
                         age_eligibility_policy_version, declared_birth_date, timezone)
  values (v_a, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 920, '1996-01-01',
          'America/Toronto'),
         (v_b, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 920, '1995-05-05',
          'America/Toronto');
  insert into app.users (id, jurisdiction_code, locale, declared_birth_date, timezone)
  values (v_inert, 'CA-ON', 'en-CA', '1990-01-01', 'America/Toronto');

  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id)
  values (v_conv, v_a), (v_conv, v_b);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_a, v_b), greatest(v_a, v_b), v_conv)
  returning id into v_conn;

  select plan_id into v_plan from app.create_date_plan(v_a, v_conv);

  create temporary table ids(a uuid, b uuid, inert uuid, conv uuid, conn uuid, plan uuid)
    on commit drop;
  insert into ids values (v_a, v_b, v_inert, v_conv, v_conn, v_plan);
end $$;

-- A proposal of a Google venue, the way dates-option makes one.
create or replace function pg_temp.prov(
  p_actor uuid, p_area text, p_ref text, p_google_jur text, p_types text[],
  p_type text, p_days int, p_declared boolean default null
) returns table (option_id uuid, eligible boolean, reason text, minimum_age smallint,
                 requires_cross_border boolean, alcohol_involved boolean,
                 alcohol_source app.alcohol_source)
language sql as $$
  select * from app.add_provider_date_option(
    p_actor, (select plan from ids),
    (select id from app.search_areas where name = p_area),
    'google_places', p_ref, p_google_jur, p_types, p_type,
    now() + make_interval(days => p_days), null, p_declared)
$$;

-- ====================================================================== A. the storage rule
do $$
declare v record; v_id uuid; v_refused boolean;
begin
  select * into v from ids;

  -- THE POSITIVE CONTROL FIRST: a proposal of a Google venue creates a row holding a
  -- reference, an area and our own determinations — so every refusal below is a refusal
  -- of the FIELD, not of an insert that fails for some unrelated reason.
  perform pg_temp.prov(v.a, 'Toronto — Downtown', 'ChIJ-test-control', 'CA-ON',
                       array['cafe'], 'coffee', 3);
  select id into v_id from app.venues where provider_ref = 'ChIJ-test-control';
  perform chk('A1 a reference-only provider row is created', v_id is not null);

  begin
    update app.venues set name = 'A Cafe' where id = v_id;
    v_refused := false;
  exception when check_violation then v_refused := true;
  end;
  perform chk('A2 a provider row refuses a NAME', v_refused);

  begin
    update app.venues set address_line = '1 Street' where id = v_id;
    v_refused := false;
  exception when check_violation then v_refused := true;
  end;
  perform chk('A3 refuses an ADDRESS', v_refused);

  begin
    update app.venues set opening_hours = 'Mon-Sun' where id = v_id;
    v_refused := false;
  exception when check_violation then v_refused := true;
  end;
  perform chk('A4 refuses HOURS', v_refused);

  begin
    update app.venues set website_url = 'https://cafe.example' where id = v_id;
    v_refused := false;
  exception when check_violation then v_refused := true;
  end;
  perform chk('A5 refuses a WEBSITE', v_refused);

  begin
    update app.venues set price_band = 2 where id = v_id;
    v_refused := false;
  exception when check_violation then v_refused := true;
  end;
  perform chk('A6 refuses a PRICE level', v_refused);

  -- Google's Place Photos page: "You cannot cache a photo name."
  begin
    update app.venues set photo_ref = 'places/x/photos/y' where id = v_id;
    v_refused := false;
  exception when check_violation then v_refused := true;
  end;
  perform chk('A7 refuses a PHOTO NAME', v_refused);

  begin
    update app.venues set provider_ref = null where id = v_id;
    v_refused := false;
  exception when check_violation then v_refused := true;
  end;
  perform chk('A8 a provider row cannot lose its place ID', v_refused);

  begin
    update app.venues set area_id = null where id = v_id;
    v_refused := false;
  exception when check_violation then v_refused := true;
  end;
  perform chk('A9 nor its Twinnin area', v_refused);

  begin
    insert into app.venues (jurisdiction_code, currency_code) values ('CA-ON', 'CAD');
    v_refused := false;
  exception when check_violation then v_refused := true;
  end;
  perform chk('A10 a fixture row without a name is refused', v_refused);

  begin
    insert into app.venues (source, provider_ref, jurisdiction_code, currency_code)
    values ('some_other_provider', 'x', 'CA-ON', 'CAD');
    v_refused := false;
  exception when check_violation then v_refused := true;
  end;
  perform chk('A11 an unapproved source is refused', v_refused);

  perform chk('A12 venues still carry NO coordinate column',
              not exists (
                select 1 from information_schema.columns
                 where table_schema = 'app' and table_name = 'venues'
                   and column_name ~* '(lat|lon|lng|geom|geog|coord|point|cell|radius)'
              ));
  -- NO COLUMN COULD HOLD GOOGLE'S TYPES, raw or otherwise.
  perform chk('A13 venues carry NO provider-type column',
              not exists (
                select 1 from information_schema.columns
                 where table_schema = 'app' and table_name = 'venues'
                   and column_name ~* '(primary_type|provider_type|place_type|types)'
              ));
end $$;

-- ====================================================================== B. Twinnin owns the facts
do $$
declare v record; v_row app.venues; v_refused text; v_again uuid; v_first uuid;
begin
  select * into v from ids;

  perform pg_temp.prov(v.a, 'New York — Manhattan', 'ChIJ-test-ny', 'US-NY', array['bar'],
                       'dinner', 4);
  select * into v_row from app.venues where provider_ref = 'ChIJ-test-ny';
  perform chk('B1 a Manhattan venue is US-NY — from the AREA', v_row.jurisdiction_code = 'US-NY');
  perform chk('B2 and prices in USD — from OUR policy', v_row.currency_code = 'USD',
              v_row.currency_code);
  perform chk('B3 the area it was chosen in is recorded',
              v_row.area_id = (select id from app.search_areas where name = 'New York — Manhattan'));
  perform chk('B4 the place-ID check date is recorded', v_row.ref_checked_at is not null);

  perform pg_temp.prov(v.a, 'Montréal — Plateau', 'ChIJ-test-mtl', 'CA-QC', array['cafe'],
                       'coffee', 4);
  perform chk('B5 a Plateau venue is CA-QC / CAD',
              exists (select 1 from app.venues where provider_ref = 'ChIJ-test-mtl'
                         and jurisdiction_code = 'CA-QC' and currency_code = 'CAD'));

  -- GOOGLE CANNOT OVERRIDE. The attack: a New York bar's place ID submitted with a Toronto
  -- area, to take Ontario's 19 instead of New York's 21. Google's address says US-NY;
  -- the area says CA-ON; the proposal is REFUSED — not re-labelled either way.
  begin
    perform pg_temp.prov(v.a, 'Toronto — Downtown', 'ChIJ-test-ny-as-toronto', 'US-NY',
                         array['bar'], 'drinks', 5);
    v_refused := 'accepted';
  exception when invalid_parameter_value then v_refused := sqlerrm;
  end;
  perform chk('B6 a place outside the chosen area is refused, never relabelled',
              v_refused = 'venue_outside_area', v_refused);
  perform chk('B7 and nothing was stored for it',
              not exists (select 1 from app.venues where provider_ref = 'ChIJ-test-ny-as-toronto'));

  begin
    perform pg_temp.prov(v.a, 'Toronto — Downtown', 'ChIJ-test-unplaced', null,
                         array['bar'], 'drinks', 5);
    v_refused := 'accepted';
  exception when invalid_parameter_value then v_refused := sqlerrm;
  end;
  perform chk('B8 a place Google cannot locate is refused', v_refused = 'venue_outside_area',
              v_refused);

  -- THE SAME PLACE, SELECTED AGAIN, IS ONE ROW — and keeps Twinnin's jurisdiction.
  select id into v_first from app.venues where provider_ref = 'ChIJ-test-ny';
  perform pg_temp.prov(v.b, 'New York — Manhattan', 'ChIJ-test-ny', 'US-NY', array['bar'],
                       'dinner', 6);
  select id into v_again from app.venues where provider_ref = 'ChIJ-test-ny';
  perform chk('B9 the same place ID is the same venue row', v_again = v_first);

  begin
    perform pg_temp.prov(v.a, 'Toronto — Downtown', '  ', 'CA-ON', array['bar'], 'drinks', 5);
    v_refused := 'accepted';
  exception when invalid_parameter_value then v_refused := sqlerrm;
  end;
  perform chk('B10 a blank place ID is refused', v_refused = 'provider_ref_required', v_refused);

  begin
    perform app.add_provider_date_option(v.a, v.plan, gen_random_uuid(), 'google_places',
              'ChIJ-x', 'CA-ON', array['bar'], 'drinks', now() + interval '5 days');
    v_refused := 'accepted';
  exception when invalid_parameter_value then v_refused := sqlerrm;
  end;
  perform chk('B11 an unknown area is refused', v_refused = 'area_unknown', v_refused);

  begin
    perform app.add_provider_date_option(v.inert, v.plan,
              (select id from app.search_areas where name = 'Toronto — Downtown'),
              'google_places', 'ChIJ-x', 'CA-ON', array['bar'], 'drinks',
              now() + interval '5 days');
    v_refused := 'accepted';
  exception when insufficient_privilege then v_refused := 'refused';
  end;
  perform chk('B12 an inert account cannot propose a Google venue', v_refused = 'refused');

  perform chk('B13 no client role can execute it',
              not has_function_privilege('authenticated',
                'app.add_provider_date_option(uuid, uuid, uuid, text, text, text, text[], text, timestamptz, text, boolean)',
                'execute'));
  perform chk('B14 the type-persisting function is gone',
              not exists (select 1 from pg_proc where proname = 'record_provider_venue'));
end $$;

-- ====================================================================== C. types are transient
do $$
declare v record; r record; v_svc app.venue_alcohol; v_refused boolean; v_confirmed uuid;
        v_opt uuid;
begin
  select * into v from ids;

  -- THE HARRIET'S ROOFTOP CASE: primary type `restaurant`, and ALSO a bar.
  select * into r from pg_temp.prov(v.a, 'Toronto — Downtown', 'ChIJ-test-rooftop', 'CA-ON',
                            array['restaurant', 'cocktail_bar', 'lounge_bar', 'night_club', 'bar', 'food'],
                            'custom', 7, false);
  v_opt := r.option_id;
  perform chk('C1 a custom option declared "no alcohol" at a multi-typed bar IS restricted',
              r.alcohol_involved, coalesce(r.alcohol_source::text, 'null'));
  perform chk('C2 and the venue is named as the deciding input', r.alcohol_source = 'venue');

  -- ... AND THE TYPES ARE GONE. The venue row does not remember that it is a bar.
  select alcohol_service into v_svc from app.venues where provider_ref = 'ChIJ-test-rooftop';
  perform chk('C3 the venue row keeps NO type-derived classification', v_svc = 'unknown',
              v_svc::text);
  set constraints app.venues_provider_classification_transient immediate;
  perform chk('C4 and the commit-time guard is satisfied', true);
  set constraints app.venues_provider_classification_transient deferred;

  -- THE GUARD IS REAL: a Google row that keeps `serves` cannot commit.
  begin
    update app.venues set alcohol_service = 'serves' where provider_ref = 'ChIJ-test-rooftop';
    set constraints app.venues_provider_classification_transient immediate;
    v_refused := false;
  exception when check_violation then v_refused := true;
  end;
  set constraints app.venues_provider_classification_transient deferred;
  perform chk('C5 a Google row persisting a classification is refused at commit', v_refused);

  -- THE NARROWING SURVIVES (rule 81): dinner at the same bar is a dinner.
  select * into r from pg_temp.prov(v.a, 'Toronto — Downtown', 'ChIJ-test-rooftop', 'CA-ON',
                            array['restaurant', 'bar'], 'dinner', 8);
  perform chk('C6 dinner at the multi-typed bar is NOT an alcohol option', not r.alcohol_involved);

  select * into r from pg_temp.prov(v.a, 'Toronto — Downtown', 'ChIJ-test-cafe', 'CA-ON',
                            array['cafe', 'food'], 'custom', 9, false);
  perform chk('C7 a custom option declared "no alcohol" at a plain cafe is NOT restricted',
              not r.alcohol_involved);

  -- CONFIRMATION CANNOT LOWER IT. Both vote for the custom-at-the-bar option; the venue
  -- row is `unknown` now, and the option must still confirm as RESTRICTED.
  perform app.vote_date_option(v.a, v_opt);
  select confirmed_option_id into v_confirmed from app.vote_date_option(v.b, v_opt);
  perform chk('C8 the option confirms (both are of age in Ontario)', v_confirmed = v_opt,
              coalesce(v_confirmed::text, 'null'));
  perform chk('C9 and confirms STILL RESTRICTED, sourced to the venue',
              exists (select 1 from app.date_plan_options
                       where id = v_opt and alcohol_involved and alcohol_source = 'venue'));
end $$;

-- ====================================================================== D. render-time lookup
do $$
declare v record; v_opt uuid; v_src text; v_ref text; v_cur text; v_refused boolean;
begin
  select * into v from ids;
  select o.id into v_opt from app.date_plan_options o
    join app.venues vv on vv.id = o.venue_id
   where vv.provider_ref = 'ChIJ-test-mtl' limit 1;

  select source, provider_ref, currency_code into v_src, v_ref, v_cur
    from app.option_venue_ref(v.b, v_opt);
  perform chk('D1 a participant resolves the option''s place ID',
              v_src = 'google_places' and v_ref = 'ChIJ-test-mtl', coalesce(v_ref, 'null'));
  perform chk('D2 with the venue currency from our policy', v_cur = 'CAD');

  begin
    perform app.option_venue_ref(v.inert, v_opt);
    v_refused := false;
  exception when insufficient_privilege then v_refused := true;
  end;
  perform chk('D3 a non-participant is refused', v_refused);

  perform chk('D4 an option at a Google venue stores no venue name',
              not exists (select 1 from app.date_plan_options o
                           join app.venues vv on vv.id = o.venue_id
                          where vv.source = 'google_places' and o.venue_name is not null));
end $$;

-- ====================================================================== E. what is sent
do $$
declare v record; v_area uuid; v_q text; v_type text; v_term text; v_count integer;
        v_refused boolean;
begin
  select * into v from ids;
  select id into v_area from app.search_areas where name = 'Toronto — Downtown';

  select provider_query, included_type, query_term into v_q, v_type, v_term
    from app.provider_search_context(v.a, v_area, 'bar', 'google_places');
  perform chk('E1 the provider receives an area NAME', v_q = 'Downtown Toronto, ON', v_q);
  perform chk('E2 and a category as data', v_type = 'bar' and v_term = 'bars');
  perform chk('E3 every area has a provider query',
              not exists (select 1 from app.search_areas where provider_query is null));
  select count(*) into v_count from app.venue_category_provider
   where provider = 'google_places';
  perform chk('E4 all six categories map to the provider', v_count = 6, v_count::text);

  begin
    perform app.provider_search_context(v.inert, v_area, 'bar', 'google_places');
    v_refused := false;
  exception when insufficient_privilege then v_refused := true;
  end;
  perform chk('E5 an inert account cannot search the provider', v_refused);

  perform chk('E6 there is no table a search could be recorded in',
              not exists (select 1 from information_schema.tables
                           where table_schema in ('app', 'policy')
                             and table_name ~* '(search_(log|history|quer)|venue_view)'));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail
  from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '320_provider_venues: % checks, % failures',
    (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '320_provider_venues FAILED (% of %)', v_failed,
      (select count(*) from t);
  end if;

  raise notice 'PASS: storage — a Google row holds a place ID, a Twinnin area and our determinations; the TABLE refuses a name, address, hours, website, price level, photo name, a lost place ID or a lost area; no coordinate column and no provider-type column exist';
  raise notice 'PASS: Twinnin owns the facts — the AREA sets jurisdiction and OUR policy sets currency; a place outside the chosen area (the NY-bar-as-Toronto attack) or one Google cannot locate is REFUSED, never relabelled, and nothing is stored; the same place is one row; inert accounts and client roles cannot propose; the type-persisting function is gone';
  raise notice 'PASS: types are transient — the multi-typed bar restricts a "no alcohol" custom option, the venue row keeps no classification, the commit-time guard refuses one that does, dinner there and a custom at a plain cafe stay unrestricted, and CONFIRMATION keeps the restriction although the venue row no longer remembers why';
  raise notice 'PASS: render-time lookup — a participant resolves an option''s place ID and our currency, a stranger is refused, and no option stores a venue name';
  raise notice 'PASS: what is sent — an area NAME and a category mapping as data, every area and category mapped, an inert account cannot search, and nowhere to record a search';
end $$;

rollback;
