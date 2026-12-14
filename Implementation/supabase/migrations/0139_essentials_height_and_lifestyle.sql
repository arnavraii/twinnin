-- 0139 — CR-082 (owner, 2026-12-10): "make height and lifestyle section as mandatory".
--
-- Height and the three LIFESTYLE answers (smoking, drinking, cannabis) become PROFILE ESSENTIALS: counted with the
-- other six, and — through the ONE gate 0137 built — required before a person may send a REQUEST (a Spark, or joining
-- Game Now). Ten essentials, each a server fact.
--
--   * MANDATORY TO PROVIDE, NEVER TO SHOW. Visibility is unchanged: `height_public`, `smoking_public`,
--     `drinking_public` and `cannabis_public` keep their own switches and stay private by default (0134).
--   * A lifestyle answer of "Prefer not to say" IS an answer and counts — 0134 already keeps it from ever being public.
--     Height has no such option in 0134's schema; none is invented here (recorded as an open owner decision, CR-082).
--   * NOT a Discover gate. Policy v3/v4 stand: nobody leaves Discover for a missing essential, and nothing that was
--     never gated (a pass, accepting, answering, chat, calls, dates, every safety path) is gated now.
--
-- The return type changes, so the function is dropped and recreated (rule 53: 0137/0138 are not edited).
-- `app.may_send_requests` reads only `complete` and is unchanged.
begin;

drop function app.profile_essentials(uuid);

create function app.profile_essentials(p_user_id uuid)
returns table (
  name_set          boolean,
  age_set           boolean,
  gender_set        boolean,
  interested_in_set boolean,
  looking_for_set   boolean,
  location_set      boolean,
  height_set        boolean,
  smoking_set       boolean,
  drinking_set      boolean,
  cannabis_set      boolean,
  complete          boolean
)
language sql stable security definer set search_path = app, pg_temp
as $$
  with d as (
    select d.intent, d.height_cm, d.smoking, d.drinking, d.cannabis
      from app.profile_details d where d.user_id = p_user_id
  ), f as (
    select
      exists (select 1 from app.profiles p where p.user_id = p_user_id and btrim(coalesce(p.display_name, '')) <> '')
        as name_set,
      -- 0138: the AGE that can be shown (the profile's derived birth date).
      exists (select 1 from app.profiles p where p.user_id = p_user_id and p.birth_date is not null) as age_set,
      exists (select 1 from app.profiles p where p.user_id = p_user_id and p.gender_identity is not null) as gender_set,
      exists (select 1 from app.profile_preferences r where r.user_id = p_user_id) as interested_in_set,
      exists (select 1 from d where d.intent is not null) as looking_for_set,
      exists (select 1 from app.user_location_cells l where l.user_id = p_user_id) as location_set,
      exists (select 1 from d where d.height_cm is not null) as height_set,
      exists (select 1 from d where d.smoking is not null) as smoking_set,
      exists (select 1 from d where d.drinking is not null) as drinking_set,
      exists (select 1 from d where d.cannabis is not null) as cannabis_set
  )
  select f.*, (f.name_set and f.age_set and f.gender_set and f.interested_in_set and f.looking_for_set
               and f.location_set and f.height_set and f.smoking_set and f.drinking_set and f.cannabis_set)
    from f;
$$;
comment on function app.profile_essentials(uuid) is
  'The ten profile essentials (owner 2026-12-10; height and lifestyle added by CR-082), each a server fact, and whether '
  'all are met. Mandatory to provide, never to show.';
revoke all on function app.profile_essentials(uuid) from public, anon, authenticated;

commit;
