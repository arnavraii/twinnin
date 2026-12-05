-- 0068_provider_types.sql
-- M9-B. A provider venue is classified from ALL of its types, not its primary type.
--
-- THE DEFECT, found by the first run against real Google data. A strict `bar` search for
-- Downtown Toronto returned Harriet's Rooftop with `primaryType = restaurant` and
-- `types = [restaurant, cocktail_bar, lounge_bar, night_club, bar, ...]`. 0067 classified
-- from the primary type alone, so a venue Google itself lists as a bar was `unknown` — and a
-- `custom` option there declared "no alcohol" was NOT overridden. That is the M9-A bypass
-- reopened through provider data, which is exactly what the hosted run was for.
--
-- THE FIX IS NOT A WIDENING. `serves` says the venue serves alcohol, which a venue Google
-- types as a bar does. It still decides only where a DECLARATION is the basis (0062): dinner
-- at that venue remains a dinner, and a coffee remains a coffee. What changes is that the
-- declaration can no longer talk a known bar down.
--
-- ALSO CHEAPER. `types` is Place Details ESSENTIALS where `primaryType` was Pro, so the
-- selection call drops from Place Details Pro to Place Details Essentials.
--
-- The text-typed signature is DROPPED rather than kept beside the array one, for the reason
-- 0061 gave: while both exist, a caller can reach the version that misses the bar. Like
-- 0061, it is a function signature created one migration ago in this unreleased milestone
-- and holds no data, so it is not an entry in DESTRUCTIVE-APPROVALS.md.

begin;

drop function if exists app.record_provider_venue(uuid, text, text, text, text);

create or replace function app.record_provider_venue(
  p_actor          uuid,
  p_provider       text,
  p_ref            text,
  p_jurisdiction   text,
  p_provider_types text[]
)
returns uuid
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_country  text;
  v_currency char(3);
  v_alcohol  app.venue_alcohol;
  v_id       uuid;
begin
  if not app.is_interactive(p_actor) then
    raise exception 'not interactive' using errcode = 'insufficient_privilege';
  end if;
  if p_ref is null or btrim(p_ref) = '' then
    raise exception 'provider_ref_required' using errcode = 'invalid_parameter_value';
  end if;

  select j.country into v_country from policy.jurisdictions j where j.code = p_jurisdiction;
  if v_country is null then
    raise exception 'jurisdiction_unsupported' using errcode = 'invalid_parameter_value';
  end if;

  select c.currency_code into v_currency from policy.country_currency c
   where c.country = v_country;
  if v_currency is null then
    raise exception 'currency_unconfigured' using errcode = 'invalid_parameter_value';
  end if;

  -- ANY listed serving type is enough: the venue serves alcohol if Google types it as a
  -- bar at all, whatever it calls itself first.
  v_alcohol := case
    when exists (
      select 1 from app.provider_type_alcohol t
       where t.provider = p_provider
         and t.alcohol_service = 'serves'
         and t.provider_type = any(coalesce(p_provider_types, '{}'::text[]))
    ) then 'serves'::app.venue_alcohol
    else 'unknown'::app.venue_alcohol
  end;

  insert into app.venues (source, provider_ref, jurisdiction_code, currency_code,
                          alcohol_service, ref_checked_at, is_dev_fixture)
  values (p_provider, p_ref, p_jurisdiction, v_currency, v_alcohol, now(), false)
  on conflict (source, provider_ref) where provider_ref is not null
  do update set jurisdiction_code = excluded.jurisdiction_code,
                currency_code     = excluded.currency_code,
                alcohol_service   = excluded.alcohol_service,
                ref_checked_at    = excluded.ref_checked_at
  returning id into v_id;

  return v_id;
end;
$fn$;

revoke all on function app.record_provider_venue(uuid, text, text, text, text[])
  from public, anon, authenticated;

commit;
