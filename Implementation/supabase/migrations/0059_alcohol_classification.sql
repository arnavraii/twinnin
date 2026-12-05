-- 0059_alcohol_classification.sql
-- M9-A. Separates the DATE TYPE from whether an option involves alcohol at the venue, and
-- closes the `custom` bypass.
--
-- THE BYPASS. 0056 gated on `date_type = 'drinks'`, so a person could describe a bar as
-- `custom` and the drinking-age rule never ran. The type is a label for a kind of evening;
-- the legal rule is about buying or drinking alcohol at a venue. Those are different
-- questions and were being answered by one column.
--
-- WHAT THIS IS NOT. No keyword matching, no classifier, no inference from the free-text
-- note — none of which could be relied on, and all of which would make a legal gate depend
-- on how somebody happened to phrase an invitation.
--
-- THE CLASSIFICATION HAS THREE INPUTS, and the strictest wins:
--
--   1. THE VENUE, where we know. `alcohol_service = 'serves'` forces restricted and the
--      client cannot lower it. M9-A has fixture values; M9-B replaces them with provider
--      data, and that data likewise overrides any declaration.
--   2. THE TYPE. `drinks` forces restricted — automatically true, with no parameter that
--      could disable it.
--   3. A STRUCTURED DECLARATION, for `custom` only: one boolean the person answers. Not
--      free text, not optional. An undeclared custom option is REFUSED rather than assumed
--      either way, because assuming "no" is the bypass and assuming "yes" would gate a
--      picnic.
--
-- `unknown` venue service does NOT force restricted. We do not have authoritative venue
-- categories in M9-A, and treating absence of knowledge as alcohol would gate every option
-- on the list — a gate that fires on everything teaches people to ignore it.

begin;

create type app.venue_alcohol as enum ('serves', 'none', 'unknown');

create type app.alcohol_source as enum (
  -- The venue is known to serve alcohol. Authoritative; a declaration cannot lower it.
  'venue',
  -- The date type is alcohol-oriented by definition (`drinks`).
  'date_type',
  -- The person said so, for a type that cannot be classified any other way.
  'declared',
  -- Nothing indicates alcohol: a known-dry venue, or a non-alcohol type declared as such.
  'none'
);

alter table app.venues
  add column alcohol_service app.venue_alcohol not null default 'unknown';

comment on column app.venues.alcohol_service is
  'Whether this venue serves alcohol. `serves` FORCES the restricted classification and a
   client declaration cannot lower it. `unknown` forces nothing — we have no authoritative
   categories in M9-A, and treating ignorance as alcohol would gate everything. M9-B
   replaces these values with provider data, which likewise overrides a declaration.';

-- DEV fixtures: the bars serve, and the café and the park are known not to. These are
-- authored values standing in for provider data, and are marked as fixtures by
-- `is_dev_fixture` on the same row.
update app.venues set alcohol_service = 'serves'
 where name in ('The Gaslamp', 'Bar Raval', 'Le Mal Nécessaire', 'Please Don''t Tell');
update app.venues set alcohol_service = 'none'
 where name in ('Dark Horse Espresso', 'Trinity Bellwoods Park');

-- A type that cannot be classified from the type alone must ask.
alter table app.date_type_traits
  add column requires_declaration boolean not null default false;

update app.date_type_traits set requires_declaration = true where date_type = 'custom';

comment on column app.date_type_traits.requires_declaration is
  'The type says nothing about alcohol, so the person must answer explicitly. `custom` is
   the only one: a free-text type is not classifiable server-side, and guessing from the
   words would make a legal gate depend on phrasing.';

alter table app.date_plan_options
  -- WHAT THE PERSON SAID. Null where the type did not need an answer.
  add column alcohol_declared boolean,
  -- THE EFFECTIVE CLASSIFICATION, computed from all three inputs. Recomputed at
  -- confirmation, never trusted from here (rule 78).
  add column alcohol_involved boolean,
  add column alcohol_source app.alcohol_source;

comment on column app.date_plan_options.alcohol_declared is
  'The person''s structured answer to "will this involve buying or drinking alcohol at the
   venue". A DECLARATION, never free text, and never able to LOWER a classification the
   venue or the type already forced.';
comment on column app.date_plan_options.alcohol_involved is
  'The effective classification that drove the gate. Recomputed at confirmation, because
   the venue''s known category may change (M9-B) and the strictest input wins.';

-- ---------------------------------------------------------------- the classifier
create or replace function app.classify_alcohol(
  p_jurisdiction text,
  p_date_type    text,
  p_venue_id     uuid,
  p_declared     boolean
)
returns table (involved boolean, source app.alcohol_source, needs_declaration boolean)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_type    record;
  v_service app.venue_alcohol := 'unknown';
begin
  select t.alcohol_oriented, t.requires_declaration into v_type
    from app.date_type_traits t where t.date_type = p_date_type;
  if v_type is null then
    return query select false, 'none'::app.alcohol_source, false;
    return;
  end if;

  -- A plan option need not have a venue ROW — suites that predate venues insert options
  -- with a jurisdiction and nothing else, and those options still gate correctly. An absent
  -- venue is `unknown`, which forces nothing.
  if p_venue_id is not null then
    select v.alcohol_service into v_service from app.venues v where v.id = p_venue_id;
    v_service := coalesce(v_service, 'unknown');
  end if;

  -- 1. THE VENUE WINS. A known-serving venue is restricted whatever anybody declares.
  if v_service = 'serves' then
    return query select true, 'venue'::app.alcohol_source, false;
    return;
  end if;

  -- 2. THE TYPE. `drinks` is restricted by definition and cannot be disabled.
  if v_type.alcohol_oriented then
    return query select true, 'date_type'::app.alcohol_source, false;
    return;
  end if;

  -- 3. THE DECLARATION, for a type that cannot be classified otherwise.
  if v_type.requires_declaration then
    if p_declared is null then
      -- REFUSED, not assumed. Assuming false is the bypass; assuming true gates a picnic.
      return query select false, 'none'::app.alcohol_source, true;
      return;
    end if;
    return query select p_declared,
                        case when p_declared then 'declared'::app.alcohol_source
                             else 'none'::app.alcohol_source end,
                        false;
    return;
  end if;

  -- A non-alcohol type at a venue known not to serve, or not known to.
  return query select false, 'none'::app.alcohol_source, false;
end;
$fn$;

revoke all on function app.classify_alcohol(text, text, uuid, boolean)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- the gate, re-based
drop function if exists app.evaluate_date_option(text, text, timestamptz, uuid, uuid);

create or replace function app.evaluate_date_option(
  p_jurisdiction text,
  p_date_type    text,
  p_when         timestamptz,
  p_user_a       uuid,
  p_user_b       uuid,
  p_venue_id     uuid default null,
  p_declared     boolean default null
)
returns table (
  eligible          boolean,
  reason            text,
  policy_id         uuid,
  minimum_age       smallint,
  cross_border      boolean,
  alcohol_involved  boolean,
  alcohol_source    app.alcohol_source,
  needs_declaration boolean
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_class record;
  v_rule  record;
  v_a     app.users;
  v_b     app.users;
  v_age_a integer;
  v_age_b integer;
  v_cross boolean;
begin
  if p_jurisdiction is null
     or not exists (select 1 from policy.jurisdictions where code = p_jurisdiction) then
    return query select false, 'unknown_jurisdiction', null::uuid, null::smallint, false,
                        false, 'none'::app.alcohol_source, false;
    return;
  end if;

  if not exists (select 1 from app.date_type_traits where date_type = p_date_type) then
    return query select false, 'unknown_date_type', null::uuid, null::smallint, false,
                        false, 'none'::app.alcohol_source, false;
    return;
  end if;

  select * into v_class
    from app.classify_alcohol(p_jurisdiction, p_date_type, p_venue_id, p_declared);

  select * into v_a from app.users where id = p_user_a;
  select * into v_b from app.users where id = p_user_b;

  -- CROSS-BORDER IS ABOUT THE VENUE'S COUNTRY, not the pair's.
  v_cross := exists (
    select 1
      from policy.jurisdictions vj
      join policy.jurisdictions uj on uj.country <> vj.country
     where vj.code = p_jurisdiction
       and uj.code in (v_a.jurisdiction_code, v_b.jurisdiction_code)
  );

  -- A CUSTOM OPTION WITH NO DECLARATION CANNOT BE CONFIRMED. It is not a refusal about
  -- age — nobody has been judged — so it carries its own reason, and the surface asks the
  -- question rather than showing a legal explanation that does not apply.
  if v_class.needs_declaration then
    return query select false, 'declaration_required', null::uuid, null::smallint, v_cross,
                        false, 'none'::app.alcohol_source, true;
    return;
  end if;

  if not v_class.involved then
    return query select true, 'ok', null::uuid, null::smallint, v_cross,
                        false, v_class.source, false;
    return;
  end if;

  select * into v_rule from policy.drinking_age_at(p_jurisdiction, p_when);

  -- FAIL CLOSED (rule 67's principle).
  if v_rule.policy_id is null then
    return query select false, 'no_policy', null::uuid, null::smallint, v_cross,
                        true, v_class.source, false;
    return;
  end if;

  if v_a.declared_birth_date is null or v_b.declared_birth_date is null then
    return query select false, 'unknown_age', v_rule.policy_id, v_rule.minimum_age, v_cross,
                        true, v_class.source, false;
    return;
  end if;

  -- AGE AT THE TIME OF THE DATE, not today.
  v_age_a := extract(year from age(p_when, v_a.declared_birth_date::timestamptz));
  v_age_b := extract(year from age(p_when, v_b.declared_birth_date::timestamptz));

  -- BOTH PARTICIPANTS, against the VENUE's jurisdiction. The reason is DELIBERATELY NOT
  -- ATTRIBUTED: the surface is shown to both, and naming one would disclose their age.
  if v_age_a < v_rule.minimum_age or v_age_b < v_rule.minimum_age then
    return query select false, 'under_minimum_age', v_rule.policy_id, v_rule.minimum_age,
                        v_cross, true, v_class.source, false;
    return;
  end if;

  return query select true, 'ok', v_rule.policy_id, v_rule.minimum_age, v_cross,
                      true, v_class.source, false;
end;
$fn$;

revoke all on function
  app.evaluate_date_option(text, text, timestamptz, uuid, uuid, uuid, boolean)
  from public, anon, authenticated;

commit;
