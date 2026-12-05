-- 0036_discovery_requires_profile.sql
--
-- A profile reaches the feed only once it is a profile somebody can look at.
--
-- THE GAP THIS CLOSES. `app.discovery_feed` required eligibility, a release
-- state permitting discovery, mutual preferences and distance — but not that the
-- subject had finished building a profile. `app.profile_completeness` existed
-- and the client read it, so a half-built account was hidden from Discover **by
-- the client's own good manners**. That is not a control (rule 6): any client
-- that skipped the check, or any future surface that forgot it, would show a
-- stranger a profile with no photo and no interests.
--
-- WHAT COMPLETE MEANS HERE is exactly what `app.profile_completeness` already
-- says, and this migration does not restate it: a profile row, at least three
-- interests (M1 §3), and **at least one APPROVED photo**. The last one is the
-- part that matters for safety — an unreviewed photo reaching a stranger is the
-- failure the review state exists to prevent, and until now the only thing
-- standing in its way was that the client did not ask for it.
--
-- BOTH DIRECTIONS. The requirement is on the SUBJECT, because that is whose
-- profile is being shown. The actor's own completeness is not checked here: a
-- person part-way through building their profile may still look, and gating
-- that would make Discover a reward for finishing rather than the thing they
-- came for. Eligibility is still required of both (rule 14, `pair_discoverable`).
--
-- Forward-only (rule 53). `create or replace` on the function; no table or
-- column is touched, so nothing here is destructive.

begin;

create or replace function app.discovery_feed(
  p_actor uuid,
  p_limit integer default 20,
  p_at    timestamptz default now()
)
-- The signature is UNCHANGED from 0019, deliberately: this migration adds one
-- condition and nothing else. Altering the shape would make every caller a
-- thing to re-check, which is not what is being changed.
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
     -- THE SUBJECT'S PROFILE IS FINISHED. Three interests and an APPROVED
     -- photo, decided by the same function the client reads so the two can
     -- never disagree about what complete means.
     and (select c.is_complete from app.profile_completeness(u.id) c)
     -- already decided on, in either direction that ends the pairing
     and not exists (
       select 1 from app.discovery_decisions d
        where d.actor_id = p_actor and d.subject_id = u.id)
     -- the actor's stated preferences
     and (cardinality(actor_prefs.seeking_genders) = 0
          or p.matching_category = any (actor_prefs.seeking_genders))
     and extract(year from age(p_at, p.birth_date))
           between actor_prefs.age_min and actor_prefs.age_max
     -- distance filter runs on the band the viewer never receives, so a subject who
     -- hides their distance is still filtered rather than excluded (D-M5-10)
     and app.within_distance(p_actor, u.id, actor_prefs.max_distance_km)
   order by u.id          -- deterministic; ranking is not an M6 deliverable
   limit greatest(1, least(p_limit, 50));
end;
$$;

comment on function app.discovery_feed is
  'Candidates for this actor. Requires, of the SUBJECT: eligibility, a release
   state permitting discovery, mutual preference and distance — and a COMPLETE
   profile, meaning three interests and at least one approved photo. The actor''s
   own completeness is deliberately not required: somebody part-way through
   building a profile may still look.';

revoke all on function app.discovery_feed from public, anon, authenticated;

commit;
