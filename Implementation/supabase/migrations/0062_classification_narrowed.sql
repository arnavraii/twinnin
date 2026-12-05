-- 0062_classification_narrowed.sql
-- M9-A. The venue override applies where a DECLARATION is the basis, and nowhere else.
--
-- WHAT 0059 GOT WRONG, caught by two existing assertions. It let a venue known to serve
-- alcohol force the restricted classification for ANY date type — so a coffee at a bar, and
-- a dinner at a bar, became alcohol options and were refused for an 18-year-old in Ontario.
--
-- THAT IS BROADER THAN THE LAW IT REPRESENTS. The rule gates buying and consuming alcohol,
-- not being present where it is sold. An 18-year-old may sit in a licensed room and drink a
-- coffee; the product has no business refusing that, and a gate that fires on things the
-- law permits teaches people that the gate is noise.
--
-- THE NARROWED RULE, which is the whole classification:
--
--   * `drinks` is restricted by its own definition, and nothing can disable it;
--   * `custom` cannot be classified from the type, so it carries a DECLARATION — and
--     THERE the venue overrides, because a declaration is the only input a client controls
--     and a known-serving venue must beat it;
--   * every other predefined type describes an activity that is not buying alcohol, and is
--     not restricted by where it happens.
--
-- The venue override therefore exists exactly where it is needed to stop a client lowering
-- the classification, and nowhere that it would widen the rule past the statute.

begin;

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

  -- 1. THE TYPE, where it settles the question by definition.
  if v_type.alcohol_oriented then
    return query select true, 'date_type'::app.alcohol_source, false;
    return;
  end if;

  -- 2. A TYPE THAT CANNOT BE CLASSIFIED FROM THE TYPE must be declared — and this is the
  --    only place a client's answer is an input, so it is the only place the venue needs
  --    to be able to override one.
  if v_type.requires_declaration then
    -- An option need not have a venue ROW: suites that predate venues insert options with
    -- a jurisdiction and nothing else, and those still classify correctly. Absent is
    -- `unknown`, which forces nothing.
    if p_venue_id is not null then
      select v.alcohol_service into v_service from app.venues v where v.id = p_venue_id;
      v_service := coalesce(v_service, 'unknown');
    end if;

    -- THE VENUE BEATS THE DECLARATION. A client cannot describe a bar as a quiet chat and
    -- have the gate believe it.
    if v_service = 'serves' then
      return query select true, 'venue'::app.alcohol_source, false;
      return;
    end if;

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

  -- 3. EVERY OTHER PREDEFINED TYPE. A coffee is a coffee wherever it is served.
  return query select false, 'none'::app.alcohol_source, false;
end;
$fn$;

revoke all on function app.classify_alcohol(text, text, uuid, boolean)
  from public, anon, authenticated;

commit;
