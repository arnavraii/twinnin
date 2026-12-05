-- 0056_date_planning.sql
-- M9-A. The core date-planning domain: plans, options, independent votes, server-computed
-- confirmation, drinking-age gating by venue jurisdiction, and the cross-border notice.
--
-- Spec: FDD 5.12 / A5 / B4, M1 DT-01..DT-13, DT-19. Rules 6, 7, 16, 17, 33, 43, 45.
-- Decisions: D-M9-01 (DEV venue fixtures), D-M9-02 (versioned drinking-age policy).
--
-- WHAT THE CLIENT CANNOT DO, by construction. There is no parameter anywhere below by
-- which a caller asserts that a plan is confirmed, that an option is eligible, or that both
-- people agreed. Confirmation is COMPUTED from authoritative votes inside one transaction
-- (rule 6), eligibility is computed from policy data, and both are recomputed rather than
-- trusted — a client that sent `confirmed = true` would be sending a field that does not
-- exist.
--
-- WHY GATING IS RE-EVALUATED AT CONFIRMATION. D-M9-02: a gate snapshot is kept so a
-- confirmed plan stays explainable under the rule that produced it, and an UNCONFIRMED plan
-- re-evaluates when it confirms, because confirmation is the moment the product asserts the
-- plan is lawful. Stored is not current (rule 78) applies here exactly as it does to
-- intensity and eligibility in the game engine.

begin;

-- ---------------------------------------------------------------- date types as DATA
--
-- Which types are alcohol-oriented is a ROW, not a branch (rule 7). A conditional listing
-- 'drinks' in application code would have to be found and edited in every language we
-- support and every layer it appears in; here it is one table the gate reads.
create table app.date_type_traits (
  date_type        text primary key,
  alcohol_oriented boolean not null,
  sort_order       smallint not null
);

insert into app.date_type_traits (date_type, alcohol_oriented, sort_order) values
  ('dinner',   false, 1),
  ('coffee',   false, 2),
  -- The one approved type that is alcohol-oriented by definition.
  ('drinks',   true,  3),
  ('movie',    false, 4),
  ('activity', false, 5),
  ('outdoors', false, 6),
  -- CUSTOM IS NOT TREATED AS ALCOHOL-ORIENTED, and that is a decision rather than an
  -- oversight: a free-text type cannot be classified by the server, and guessing from words
  -- would be both unreliable and a content judgement we have no basis for. It is recorded
  -- in the checkpoint as a genuine limitation of the approved type list.
  ('custom',   false, 7);

comment on table app.date_type_traits is
  'Date types and whether each is alcohol-oriented (FDD 5.12, A5). DATA, never a branch
   (rule 7). `custom` is not classifiable server-side and is not treated as alcohol-oriented.';

alter table app.date_type_traits enable row level security;
revoke all on app.date_type_traits from public, anon, authenticated;

-- ---------------------------------------------------------------- DEV venue fixtures
--
-- D-M9-01: DEV uses controlled seed venues. M9-B owns live venue-provider integration, and
-- NOTHING here anticipates a provider's schema — a `venue_ref` already exists on the option
-- for that, so a real provider replaces the SOURCE of a venue without changing the gate.
--
-- NO COORDINATES. Not latitude, not longitude, not a geometry column — rule 43 and rule 54.
-- A venue's jurisdiction is what the gate needs, and a coordinate column on a table a
-- milestone away from real venue search is an invitation to store a user's position in it.
create table app.venues (
  id                uuid primary key default gen_random_uuid(),
  name              text not null,
  -- The venue's jurisdiction governs drinking-age gating for BOTH users (M0 4.1, C11).
  jurisdiction_code text not null references policy.jurisdictions(code),
  -- Prices display in the VENUE's currency, with no in-app conversion (FDD A5).
  currency_code     char(3) not null,
  address_line      text not null,
  category          text,
  -- Null is a REAL CASE, not missing data: plenty of venues publish no hours, and a
  -- surface that assumes hours exist will render an empty row or a lie.
  opening_hours     text,
  is_dev_fixture    boolean not null default true,
  created_at        timestamptz not null default now(),

  constraint venues_currency_upper check (currency_code = upper(currency_code))
);

comment on table app.venues is
  'DEV venue fixtures (D-M9-01). Deliberately covers the gating edge cases: an 18 province,
   a 19 province, a 21 state, a venue with no published hours, and a non-CAD currency.
   M9-B replaces the SOURCE of venues; the gate reads jurisdiction either way.
   NO COORDINATES, by design (rules 43, 54).';

alter table app.venues enable row level security;
revoke all on app.venues from public, anon, authenticated;

insert into app.venues (name, jurisdiction_code, currency_code, address_line, category, opening_hours) values
  -- CA-AB: minimum age 18.
  ('The Gaslamp',        'CA-AB', 'CAD', '104 8 Ave SW, Calgary',   'bar',        'Mon-Sun 16:00-02:00'),
  -- CA-ON: minimum age 19 — the pair that is legal in Alberta and not in Ontario.
  ('Bar Raval',          'CA-ON', 'CAD', '505 College St, Toronto', 'bar',        'Tue-Sun 18:00-02:00'),
  ('Dark Horse Espresso','CA-ON', 'CAD', '215 Spadina Ave, Toronto','cafe',       'Mon-Sun 07:00-19:00'),
  -- CA-QC: minimum age 18.
  ('Le Mal Nécessaire',  'CA-QC', 'CAD', '1106b Blvd St-Laurent, Montréal', 'bar','Wed-Sun 17:00-03:00'),
  -- US-NY: minimum age 21, and a different currency with no conversion anywhere.
  ('Please Don''t Tell', 'US-NY', 'USD', '113 St Marks Pl, New York','bar',       'Mon-Sun 17:00-02:00'),
  -- A venue with NO published hours — the case a confident UI gets wrong.
  ('Trinity Bellwoods Park', 'CA-ON', 'CAD', '790 Queen St W, Toronto', 'outdoors', null);

-- ---------------------------------------------------------------- option amendments
alter table app.date_plan_options
  add column venue_id uuid references app.venues(id),
  -- THE GATE SNAPSHOT (rule 45). A decision that cannot name the policy version that
  -- produced it is a defect, so each option records what was applied when it was gated.
  add column gate_policy_id  uuid references policy.drinking_age(id),
  add column gate_minimum_age smallint,
  add column gate_eligible   boolean,
  add column gate_reason     text,
  add column gated_at        timestamptz,
  -- Computed from the venue's country against each participant's own jurisdiction.
  add column requires_cross_border boolean not null default false,
  add column withdrawn_at    timestamptz;

alter table app.date_plan_options
  add constraint date_plan_options_type_known
  foreign key (date_type) references app.date_type_traits(date_type);

comment on column app.date_plan_options.gate_policy_id is
  'The drinking-age policy row applied when this option was gated (rule 45). A confirmed
   plan remains explainable after the law changes; an unconfirmed one re-evaluates at
   confirmation (D-M9-02).';
comment on column app.date_plan_options.requires_cross_border is
  'The venue is in a different country from a participant. BOTH participants must
   acknowledge the notice before confirmation (FDD A5). The notice states that travel is
   required and gives NO admissibility or legal advice.';

-- ---------------------------------------------------------------- acknowledgements
create table app.date_option_acknowledgements (
  option_id       uuid not null references app.date_plan_options(id) on delete cascade,
  user_id         uuid not null references app.users(id) on delete cascade,
  kind            text not null,
  acknowledged_at timestamptz not null default now(),
  primary key (option_id, user_id, kind),
  constraint acknowledgement_kind_known check (kind in ('cross_border'))
);

comment on table app.date_option_acknowledgements is
  'A blocking notice acknowledged by ONE named person. Both participants acknowledge
   separately: an acknowledgement is not a joint act and one person cannot accept a travel
   notice on another''s behalf.';

alter table app.date_option_acknowledgements enable row level security;
revoke all on app.date_option_acknowledgements from public, anon, authenticated;

-- ---------------------------------------------------------------- the gate
--
-- PURE: it computes, it does not write. The caller decides what to do with the answer, and
-- the same function serves both the write path (snapshot on insert) and the read path
-- (re-evaluation at confirmation), so the two can never drift.
create or replace function app.evaluate_date_option(
  p_venue_id  uuid,
  p_date_type text,
  p_when      timestamptz,
  p_user_a    uuid,
  p_user_b    uuid
)
returns table (
  eligible         boolean,
  reason           text,
  policy_id        uuid,
  minimum_age      smallint,
  cross_border     boolean
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_venue   app.venues;
  v_alcohol boolean;
  v_rule    record;
  v_a       app.users;
  v_b       app.users;
  v_age_a   integer;
  v_age_b   integer;
  v_cross   boolean;
begin
  select * into v_venue from app.venues where id = p_venue_id;
  if v_venue.id is null then
    return query select false, 'unknown_venue', null::uuid, null::smallint, false;
    return;
  end if;

  select t.alcohol_oriented into v_alcohol
    from app.date_type_traits t where t.date_type = p_date_type;
  if v_alcohol is null then
    return query select false, 'unknown_date_type', null::uuid, null::smallint, false;
    return;
  end if;

  select * into v_a from app.users where id = p_user_a;
  select * into v_b from app.users where id = p_user_b;

  -- CROSS-BORDER IS ABOUT THE VENUE'S COUNTRY, not the pair's. Two Ontarians proposing a
  -- New York bar both need the notice; so does a cross-border pair whose venue happens to
  -- be at home for one of them.
  v_cross := exists (
    select 1
      from policy.jurisdictions vj
      join policy.jurisdictions uj on uj.country <> vj.country
     where vj.code = v_venue.jurisdiction_code
       and uj.code in (v_a.jurisdiction_code, v_b.jurisdiction_code)
  );

  if not v_alcohol then
    return query select true, 'ok', null::uuid, null::smallint, v_cross;
    return;
  end if;

  select * into v_rule
    from policy.drinking_age_at(v_venue.jurisdiction_code, p_when);

  -- FAIL CLOSED. A jurisdiction with no configured rule cannot establish eligibility — the
  -- same principle age eligibility works on (rule 67). Assuming a default here would be
  -- inventing a legal position.
  if v_rule.policy_id is null then
    return query select false, 'no_policy', null::uuid, null::smallint, v_cross;
    return;
  end if;

  -- AGE AT THE TIME OF THE DATE, not today. Someone who turns 19 next week is not yet 19
  -- tonight, and someone who turns 21 before the booking is 21 when they arrive. The
  -- declared date of birth is authoritative (rule 14).
  v_age_a := extract(year from age(p_when, v_a.declared_birth_date::timestamptz));
  v_age_b := extract(year from age(p_when, v_b.declared_birth_date::timestamptz));

  if v_a.declared_birth_date is null or v_b.declared_birth_date is null then
    return query select false, 'unknown_age', v_rule.policy_id, v_rule.minimum_age, v_cross;
    return;
  end if;

  -- BOTH PARTICIPANTS, against the VENUE's jurisdiction (FDD A5, M0 4.1). Never the
  -- proposer alone, and never either person's own jurisdiction. The 18+ account floor
  -- establishes nothing here (rule 64's principle: one state never implies another).
  --
  -- THE REASON IS DELIBERATELY NOT ATTRIBUTED. `under_minimum_age` does not say which
  -- person, because the surface is shown to both and one of them would learn the other's
  -- age from it. The option is simply unavailable to this pair.
  if v_age_a < v_rule.minimum_age or v_age_b < v_rule.minimum_age then
    return query select false, 'under_minimum_age', v_rule.policy_id, v_rule.minimum_age, v_cross;
    return;
  end if;

  return query select true, 'ok', v_rule.policy_id, v_rule.minimum_age, v_cross;
end;
$fn$;

revoke all on function app.evaluate_date_option(uuid, text, timestamptz, uuid, uuid)
  from public, anon, authenticated;

commit;
