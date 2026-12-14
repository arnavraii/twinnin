-- 0138 — corrects 0137's AGE essential to what the person actually sees (found by the hosted positive control).
--
-- 0137 read `app.users.declared_birth_date`. On DEV, 133 eligible SYNTHETIC accounts (legacy fixtures) carry the age on
-- the profile but no declared date, so they showed an age in Profile Details and Discover yet were refused a Spark —
-- the server and the app disagreed about the same essential. The essential "Age" is an age that can be SHOWN: the
-- profile's birth date (rule 14's derived copy). Eligibility, which rests on the declared date, is unchanged. The real
-- account on DEV holds both. Forward-only (rule 53): 0137 is not edited.
begin;

create or replace function app.profile_essentials(p_user_id uuid)
returns table (
  name_set          boolean,
  age_set           boolean,
  gender_set        boolean,
  interested_in_set boolean,
  looking_for_set   boolean,
  location_set      boolean,
  complete          boolean
)
language sql stable security definer set search_path = app, pg_temp
as $$
  with f as (
    select
      exists (select 1 from app.profiles p where p.user_id = p_user_id and btrim(coalesce(p.display_name, '')) <> '')
        as name_set,
      -- The AGE the person and everyone else see: the profile's birth date (rule 14's derived display copy of the
      -- declared date). Eligibility already rests on the declared date; this fact is "an age can be shown".
      exists (select 1 from app.profiles p where p.user_id = p_user_id and p.birth_date is not null) as age_set,
      exists (select 1 from app.profiles p where p.user_id = p_user_id and p.gender_identity is not null) as gender_set,
      exists (select 1 from app.profile_preferences r where r.user_id = p_user_id) as interested_in_set,
      exists (select 1 from app.profile_details d where d.user_id = p_user_id and d.intent is not null)
        as looking_for_set,
      exists (select 1 from app.user_location_cells l where l.user_id = p_user_id) as location_set
  )
  select f.*, (f.name_set and f.age_set and f.gender_set and f.interested_in_set and f.looking_for_set
               and f.location_set)
    from f;
$$;
comment on function app.profile_essentials(uuid) is
  'The six profile essentials (owner, 2026-12-10), each a server fact, and whether all are met.';
commit;
