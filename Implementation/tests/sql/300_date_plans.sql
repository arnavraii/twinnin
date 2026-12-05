-- 300_date_plans.sql — M9-A. The date-plan state machine, its gating and its refusals.
--
-- WHAT THIS SUITE IS FOR. Confirmation is the one place in date planning where the product
-- asserts something legally and socially consequential: that two people agreed, and that
-- the thing they agreed to is lawful for both of them. Every section below is an attempt to
-- make it assert that wrongly.
--
-- Rules 6, 7, 16, 17, 33, 45, 78. FDD 5.12 / A5 / B4.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$ insert into t values (p_name, p_ok, p_detail) $$;

-- ------------------------------------------------------------------ fixtures
-- Two connected, interaction-eligible users with a persistent conversation, built the way
-- every other suite builds one.
do $$
declare
  v_a uuid; v_b uuid; v_conv uuid; v_conn uuid; v_ver uuid;
begin
  -- AN ELIGIBLE USER MUST NAME THE POLICY THAT MADE THEM ELIGIBLE (rule 45), and the
  -- table refuses a row that cannot. The fixture satisfies the rule rather than working
  -- around it.
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at,
                               published_by)
  values ('CA-ON', 900, now() - interval '1 day', now() - interval '1 day', 'dp-test')
  returning id into v_ver;
  v_a := gen_random_uuid();
  -- DELIBERATELY 18: old enough for Twinnin and for Alberta, too young for Ontario and for
  -- New York. That single fact drives every gating assertion below.
  v_b := gen_random_uuid();
  -- `app.users.id` references `auth.users`: identity lives in the auth service and the
  -- domain row hangs off it. The fixture creates both, in that order.
  insert into auth.users (id) values (v_a), (v_b);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state,
                         age_eligible_at, age_eligibility_policy_id,
                         age_eligibility_policy_version, declared_birth_date, timezone)
  values (v_a, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 900, '1996-01-01',
          'America/Toronto'),
         (v_b, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 900,
          (current_date - interval '18 years 2 months')::date, 'America/Toronto');

  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id)
  values (v_conv, v_a), (v_conv, v_b);

  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_a, v_b), greatest(v_a, v_b), v_conv)
  returning id into v_conn;

  create temporary table ids(a uuid, b uuid, conv uuid, conn uuid) on commit drop;
  insert into ids values (v_a, v_b, v_conv, v_conn);
end $$;

-- ====================================================================== A. creation
do $$
declare v record; v_plan uuid; v_again uuid; v_created boolean;
begin
  select * into v from ids;

  select plan_id, created into v_plan, v_created
    from app.create_date_plan(v.a, v.conv);
  perform chk('A1 a participant can create a plan', v_plan is not null);
  perform chk('A2 and it is reported as newly created', v_created);

  -- IDEMPOTENT BY DESIGN. A second tap is not a second date.
  select plan_id, created into v_again, v_created
    from app.create_date_plan(v.b, v.conv);
  perform chk('A3 the other participant gets the SAME open plan', v_again = v_plan,
              coalesce(v_again::text, 'null'));
  perform chk('A4 and it is not reported as newly created', not v_created);
end $$;

-- ====================================================================== B. outsiders
do $$
declare v record; v_plan uuid; v_stranger uuid; v_err text;
begin
  select * into v from ids;
  v_stranger := gen_random_uuid();
  insert into auth.users (id) values (v_stranger);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state,
                         age_eligible_at, age_eligibility_policy_id,
                         age_eligibility_policy_version, declared_birth_date)
  select v_stranger, 'CA-ON', 'en-CA', 'eligible', now(), p.id, p.version, '1990-01-01'
    from policy.versions p where p.jurisdiction_code = 'CA-ON' and p.version = 900;

  begin
    perform app.create_date_plan(v_stranger, v.conv);
    perform chk('B1 an unrelated user cannot create a plan', false, 'it succeeded');
  exception when insufficient_privilege then
    perform chk('B1 an unrelated user cannot create a plan', true);
  end;

  select id into v_plan from app.date_plans where conversation_id = v.conv limit 1;
  begin
    perform app.date_plan_view(v_stranger, v_plan);
    perform chk('B2 an unrelated user cannot read a plan', false, 'it succeeded');
  exception when insufficient_privilege then
    perform chk('B2 an unrelated user cannot read a plan', true);
  end;
end $$;

-- ====================================================================== C. options
do $$
declare
  v record; v_plan uuid; v_coffee uuid; v_elig boolean; v_reason text;
  v_cafe uuid; v_count integer;
begin
  select * into v from ids;
  select id into v_plan from app.date_plans where conversation_id = v.conv limit 1;
  select id into v_cafe from app.venues where name = 'Dark Horse Espresso';

  select option_id, eligible, reason into v_coffee, v_elig, v_reason
    from app.add_date_option(v.a, v_plan, v_cafe, 'coffee',
                             now() + interval '3 days', 'quiet enough to talk');
  perform chk('C1 an option can be proposed', v_coffee is not null);
  perform chk('C2 a non-alcohol option is eligible', v_elig, v_reason);

  -- Either participant may add an option at any time before confirmation (FDD B4).
  select count(*) into v_count from app.date_plan_options where plan_id = v_plan;
  perform app.add_date_option(v.b, v_plan, v_cafe, 'dinner', now() + interval '4 days');
  perform chk('C3 the OTHER participant may add an option too',
              (select count(*) from app.date_plan_options where plan_id = v_plan) = v_count + 1);

  -- A date in the past is refused: it is not a plan, it is a typo.
  begin
    perform app.add_date_option(v.a, v_plan, v_cafe, 'coffee', now() - interval '1 day');
    perform chk('C4 an option in the past is refused', false, 'it succeeded');
  exception when invalid_parameter_value then
    perform chk('C4 an option in the past is refused', true);
  end;

  begin
    perform app.add_date_option(v.a, v_plan, v_cafe, 'brunch', now() + interval '2 days');
    perform chk('C5 an unknown date type is refused', false, 'it succeeded');
  exception when invalid_parameter_value then
    perform chk('C5 an unknown date type is refused', true);
  end;
end $$;

-- ====================================================================== D. one-sided votes
do $$
declare v record; v_plan uuid; v_opt uuid; v_confirmed uuid;
begin
  select * into v from ids;
  select id into v_plan from app.date_plans where conversation_id = v.conv limit 1;
  select id into v_opt from app.date_plan_options
   where plan_id = v_plan and date_type = 'coffee' limit 1;

  select confirmed_option_id into v_confirmed from app.vote_date_option(v.a, v_opt);
  perform chk('D1 one vote does NOT confirm', v_confirmed is null,
              coalesce(v_confirmed::text, 'null'));
  perform chk('D2 and the plan is still open',
              (select confirmed_at is null from app.date_plans where id = v_plan));

  -- IDEMPOTENT. A retried vote is the same vote.
  select confirmed_option_id into v_confirmed from app.vote_date_option(v.a, v_opt);
  perform chk('D3 the same vote again is idempotent, not a second vote',
              (select count(*) from app.date_plan_option_votes
                where option_id = v_opt and user_id = v.a) = 1);

  -- THE SAME PERSON VOTING TWICE IS NOT MUTUAL. The arithmetic counts distinct users, and
  -- this is the assertion that proves it rather than assuming it.
  perform chk('D4 one user cannot manufacture agreement alone', v_confirmed is null);
end $$;

-- ====================================================================== E. mutual votes
do $$
declare v record; v_plan uuid; v_opt uuid; v_confirmed uuid;
begin
  select * into v from ids;
  select id into v_plan from app.date_plans where conversation_id = v.conv limit 1;
  select id into v_opt from app.date_plan_options
   where plan_id = v_plan and date_type = 'coffee' limit 1;

  select confirmed_option_id into v_confirmed from app.vote_date_option(v.b, v_opt);
  perform chk('E1 mutual votes confirm, server-side', v_confirmed = v_opt,
              coalesce(v_confirmed::text, 'null'));
  perform chk('E2 and the plan records the selected option',
              (select selected_option_id = v_opt and confirmed_at is not null
                 from app.date_plans where id = v_plan));

  -- Confirmation is idempotent: a retry returns the same option, not a second confirmation.
  perform chk('E3 confirming again returns the same option',
              app.try_confirm_date_plan(v_plan) = v_opt);

  -- A confirmed plan does not unwind by withdrawing a vote.
  begin
    perform app.unvote_date_option(v.a, v_opt);
    perform chk('E4 a vote cannot be withdrawn from a confirmed plan', false, 'it succeeded');
  exception when invalid_parameter_value then
    perform chk('E4 a vote cannot be withdrawn from a confirmed plan', true);
  end;
end $$;

-- ====================================================================== F. drinking age
--
-- THE SECTION THIS SUITE EXISTS FOR. User B is 18: legal in Alberta, not in Ontario, not in
-- New York. The same request therefore has three different lawful answers depending only on
-- where the venue is — which is exactly why this is policy data and not a constant.
do $$
declare
  v record; v_plan uuid; v_opt uuid; v_elig boolean; v_reason text; v_min smallint;
  v_ab uuid; v_on uuid; v_ny uuid; v_confirmed uuid;
begin
  select * into v from ids;
  select id into v_ab from app.venues where name = 'The Gaslamp';
  select id into v_on from app.venues where name = 'Bar Raval';
  select id into v_ny from app.venues where name = 'Please Don''t Tell';

  select plan_id into v_plan from app.create_date_plan(v.a, v.conv);

  -- CA-AB, minimum 18 — the 18-year-old qualifies.
  select eligible, reason, minimum_age into v_elig, v_reason, v_min
    from app.add_date_option(v.a, v_plan, v_ab, 'drinks', now() + interval '5 days');
  perform chk('F1 drinks in an 18 province are eligible for an 18-year-old', v_elig, v_reason);
  perform chk('F2 and the applied minimum age is recorded as 18', v_min = 18,
              coalesce(v_min::text, 'null'));

  -- CA-ON, minimum 19 — the SAME pair, refused.
  select option_id, eligible, reason, minimum_age into v_opt, v_elig, v_reason, v_min
    from app.add_date_option(v.a, v_plan, v_on, 'drinks', now() + interval '5 days');
  perform chk('F3 the same pair is NOT eligible for drinks in a 19 province',
              not v_elig, v_reason);
  perform chk('F4 the reason is the rule, not the person', v_reason = 'under_minimum_age',
              v_reason);
  perform chk('F5 and the minimum age applied is 19', v_min = 19, coalesce(v_min::text,'null'));

  -- AN INELIGIBLE OPTION CANNOT CONFIRM, however many people vote for it. This is the
  -- assertion that matters: the gate is not advisory.
  perform app.vote_date_option(v.a, v_opt);
  select confirmed_option_id into v_confirmed from app.vote_date_option(v.b, v_opt);
  perform chk('F6 an INELIGIBLE option cannot confirm even with both votes',
              v_confirmed is null or v_confirmed <> v_opt,
              coalesce(v_confirmed::text, 'null'));
  perform chk('F7 and the plan stays open',
              (select confirmed_at is null from app.date_plans where id = v_plan));

  -- US-NY, minimum 21.
  select eligible, minimum_age into v_elig, v_min
    from app.add_date_option(v.a, v_plan, v_ny, 'drinks', now() + interval '6 days');
  perform chk('F8 a 21 state refuses an 18-year-old', not v_elig);
  perform chk('F9 and the minimum age applied is 21', v_min = 21, coalesce(v_min::text,'null'));

  -- THE GATE IS ABOUT THE VENUE, NOT THE TYPE. A coffee at the same New York venue is fine.
  select eligible into v_elig
    from app.add_date_option(v.a, v_plan, v_ny, 'coffee', now() + interval '6 days');
  perform chk('F10 a NON-alcohol option at the same venue is unaffected', v_elig);
end $$;

-- ====================================================================== G. the policy snapshot
do $$
declare v record; v_opt uuid; v_policy uuid; v_live uuid;
begin
  select * into v from ids;
  -- FOUND BY WHAT IT IS, not by "the most recent plan". EVERY row created in this suite
  -- shares one `created_at`, because `now()` is the transaction's start time and the whole
  -- file runs in one transaction — so `order by created_at desc limit 1` picked an
  -- arbitrary plan and this section failed against an option that was never in it.
  select id, gate_policy_id into v_opt, v_policy
    from app.date_plan_options
   where date_type = 'drinks' and venue_jurisdiction_code = 'CA-AB'
   limit 1;

  perform chk('G1 the option records the policy row that gated it', v_policy is not null);

  select policy_id into v_live from policy.drinking_age_at('CA-AB', now());
  perform chk('G2 and it is the rule in force at the time', v_policy = v_live);

  -- A decision that cannot name its policy version is a defect (rule 45).
  perform chk('G3 every gated alcohol option carries a minimum age',
              not exists (
                select 1 from app.date_plan_options o
                 join app.date_type_traits t on t.date_type = o.date_type
                where t.alcohol_oriented and o.gate_minimum_age is null
              ));
end $$;

-- ====================================================================== H. fail closed
do $$
declare
  v record; v_plan uuid; v_elig boolean; v_reason text; v_venue uuid;
begin
  select * into v from ids;
  select plan_id into v_plan from app.create_date_plan(v.a, v.conv);

  -- A jurisdiction with NO configured rule cannot establish eligibility. The same
  -- fail-closed principle age eligibility works on (rule 67).
  insert into policy.jurisdictions (code, country, subdivision, display_name_en, display_name_fr)
  values ('CA-ZZ', 'CA', 'ZZ', 'Nowhere', 'Nulle part')
  on conflict (code) do nothing;

  insert into app.venues (name, jurisdiction_code, currency_code, address_line)
  values ('Unruled Tavern', 'CA-ZZ', 'CAD', '1 Nowhere Rd')
  returning id into v_venue;

  select eligible, reason into v_elig, v_reason
    from app.add_date_option(v.a, v_plan, v_venue, 'drinks', now() + interval '2 days');
  perform chk('H1 a jurisdiction with no rule cannot establish eligibility', not v_elig);
  perform chk('H2 and the reason says so rather than guessing', v_reason = 'no_policy',
              v_reason);
end $$;

-- ====================================================================== I. cross-border
do $$
declare
  v record; v_plan uuid; v_opt uuid; v_ny uuid; v_confirmed uuid; v_cross boolean;
  v_older uuid;
begin
  select * into v from ids;
  select id into v_ny from app.venues where name = 'Please Don''t Tell';
  select plan_id into v_plan from app.create_date_plan(v.a, v.conv);

  -- A non-alcohol option so the drinking-age gate is out of the way and the notice is the
  -- only thing under test.
  select option_id, requires_cross_border into v_opt, v_cross
    from app.add_date_option(v.a, v_plan, v_ny, 'dinner', now() + interval '7 days');
  perform chk('I1 a venue in the other country requires the notice', v_cross);

  perform app.vote_date_option(v.a, v_opt);
  select confirmed_option_id into v_confirmed from app.vote_date_option(v.b, v_opt);
  perform chk('I2 mutual votes do NOT confirm while the notice is outstanding',
              v_confirmed is null, coalesce(v_confirmed::text, 'null'));

  -- ONE acknowledgement is not enough: one person cannot accept a travel notice for
  -- another (FDD A5).
  select confirmed_option_id into v_confirmed from app.acknowledge_date_option(v.a, v_opt);
  perform chk('I3 ONE acknowledgement is not enough', v_confirmed is null,
              coalesce(v_confirmed::text, 'null'));

  select confirmed_option_id into v_confirmed from app.acknowledge_date_option(v.b, v_opt);
  perform chk('I4 both acknowledgements release the confirmation', v_confirmed = v_opt,
              coalesce(v_confirmed::text, 'null'));

  -- Acknowledging a notice that does not apply is refused: it would be a record of consent
  -- to something nobody was shown.
  select plan_id into v_plan from app.create_date_plan(v.a, v.conv);
  select option_id into v_opt from app.add_date_option(
    v.a, v_plan, (select id from app.venues where name = 'Dark Horse Espresso'),
    'coffee', now() + interval '8 days');
  begin
    perform app.acknowledge_date_option(v.a, v_opt);
    perform chk('I5 acknowledging an inapplicable notice is refused', false, 'it succeeded');
  exception when invalid_parameter_value then
    perform chk('I5 acknowledging an inapplicable notice is refused', true);
  end;
end $$;

-- ====================================================================== J. cancellation
do $$
declare v record; v_plan uuid; v_opt uuid;
begin
  select * into v from ids;
  select plan_id into v_plan from app.create_date_plan(v.a, v.conv);
  select option_id into v_opt from app.add_date_option(
    v.a, v_plan, (select id from app.venues where name = 'Dark Horse Espresso'),
    'coffee', now() + interval '9 days');

  perform chk('J1 either participant may cancel', app.cancel_date_plan(v.b, v_plan));
  perform chk('J2 and the plan reads as cancelled',
              (select cancelled_at is not null from app.date_plans where id = v_plan));
  perform chk('J3 cancelling again is idempotent', app.cancel_date_plan(v.a, v_plan));

  begin
    perform app.add_date_option(v.a, v_plan,
      (select id from app.venues where name = 'Dark Horse Espresso'),
      'coffee', now() + interval '10 days');
    perform chk('J4 a cancelled plan takes no more options', false, 'it succeeded');
  exception when invalid_parameter_value then
    perform chk('J4 a cancelled plan takes no more options', true);
  end;

  begin
    perform app.vote_date_option(v.a, v_opt);
    perform chk('J5 and no more votes', false, 'it succeeded');
  exception when invalid_parameter_value then
    perform chk('J5 and no more votes', true);
  end;
end $$;

-- ====================================================================== L. the custom bypass
--
-- THE DEFECT THIS SECTION EXISTS FOR. The gate originally keyed on
-- `date_type = 'drinks'`, so describing a bar as `custom` skipped the drinking-age rule
-- entirely. A date type is a label for a kind of evening; the legal rule is about buying
-- or drinking alcohol at a venue. Separating them is the fix, and these are the attempts
-- to defeat it.
--
-- No keyword matching, no classifier, no inference from the note: the only inputs are the
-- venue's known category, the type's own rule, and one structured declaration.
do $L$
declare
  v record; v_plan uuid; v_opt uuid; v_elig boolean; v_reason text;
  v_bar uuid; v_cafe uuid; v_involved boolean; v_source text;
begin
  select * into v from ids;
  select id into v_bar from app.venues where name = 'Bar Raval';
  select id into v_cafe from app.venues where name = 'Dark Horse Espresso';
  select plan_id into v_plan from app.create_date_plan(v.a, v.conv);

  -- 1. `drinks` CANNOT BYPASS. The type forces the classification and a declared `false`
  --    is never consulted.
  select eligible, reason, alcohol_involved, alcohol_source::text
    into v_elig, v_reason, v_involved, v_source
    from app.add_date_option(v.a, v_plan, v_cafe, 'drinks',
                             now() + interval '3 days', null, false);
  perform chk('L1 drinks is restricted even when declared otherwise', v_involved,
              coalesce(v_source, 'null'));
  perform chk('L2 and the classification names the TYPE as its source',
              v_source = 'date_type', coalesce(v_source, 'null'));
  perform chk('L3 so an 18-year-old is still refused in a 19 province',
              not v_elig and v_reason = 'under_minimum_age', coalesce(v_reason, 'null'));

  -- 2. A CUSTOM OPTION THAT DECLARES ALCOHOL IS GATED.
  select option_id, eligible, reason, alcohol_involved, alcohol_source::text
    into v_opt, v_elig, v_reason, v_involved, v_source
    from app.add_date_option(v.a, v_plan, v_cafe, 'custom',
                             now() + interval '4 days', 'a tasting evening', true);
  perform chk('L4 a custom option declared as involving alcohol is restricted', v_involved);
  perform chk('L5 and the source is the declaration', v_source = 'declared',
              coalesce(v_source, 'null'));
  perform chk('L6 and it is refused for an under-age pair',
              not v_elig and v_reason = 'under_minimum_age', coalesce(v_reason, 'null'));

  -- 3. A CUSTOM OPTION WITH NO ALCOHOL IS NOT GATED UNNECESSARILY. A gate that fires on
  --    everything teaches people to ignore it.
  select eligible, reason, alcohol_involved into v_elig, v_reason, v_involved
    from app.add_date_option(v.a, v_plan, v_cafe, 'custom',
                             now() + interval '5 days', 'a long walk', false);
  perform chk('L7 a custom option declared without alcohol is not restricted',
              not v_involved);
  perform chk('L8 and it is eligible', v_elig, coalesce(v_reason, 'null'));

  -- 4. THE FREE TEXT CHANGES NOTHING, in either direction. The classifier never reads it.
  select alcohol_involved into v_involved
    from app.add_date_option(v.a, v_plan, v_cafe, 'custom', now() + interval '6 days',
                             'definitely no drinks whatsoever, just coffee', true);
  perform chk('L9 the note cannot lower a declared classification', v_involved);
  select alcohol_involved into v_involved
    from app.add_date_option(v.a, v_plan, v_cafe, 'custom', now() + interval '7 days',
                             'cocktails and wine and beer', false);
  perform chk('L10 and the note cannot raise one either', not v_involved);

  -- 5. THE CLIENT CANNOT DOWNGRADE A VENUE THE SERVER KNOWS SERVES ALCOHOL.
  select eligible, reason, alcohol_involved, alcohol_source::text
    into v_elig, v_reason, v_involved, v_source
    from app.add_date_option(v.a, v_plan, v_bar, 'custom',
                             now() + interval '8 days', 'just chatting', false);
  perform chk('L11 a known-serving venue forces the restriction', v_involved);
  perform chk('L12 and the VENUE is named as the source, not the declaration',
              v_source = 'venue', coalesce(v_source, 'null'));
  perform chk('L13 so the declared false changed nothing',
              not v_elig and v_reason = 'under_minimum_age', coalesce(v_reason, 'null'));

  -- 6. AN UNDECLARED CUSTOM OPTION IS REFUSED, not assumed either way.
  begin
    perform app.add_date_option(v.a, v_plan, v_cafe, 'custom', now() + interval '9 days');
    perform chk('L14 an undeclared custom option is refused', false, 'it succeeded');
  exception when invalid_parameter_value then
    perform chk('L14 an undeclared custom option is refused', true);
  end;
end $L$;

-- ====================================================================== M. re-classification
--
-- CONFIRMATION RE-CLASSIFIES, it does not re-read. The declaration is durable; the venue's
-- known category is not. This is what M9-B does when provider data replaces a fixture: an
-- option proposed as harmless becomes restricted, and the plan about to confirm does not.
do $M$
declare
  v record; v_plan uuid; v_opt uuid; v_confirmed uuid; v_venue uuid; v_involved boolean;
begin
  select * into v from ids;
  select plan_id into v_plan from app.create_date_plan(v.a, v.conv);

  insert into app.venues (name, jurisdiction_code, currency_code, address_line,
                          alcohol_service)
  values ('The Unknown Room', 'CA-ON', 'CAD', '1 Unknown St', 'unknown')
  returning id into v_venue;

  select option_id, alcohol_involved into v_opt, v_involved
    from app.add_date_option(v.a, v_plan, v_venue, 'custom',
                             now() + interval '10 days', null, false);
  perform chk('M1 an unknown venue with no declared alcohol is unrestricted',
              not v_involved);

  perform app.vote_date_option(v.a, v_opt);

  -- M9-B ARRIVES: the provider says the venue serves alcohol.
  update app.venues set alcohol_service = 'serves' where id = v_venue;

  select confirmed_option_id into v_confirmed from app.vote_date_option(v.b, v_opt);
  perform chk('M2 the option does NOT confirm once the venue is known to serve',
              v_confirmed is null, coalesce(v_confirmed::text, 'null'));

  select alcohol_involved into v_involved from app.date_plan_options where id = v_opt;
  perform chk('M3 and the stored classification was corrected at confirmation', v_involved);
  perform chk('M4 with the refusal recorded against the rule',
              (select gate_reason from app.date_plan_options where id = v_opt)
                = 'under_minimum_age');
end $M$;

-- ====================================================================== K. a blocked pair
do $$
declare v record; v_plan uuid;
begin
  select * into v from ids;
  select plan_id into v_plan from app.create_date_plan(v.a, v.conv);

  perform app.block_user(v.b, v.a);

  begin
    perform app.create_date_plan(v.a, v.conv);
    perform chk('K1 a blocked pair cannot create a plan', false, 'it succeeded');
  exception when insufficient_privilege then
    perform chk('K1 a blocked pair cannot create a plan', true);
  end;

  begin
    perform app.date_plan_view(v.a, v_plan);
    perform chk('K2 and cannot read the plan they had', false, 'it succeeded');
  exception when insufficient_privilege then
    perform chk('K2 and cannot read the plan they had', true);
  end;

  -- THE BLOCKER LEARNS NOTHING EITHER. Disclosure parity: the refusal is the same from
  -- both sides, so neither can infer the block from the shape of the answer.
  begin
    perform app.create_date_plan(v.b, v.conv);
    perform chk('K3 the blocker is refused in the same way', false, 'it succeeded');
  exception when insufficient_privilege then
    perform chk('K3 the blocker is refused in the same way', true);
  end;
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail
  from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '300_date_plans: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '300_date_plans FAILED (% of %)', v_failed, (select count(*) from t);
  end if;

  -- ONE COUNTED LINE PER SECTION, the convention the other suites use and the runner
  -- counts. Without these the 47 checks above are invisible in the totals, which would
  -- understate the evidence rather than overstate it — but understating it is still
  -- reporting something other than what happened.
  raise notice 'PASS: creation — a participant creates a plan, and a second tap returns the SAME open plan rather than a second date';
  raise notice 'PASS: the boundary — an unrelated user can neither create nor read a plan, and the refusal is the same from both sides';
  raise notice 'PASS: options — either participant may propose, a past date is refused, and an unknown date type is refused';
  raise notice 'PASS: one-sided votes — a single vote never confirms, a repeat vote is idempotent, and one user cannot manufacture agreement alone';
  raise notice 'PASS: mutual votes — confirmation is computed server-side, is idempotent, and a confirmed plan does not unwind by withdrawing a vote';
  raise notice 'PASS: drinking age — the same 18-year-old pair is eligible in an 18 province, refused in a 19 province and refused in a 21 state, the refusal names the rule rather than the person, a non-alcohol option at the same venue is unaffected, and an ineligible option cannot confirm even with both votes';
  raise notice 'PASS: the policy snapshot — every gated option records the rule in force that gated it, and carries the minimum age applied';
  raise notice 'PASS: fail closed — a jurisdiction with no configured rule cannot establish eligibility and says so rather than assuming a default';
  raise notice 'PASS: cross-border — the notice is required by the VENUE''s country, mutual votes do not confirm while it is outstanding, ONE acknowledgement is not enough, both release it, and acknowledging an inapplicable notice is refused';
  raise notice 'PASS: cancellation — either participant may cancel, cancelling is idempotent, and a cancelled plan takes no further options or votes';
  raise notice 'PASS: the custom bypass — drinks cannot be declared harmless, a custom option declared as involving alcohol IS gated, one declared without is NOT gated unnecessarily, the free-text note changes nothing in either direction, a venue the server knows serves alcohol overrides the declaration, and an undeclared custom option is refused rather than assumed';
  raise notice 'PASS: re-classification — an option proposed against an unknown venue is re-classified at confirmation once the venue becomes known to serve alcohol, and the plan does not confirm';
  raise notice 'PASS: a blocked pair — neither side can create or read a plan, and neither learns which of those two things happened';
end $$;

rollback;
