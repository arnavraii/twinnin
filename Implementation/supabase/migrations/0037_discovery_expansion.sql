-- 0037_discovery_expansion.sql
--
-- A feed that widens instead of reporting nothing, and the first server-side
-- caller of location that is not a test fixture.
--
-- CR-040. FDD E2 / TDD E4 / rule 43 / rule 51 / D-M5-07.
--
-- WHY THIS EXISTS. `app.discovery_feed` filters on the actor's stated
-- `max_distance_km` and returns the empty set when nothing is inside it. At
-- launch density that is the common case, not the edge case
-- (M6-D-M5-07-Density-Study: no resolution fixes rural), and the client turned
-- it into a sentence telling the person there is nobody — which reads as a
-- verdict on them and asks them to fix something the server can fix.
--
-- WHAT WIDENING IS ALLOWED TO DO, AND WHAT IT IS NOT. `max_distance_km` is a
-- filter the user set, so widening past it is overriding a stated preference.
-- It is permitted **only when nothing closer exists**, and a candidate beyond
-- the stated distance is never passed off as nearby: `beyond_preference` is
-- returned per candidate so the surface can say so even where the subject has
-- set `hide_distance` and therefore has no band. The band itself is unchanged
-- and is still computed from the cell, never from a precise distance.
--
-- EXPAND / CONTRACT (rule 53). `app.discovery_feed` is NOT altered and NOT
-- dropped: changing its return type would need a drop, which is destructive DDL
-- and belongs in its own migration behind its own authorization. This adds two
-- functions beside it. The old one is removed by a later contract migration
-- once nothing calls it.
--
-- THE LADDER IS DATA (rule 51). Radii are rows, not literals in a query. A
-- future change of launch geography is a configuration change.

begin;

-- ---------------------------------------------------------------- the ladder
-- A check constraint may not contain a subquery, so "ascending" is a named
-- immutable predicate rather than an inline one. Naming it is no loss: the
-- constraint now reads as the property it enforces.
create or replace function app.array_is_ascending(p_values smallint[])
returns boolean
language sql
immutable
as $$
  select p_values = (select array_agg(v order by v) from unnest(p_values) as v);
$$;

comment on function app.array_is_ascending is
  'True when the array is sorted ascending. Exists because a check constraint
   cannot contain a subquery (CR-040).';

create table app.discovery_expansion_configs (
  id          smallint primary key generated always as identity,
  label       text not null unique,
  -- Absolute radii in km, tried in order, AFTER the user's own preference.
  -- The last element is the ceiling: the feed never looks further than this.
  ladder_km   smallint[] not null,
  active      boolean not null default false,
  created_at  timestamptz not null default now(),
  note        text,

  constraint ladder_not_empty  check (cardinality(ladder_km) > 0),
  constraint ladder_positive   check (ladder_km[1] > 0),
  -- Ascending, so "the last element is the ceiling" is true by construction.
  constraint ladder_ascending  check (app.array_is_ascending(ladder_km))
);

comment on table app.discovery_expansion_configs is
  'CR-040. The radii the feed widens through when nothing is inside a user''s
   stated distance. Data, never literals in a query (rule 51). Exactly one row
   is active. The last ladder element is the ceiling.';

create unique index discovery_expansion_one_active
  on app.discovery_expansion_configs (active) where active;

-- RLS on, and deliberately NO policy and no grant: how far the product is
-- willing to widen a search is operational configuration, not client surface,
-- and `policy`-like internals are internal at any grant level (rule 73). The
-- client learns the radius that produced its feed from `searched_km`, which is
-- about its own search and names nobody.
alter table app.discovery_expansion_configs enable row level security;

-- Initial configuration. Chosen to reach the next population centre in the
-- geographies M0 locks, not tuned on evidence — there is none yet.
insert into app.discovery_expansion_configs (label, ladder_km, active, note)
values ('initial-launch-ladder', '{150,400,1000,3000}', true,
        'Initial CR-040 configuration. 3000 km reaches across either country, so
         the ceiling is effectively national rather than a silent global search.
         Not validated against engagement evidence; revisit with real density.');

-- ---------------------------------------------------------------- candidates at a radius
-- The whole candidate query, once, parameterised by radius. Factored out so the
-- widening loop below cannot drift from the rules it is widening.
create or replace function app.discovery_candidates(
  p_actor  uuid,
  p_max_km smallint,
  p_limit  integer default 20,
  p_at     timestamptz default now()
)
returns table (
  subject_id        uuid,
  display_name      text,
  birth_date        date,
  bio               text,
  distance_band     text,
  effective_ceiling app.intensity_level,
  policy_a_id       uuid,
  policy_a_version  integer,
  policy_b_id       uuid,
  policy_b_version  integer
)
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $$
declare
  actor       app.users;
  actor_prefs app.profile_preferences;
begin
  select * into actor from app.users where id = p_actor;
  if actor.id is null then
    return;
  end if;

  select * into actor_prefs from app.profile_preferences where user_id = p_actor;
  if actor_prefs.user_id is null then
    return;
  end if;

  return query
    select
      u.id,
      p.display_name,
      p.birth_date,
      p.bio,
      case when sp.hide_distance then null
           else app.distance_band_between(p_actor, u.id)
      end,
      pc.effective_ceiling,
      pc.policy_a_id, pc.policy_a_version,
      pc.policy_b_id, pc.policy_b_version
    from app.users u
    join app.profiles p on p.user_id = u.id
    left join app.profile_preferences sp on sp.user_id = u.id
    cross join lateral policy.pair_ceiling(
      actor.jurisdiction_code, u.jurisdiction_code, 'spicy', p_at) pc
   where u.id <> p_actor
     and app.pair_discoverable(p_actor, u.id, p_at)
     -- the subject's profile is finished: three interests and an APPROVED photo
     and (select c.is_complete from app.profile_completeness(u.id) c)
     and not exists (
       select 1 from app.discovery_decisions d
        where d.actor_id = p_actor and d.subject_id = u.id)
     and (cardinality(actor_prefs.seeking_genders) = 0
          or p.matching_category = any (actor_prefs.seeking_genders))
     and extract(year from age(p_at, p.birth_date))
           between actor_prefs.age_min and actor_prefs.age_max
     -- THE ONLY PARAMETERISED FILTER. Everything above is a rule and does not
     -- widen: widening relaxes distance, never eligibility, never a ceiling,
     -- never gender or age, and never an already-decided pairing.
     and app.within_distance(p_actor, u.id, p_max_km)
   order by u.id
   limit greatest(1, least(p_limit, 50));
end;
$$;

comment on function app.discovery_candidates is
  'Candidates for this actor at a GIVEN radius. Identical in every other respect
   to the rules app.discovery_feed applies. Widening relaxes distance and
   nothing else.';

revoke all on function app.discovery_candidates from public, anon, authenticated;

-- ---------------------------------------------------------------- the widening feed
create or replace function app.discovery_feed_expanding(
  p_actor uuid,
  p_limit integer default 20,
  p_at    timestamptz default now()
)
returns table (
  subject_id        uuid,
  display_name      text,
  birth_date        date,
  bio               text,
  distance_band     text,
  effective_ceiling app.intensity_level,
  policy_a_id       uuid,
  policy_a_version  integer,
  policy_b_id       uuid,
  policy_b_version  integer,
  -- TRUE where this candidate is outside the distance the actor asked for.
  -- The surface must be able to say so even when the subject hides their band.
  beyond_preference boolean,
  -- The radius that produced this result, so a caller can tell "nothing nearby,
  -- here is further out" from "here is what you asked for". Kilometres of the
  -- ACTOR'S OWN search radius — not a distance to anybody.
  searched_km       smallint
)
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $$
declare
  v_prefs  app.profile_preferences;
  v_ladder smallint[];
  v_radius smallint;
  v_found  integer;
begin
  select * into v_prefs from app.profile_preferences where user_id = p_actor;
  if v_prefs.user_id is null then
    return;
  end if;

  select ladder_km into v_ladder
    from app.discovery_expansion_configs where active;
  -- No ladder configured is not a licence to search the planet. Without a
  -- configuration the feed behaves exactly as it did before CR-040.
  v_ladder := coalesce(v_ladder, array[]::smallint[]);

  -- THE USER'S OWN DISTANCE FIRST, ALWAYS. Widening is a fallback, never a
  -- default: somebody with candidates next door is never shown a stranger
  -- three provinces away.
  v_radius := v_prefs.max_distance_km;

  loop
    select count(*)::integer into v_found
      from app.discovery_candidates(p_actor, v_radius, p_limit, p_at);

    if v_found > 0 then
      return query
        select c.*,
               -- The actor asked for v_prefs.max_distance_km. Asked per
               -- candidate rather than per pass, so the flag is about this
               -- person and not about which rung they turned up on.
               not app.within_distance(
                     p_actor, c.subject_id, v_prefs.max_distance_km),
               v_radius
          from app.discovery_candidates(p_actor, v_radius, p_limit, p_at) c;
      return;
    end if;

    -- Next rung strictly beyond where we have already looked, so a ladder entry
    -- below the user's own preference is skipped rather than re-searched.
    select min(k) into v_radius
      from unnest(v_ladder) as k
     where k > v_radius;

    exit when v_radius is null;   -- ceiling reached: there is genuinely nobody
  end loop;
end;
$$;

comment on function app.discovery_feed_expanding is
  'CR-040. The actor''s stated distance first; only if that finds nobody does it
   widen through the configured ladder to the ceiling. Returns beyond_preference
   per candidate so a distant match is never passed off as a near one. Reaching
   the ceiling with nothing is a real empty result — what the CLIENT must not do
   is tell the person there is nobody.';

revoke all on function app.discovery_feed_expanding from public, anon, authenticated;

commit;
