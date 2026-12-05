-- 310_venues_booking.sql — M9-B. Venue discovery, and the booking claim the product must
-- never make.
--
-- TWO PROPERTIES THIS SUITE DEFENDS:
--
--   1. SEARCH TAKES AN AREA AND NEVER A LOCATION. There is no coordinate parameter, no
--      place to store a search, and ordering is alphabetical rather than by proximity to
--      anybody.
--   2. A CONFIRMED PLAN IS NOT A RESERVATION. `confirmed` booking state is unreachable
--      without a provider reference, and no client path can reach it at all.
--
-- Rules 7, 43, 54. FDD 5.12, FDD 7, M0 S5.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$ insert into t values (p_name, p_ok, p_detail) $$;

do $$
declare
  v_a uuid; v_b uuid; v_conv uuid; v_conn uuid; v_ver uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at,
                               published_by)
  values ('CA-ON', 910, now() - interval '1 day', now() - interval '1 day', 'vb-test')
  returning id into v_ver;

  v_a := gen_random_uuid();
  v_b := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state,
                         age_eligible_at, age_eligibility_policy_id,
                         age_eligibility_policy_version, declared_birth_date, timezone)
  values (v_a, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 910, '1996-01-01',
          'America/Toronto'),
         (v_b, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 910, '1995-05-05',
          'America/Toronto');

  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id)
  values (v_conv, v_a), (v_conv, v_b);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_a, v_b), greatest(v_a, v_b), v_conv)
  returning id into v_conn;

  create temporary table ids(a uuid, b uuid, conv uuid, conn uuid) on commit drop;
  insert into ids values (v_a, v_b, v_conv, v_conn);
end $$;

-- ====================================================================== A. areas
do $$
declare v record; v_count integer; v_first text;
begin
  select * into v from ids;

  select count(*) into v_count from app.list_search_areas(v.a);
  perform chk('A1 areas are listed', v_count > 0, v_count::text);

  -- THE SAME LIST FOR EVERYONE. Ordering by proximity would require knowing where
  -- somebody is, which is the thing this design does not do (rule 43).
  perform chk('A2 the list does not vary by who is asking',
              (select count(*) from app.list_search_areas(v.a))
                = (select count(*) from app.list_search_areas(v.b)));

  -- An area is a NAME and a jurisdiction. The table has no coordinate columns at all, and
  -- this asserts the absence rather than trusting it.
  perform chk('A3 an area carries NO coordinate of any kind',
              not exists (
                select 1 from information_schema.columns
                 where table_schema = 'app' and table_name = 'search_areas'
                   and column_name ~* '(lat|lon|lng|geom|geog|coord|point|cell|radius)'
              ));
  perform chk('A4 and neither does a venue',
              not exists (
                select 1 from information_schema.columns
                 where table_schema = 'app' and table_name = 'venues'
                   and column_name ~* '(lat|lon|lng|geom|geog|coord|point|cell|radius)'
              ));
end $$;

-- ====================================================================== B. search
do $$
declare
  v record; v_area uuid; v_count integer; v_bars integer; v_cafes integer;
begin
  select * into v from ids;
  select id into v_area from app.search_areas where name = 'Toronto — Downtown';

  select count(*) into v_count from app.search_venues(v.a, v_area, null);
  perform chk('B1 an area returns its venues', v_count > 0, v_count::text);

  -- THE CATEGORY FILTER IS DATA. `drinks` maps to bars, `coffee` to cafés, and the mapping
  -- is a table rather than a condition in code (rule 7).
  select count(*) into v_bars from app.search_venues(v.a, null, 'drinks');
  select count(*) into v_cafes from app.search_venues(v.a, null, 'coffee');
  perform chk('B2 drinks returns bars', v_bars > 0, v_bars::text);
  perform chk('B3 coffee returns cafes', v_cafes > 0, v_cafes::text);
  perform chk('B4 and they are different sets',
              not exists (
                select 1 from app.search_venues(v.a, null, 'drinks') d
                 join app.search_venues(v.a, null, 'coffee') c on c.venue_id = d.venue_id
              ));

  -- CUSTOM OFFERS EVERYTHING, because it is the type for the thing nobody listed.
  perform chk('B5 custom offers every category',
              (select count(*) from app.search_venues(v.a, null, 'custom'))
                >= greatest(v_bars, v_cafes));

  -- A venue carries the jurisdiction that will govern the gate, and its own currency.
  perform chk('B6 search results carry the venue jurisdiction',
              not exists (select 1 from app.search_venues(v.a, null, null)
                           where jurisdiction_code is null));
  perform chk('B7 and the venue currency',
              not exists (select 1 from app.search_venues(v.a, null, null)
                           where currency_code is null));

  -- NULL HOURS SURVIVE THE SEARCH. A venue that publishes none is a real case and the
  -- surface has to render it; a search that invented hours would hide that.
  perform chk('B8 a venue with no published hours is still returned',
              exists (select 1 from app.search_venues(v.a, null, null)
                       where opening_hours is null));

  -- A SEARCH WRITES NOTHING. There is no table to write to, which is the point.
  perform chk('B9 there is no table in which a search could be recorded',
              not exists (
                select 1 from information_schema.tables
                 where table_schema = 'app'
                   and table_name ~* '(search_quer|search_log|search_histor|venue_view)'
              ));
end $$;

-- ====================================================================== C. eligibility
do $$
declare v record; v_inert uuid; v_ver uuid;
begin
  select * into v from ids;
  v_inert := gen_random_uuid();
  insert into auth.users (id) values (v_inert);
  insert into app.users (id, jurisdiction_code, locale, declared_birth_date)
  values (v_inert, 'CA-ON', 'en-CA', '1990-01-01');

  -- AN INERT ACCOUNT CANNOT BROWSE VENUES EITHER. The list is harmless; the habit of
  -- checking is what keeps an inert account inert (rule 14).
  begin
    perform app.search_venues(v_inert, null, null);
    perform chk('C1 an inert account cannot search venues', false, 'it succeeded');
  exception when insufficient_privilege then
    perform chk('C1 an inert account cannot search venues', true);
  end;

  begin
    perform app.list_search_areas(v_inert);
    perform chk('C2 nor list areas', false, 'it succeeded');
  exception when insufficient_privilege then
    perform chk('C2 nor list areas', true);
  end;
end $$;

-- ====================================================================== D. booking is not the plan
do $$
declare
  v record; v_plan uuid; v_opt uuid; v_state app.booking_state; v_bid uuid;
  v_cafe uuid; v_confirmed uuid;
begin
  select * into v from ids;
  select id into v_cafe from app.venues where name = 'Dark Horse Espresso';
  select plan_id into v_plan from app.create_date_plan(v.a, v.conv);
  select option_id into v_opt
    from app.add_date_option(v.a, v_plan, v_cafe, 'coffee', now() + interval '3 days',
                             null, null);

  perform app.vote_date_option(v.a, v_opt);
  select confirmed_option_id into v_confirmed from app.vote_date_option(v.b, v_opt);
  perform chk('D1 the plan confirms', v_confirmed = v_opt);

  -- THE CLAIM THIS SUITE EXISTS FOR. A confirmed plan is two people agreeing. It is not a
  -- reservation, and the booking state says so.
  select state into v_state from app.booking_status(v.a, v_plan);
  perform chk('D2 a CONFIRMED PLAN has booking state `none`', v_state = 'none',
              coalesce(v_state::text, 'null'));

  -- `app.date_plans` has no booking column, so a query about the plan cannot accidentally
  -- answer about the booking.
  perform chk('D3 the plan table carries no booking column',
              not exists (
                select 1 from information_schema.columns
                 where table_schema = 'app' and table_name = 'date_plans'
                   and column_name ~* 'book'
              ));

  -- A handoff is the person leaving, not succeeding.
  select state, booking_id into v_state, v_bid
    from app.start_booking_handoff(v.a, v_plan, v_opt);
  perform chk('D4 a handoff records only that they left', v_state = 'handoff_started',
              coalesce(v_state::text, 'null'));

  select state into v_state from app.booking_status(v.a, v_plan);
  perform chk('D5 and the status still is not a reservation', v_state <> 'confirmed',
              coalesce(v_state::text, 'null'));

  -- IDEMPOTENT: tapping the link twice is one handoff.
  perform app.start_booking_handoff(v.b, v_plan, v_opt);
  perform chk('D6 a second handoff does not create a second booking',
              (select count(*) from app.date_bookings where plan_id = v_plan) = 1);
end $$;

-- ====================================================================== E. the confirmed claim
do $$
declare
  v record; v_plan uuid; v_bid uuid; v_state app.booking_state; v_has boolean; v_err text;
begin
  select * into v from ids;
  select id into v_plan from app.date_plans
   where conversation_id = v.conv and confirmed_at is not null limit 1;
  select id into v_bid from app.date_bookings where plan_id = v_plan;

  -- A CONFIRMATION WITHOUT EVIDENCE IS REFUSED, by the function and by the table.
  begin
    perform app.record_provider_booking(v_bid, 'some_provider', null, 'confirmed');
    perform chk('E1 a confirmation with no provider reference is refused', false,
                'it succeeded');
  exception when check_violation then
    perform chk('E1 a confirmation with no provider reference is refused', true);
  end;

  begin
    perform app.record_provider_booking(v_bid, 'some_provider', '   ', 'confirmed');
    perform chk('E2 and a blank one is refused too', false, 'it succeeded');
  exception when check_violation then
    perform chk('E2 and a blank one is refused too', true);
  end;

  -- EVEN DIRECTLY AGAINST THE TABLE. The constraint, not the function, is what makes the
  -- claim impossible to fake.
  begin
    update app.date_bookings set state = 'confirmed' where id = v_bid;
    perform chk('E3 the TABLE refuses a confirmed row with no reference', false,
                'it succeeded');
  exception when check_violation then
    perform chk('E3 the TABLE refuses a confirmed row with no reference', true);
  end;

  -- WITH a provider reference, it is allowed — this is the paired positive control, and
  -- without it the three refusals above would be satisfied by a state nothing can reach.
  perform app.record_provider_booking(v_bid, 'a_provider', 'RES-12345', 'confirmed');
  select state, has_provider_reference into v_state, v_has
    from app.booking_status(v.a, v_plan);
  perform chk('E4 a provider reference makes `confirmed` reachable', v_state = 'confirmed',
              coalesce(v_state::text, 'null'));
  perform chk('E5 and the client is told THAT one exists', v_has);

  -- THE REFERENCE ITSELF IS NOT DISCLOSED. It identifies a reservation in somebody's name
  -- at a third party; the client needs to know a booking is real, not what it is called.
  -- ASSERTED ON THE FUNCTION'S RESULT SIGNATURE, which is the thing that reaches a
  -- client. An earlier version of this check searched the function BODY for a substring
  -- and tripped over its own trap: `provider_ref` is a substring of
  -- `has_provider_reference`, so a naive LIKE matches the very column that proves the
  -- point. The signature names the columns exactly.
  perform chk('E6 but never the reference itself',
              (select pg_get_function_result(p.oid)
                 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                where n.nspname = 'app' and p.proname = 'booking_status')
                not like '%provider_ref text%');
  perform chk('E6b and the boolean is what is returned instead',
              (select pg_get_function_result(p.oid)
                 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                where n.nspname = 'app' and p.proname = 'booking_status')
                like '%has_provider_reference boolean%');

  -- A CONFIRMED BOOKING IS NOT UNDONE by somebody tapping the link again.
  perform app.start_booking_handoff(v.a, v_plan,
    (select option_id from app.date_bookings where id = v_bid));
  select state into v_state from app.booking_status(v.a, v_plan);
  perform chk('E7 and a later handoff does not downgrade it', v_state = 'confirmed',
              coalesce(v_state::text, 'null'));
end $$;

-- ====================================================================== F. links
do $$
declare v record; v_count integer;
begin
  select * into v from ids;

  -- EVERY STORED LINK IS https. The constraint is on the table, so a venue row carrying a
  -- `javascript:` or `http:` target cannot exist to be launched.
  perform chk('F1 stored links are https by constraint',
              not exists (
                select 1 from app.venues
                 where (website_url is not null and website_url not like 'https://%')
                    or (booking_url is not null and booking_url not like 'https://%')
              ));

  begin
    insert into app.venues (name, jurisdiction_code, currency_code, address_line,
                            website_url)
    values ('Hostile', 'CA-ON', 'CAD', '1 Bad St', 'javascript:alert(1)');
    perform chk('F2 a non-https link cannot be stored', false, 'it succeeded');
  exception when check_violation then
    perform chk('F2 a non-https link cannot be stored', true);
  end;

  -- A venue with no links at all is normal, and the surface must cope.
  perform chk('F3 a venue may have no links',
              exists (select 1 from app.venues
                       where website_url is null and booking_url is null));
end $$;

-- ====================================================================== G. the gate still holds
do $$
declare
  v record; v_plan uuid; v_bar uuid; v_involved boolean; v_source text; v_elig boolean;
begin
  select * into v from ids;
  select id into v_bar from app.venues where name = 'Bar Raval';
  select plan_id into v_plan from app.create_date_plan(v.a, v.conv);

  -- M9-A's NARROWING SURVIVES M9-B. Both these users are of age, so eligibility is not
  -- the question — the question is whether a coffee at a licensed venue got classified as
  -- an alcohol option because the venue serves alcohol. It must not (rule 81).
  select alcohol_involved, alcohol_source::text, eligible
    into v_involved, v_source, v_elig
    from app.add_date_option(v.a, v_plan, v_bar, 'coffee', now() + interval '4 days',
                             null, null);
  perform chk('G1 a coffee at a licensed venue is NOT an alcohol option', not v_involved,
              coalesce(v_source, 'null'));
  perform chk('G2 and it is eligible', v_elig);

  -- And a custom option there still cannot be talked down.
  select alcohol_involved, alcohol_source::text into v_involved, v_source
    from app.add_date_option(v.a, v_plan, v_bar, 'custom', now() + interval '5 days',
                             'just a chat', false);
  perform chk('G3 a custom option at the same venue IS restricted', v_involved);
  perform chk('G4 and the venue is named as the deciding input', v_source = 'venue',
              coalesce(v_source, 'null'));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail
  from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '310_venues_booking: % checks, % failures',
    (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '310_venues_booking FAILED (% of %)', v_failed,
      (select count(*) from t);
  end if;

  raise notice 'PASS: areas — listed identically for everyone, and neither an area nor a venue carries a coordinate column of any kind';
  raise notice 'PASS: search — an area returns its venues, the category mapping is data rather than a condition, custom offers everything, jurisdiction and currency travel with every result, a venue with no published hours survives, and there is no table in which a search could be recorded';
  raise notice 'PASS: eligibility — an inert account can neither search venues nor list areas';
  raise notice 'PASS: booking is not the plan — a CONFIRMED plan reads booking state `none`, the plan table carries no booking column, a handoff records only that somebody left, and a second handoff does not create a second booking';
  raise notice 'PASS: the confirmed claim — a confirmation with no provider reference is refused by the function, by a blank reference, and by the TABLE itself; a real reference makes it reachable; the client learns THAT one exists and never what it is; and a later handoff does not downgrade it';
  raise notice 'PASS: links — stored links are https by constraint, a hostile scheme cannot be stored, and a venue may have none';
  raise notice 'PASS: the M9-A gate survives M9-B — a coffee at a licensed venue is still not an alcohol option, and a custom option there still cannot be talked down';
end $$;

rollback;
