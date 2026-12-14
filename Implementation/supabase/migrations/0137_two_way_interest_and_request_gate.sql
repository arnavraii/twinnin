-- 0137 — two owner decisions (2026-12-10):
--
--   1. DISCOVER CHECKS "INTERESTED IN" BOTH WAYS (the recorded CR-079 finding). `app.discovery_feed` checked only the
--      viewer's preference against the subject's category; M0 10.3 requires both directions, and Game Now
--      (`app.game_now_compatible`) already does. Now the subject's preference must include the viewer's category too.
--      Age and distance stay one-directional in Discover, exactly as before (not part of this decision).
--
--   2. NO REQUEST UNTIL THE PROFILE ESSENTIALS ARE COMPLETE ("until the profile details is complete user can't send
--      request"). The six essentials, each a SERVER fact: a display name, a declared date of birth, a gender identity,
--      "Interested in" (a preferences row — none chosen is "everyone"), "Looking for", and a location cell (a fact,
--      never the cell). A REQUEST is what reaches a stranger: a Spark (`like` / `invite_to_play`) and joining Game Now.
--      Never gated: a pass, accepting or answering anything, invitations inside an existing match, chat, calls, date
--      plans, and EVERY safety path (block, report, resources, help, appeal, data rights).
--      The switch is VERSIONED, APPEND-ONLY POLICY DATA (`require_essentials_to_send`, v4) — never compiled in. This is
--      NOT a Discover gate: nobody is removed from Discover for a missing essential (policy v3 stands).
--      The refusal is SQLSTATE TWE01 `profile_essentials_incomplete` — about the caller's OWN profile, so it names it.
begin;

-- ---------------------------------------------------------------- 1. two-way "Interested in"
CREATE OR REPLACE FUNCTION app.discovery_feed(p_actor uuid, p_limit integer DEFAULT 20, p_at timestamp with time zone DEFAULT now())
 RETURNS TABLE(subject_id uuid, display_name text, birth_date date, bio text, distance_band text, effective_ceiling app.intensity_level, policy_a_id uuid, policy_a_version integer, policy_b_id uuid, policy_b_version integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'app', 'policy', 'pg_temp'
AS $function$
declare
  actor       app.users;
  actor_prefs app.profile_preferences;
  actor_prof  app.profiles;
begin
  select * into actor from app.users where id = p_actor;
  if actor.id is null then
    return;
  end if;

  select * into actor_prefs from app.profile_preferences where user_id = p_actor;
  if actor_prefs.user_id is null then
    return;
  end if;
  select * into actor_prof from app.profiles where user_id = p_actor;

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
     -- 0137: ...AND the subject's, about the actor (M0 10.3: "Interested in" holds BOTH ways, as Game Now already
     -- does). No preference stated is "everyone". An actor without a matching category is never assumed to fit a
     -- subject who chose specific categories (fails closed).
     and (coalesce(cardinality(sp.seeking_genders), 0) = 0
          or actor_prof.matching_category = any (sp.seeking_genders))
     and extract(year from age(p_at, p.birth_date))
           between actor_prefs.age_min and actor_prefs.age_max
     -- distance filter runs on the band the viewer never receives, so a subject who
     -- hides their distance is still filtered rather than excluded (D-M5-10)
     and app.within_distance(p_actor, u.id, actor_prefs.max_distance_km)
   order by u.id          -- deterministic; ranking is not an M6 deliverable
   limit greatest(1, least(p_limit, 50));
end;
$function$;

-- ---------------------------------------------------------------- 2. the essentials, as policy and as one function
alter table policy.profile_requirements add column require_essentials_to_send boolean not null default false;
insert into policy.profile_requirements
  (version, min_public_photos, min_answers, require_intent, require_essentials_to_send, approver, reason)
select 4, r.min_public_photos, r.min_answers, r.require_intent, true, 'product owner',
       'Owner, 2026-12-10: no request (Spark, Game Now) until the six profile essentials are complete. Discover '
       'visibility is unchanged (v3: "Looking for" prompted, not blocking).'
  from policy.profile_requirements r where r.version = 3;

-- THE one definition of the essentials. Each column is a fact; `complete` is all six.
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
      exists (select 1 from app.users u where u.id = p_user_id and u.declared_birth_date is not null) as age_set,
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
revoke all on function app.profile_essentials(uuid) from public, anon, authenticated;

-- May this person send a request? Yes where the current policy does not require the essentials; otherwise only with
-- all six. A missing policy row fails CLOSED.
create or replace function app.may_send_requests(p_user_id uuid)
returns boolean
language sql stable security definer set search_path = app, pg_temp
as $$
  select case
    when (select r.require_essentials_to_send from policy.profile_requirements r order by r.version desc limit 1)
         is not true
      then (select count(*) from policy.profile_requirements) > 0
    else (select e.complete from app.profile_essentials(p_user_id) e)
  end;
$$;
comment on function app.may_send_requests(uuid) is
  'Whether this person may send a request (Spark, Game Now) under the current policy. Fails closed without policy.';
revoke all on function app.may_send_requests(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- the two request paths
CREATE OR REPLACE FUNCTION app.record_discovery_decision(p_actor uuid, p_subject uuid, p_decision app.discovery_decision, p_at timestamp with time zone DEFAULT now())
 RETURNS TABLE(matched boolean, match_id uuid, effective_ceiling app.intensity_level)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'app', 'policy', 'pg_temp'
AS $function$
declare
  actor      app.users;
  pc         record;
  v_reverse  app.discovery_decision;
  v_lo       uuid;
  v_hi       uuid;
  v_match_id uuid;
  v_matched  boolean := false;
begin
  if p_actor = p_subject then
    raise exception 'a user may not decide on themselves'
      using errcode = 'check_violation';
  end if;

  -- 0137 (owner, 2026-12-10): a REQUEST to a stranger needs the sender's PROFILE ESSENTIALS, where the current policy
  -- says so. A pass is never a request and is never refused.
  if p_decision in ('like', 'invite_to_play') and not app.may_send_requests(p_actor) then
    raise exception 'profile_essentials_incomplete' using errcode = 'TWE01';
  end if;

  select * into actor from app.users where id = p_actor;

  -- Fails closed, and with the SAME shape a legitimate non-match returns. An actor who
  -- is not eligible gets `matched => false`, not a distinguishable error: a refusal
  -- that looks different from a decline leaks which accounts exist and which are gated
  -- (TDD E2 disclosure parity).
  if not app.pair_discoverable(p_actor, p_subject, p_at) then
    return query select false, null::uuid, null::app.intensity_level;
    return;
  end if;

  select * into pc from policy.pair_ceiling(
    actor.jurisdiction_code,
    (select jurisdiction_code from app.users where id = p_subject),
    'spicy', p_at);

  insert into app.discovery_decisions as d (
      actor_id, subject_id, decision, decided_at,
      policy_a_id, policy_a_version, policy_b_id, policy_b_version, effective_ceiling)
  values (
      p_actor, p_subject, p_decision, p_at,
      pc.policy_a_id, pc.policy_a_version, pc.policy_b_id, pc.policy_b_version,
      pc.effective_ceiling)
  on conflict (actor_id, subject_id) do update
    set decision = excluded.decision,
        decided_at = excluded.decided_at,
        policy_a_id = excluded.policy_a_id,
        policy_a_version = excluded.policy_a_version,
        policy_b_id = excluded.policy_b_id,
        policy_b_version = excluded.policy_b_version,
        effective_ceiling = excluded.effective_ceiling;

  -- A match needs a positive decision on BOTH sides. A pass never creates one, and a
  -- pass after a like does not retroactively create one either.
  if p_decision in ('like', 'invite_to_play') then
    select decision into v_reverse
      from app.discovery_decisions
     where actor_id = p_subject and subject_id = p_actor;

    if v_reverse in ('like', 'invite_to_play') then
      v_lo := least(p_actor, p_subject);
      v_hi := greatest(p_actor, p_subject);

      insert into app.matches (
          user_lo, user_hi, matched_at,
          policy_a_id, policy_a_version, policy_b_id, policy_b_version,
          effective_ceiling)
      values (
          v_lo, v_hi, p_at,
          pc.policy_a_id, pc.policy_a_version, pc.policy_b_id, pc.policy_b_version,
          pc.effective_ceiling)
      -- Concurrent mutual likes race here. The partial unique index is what makes the
      -- race safe; without `on conflict` one of the two callers would error on an
      -- outcome that is actually correct.
      on conflict (user_lo, user_hi) where ended_at is null do nothing
      returning id into v_match_id;

      if v_match_id is null then
        select id into v_match_id from app.matches
         where user_lo = v_lo and user_hi = v_hi and ended_at is null;
      else
        -- Audited in the same transaction as the state change (rule 44). Opaque ids
        -- only: no names, no profile content, no location (rule 50).
        perform app.audit_write(
          p_event_type     => 'match.created',
          p_subject_type   => 'match',
          p_subject_id     => v_match_id::text,
          p_actor_type     => 'service'::audit.actor_type,
          p_actor_id       => p_actor,
          p_after          => jsonb_build_object(
                                'user_lo', v_lo,
                                'user_hi', v_hi,
                                'effective_ceiling', pc.effective_ceiling),
          p_policy_id      => pc.policy_a_id,
          p_policy_version => pc.policy_a_version);
      end if;

      v_matched := true;
    end if;
  end if;

  return query select v_matched, v_match_id, pc.effective_ceiling;
end;
$function$;

CREATE OR REPLACE FUNCTION app.game_now_enter(p_user uuid, p_game app.game_type)
 RETURNS TABLE(state text, pairing_id uuid, game_type app.game_type, counterparty_name text, decided boolean, session_id uuid)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'app', 'policy', 'pg_temp'
AS $function$
#variable_conflict use_column
declare v_set policy.game_now_settings; v_other app.game_now_pool; v_lo uuid; v_hi uuid; v_now timestamptz := clock_timestamp();
begin
  if not app.is_interactive(p_user) then
    raise exception 'not interactive' using errcode = 'insufficient_privilege';
  end if;
  -- 0137: joining Game Now asks to be paired with a stranger — a request, so it needs the profile essentials too.
  if not app.may_send_requests(p_user) then
    raise exception 'profile_essentials_incomplete' using errcode = 'TWE01';
  end if;
  -- One pairing at a time: an open one is returned as it stands.
  if exists (select 1 from app.game_now_pairings g where p_user in (g.user_lo, g.user_hi) and g.state = 'open'
               and g.decide_by > now()) then
    return query select * from app.game_now_status(p_user);
    return;
  end if;

  select * into v_set from policy.game_now_settings;
  delete from app.game_now_pool where expires_at <= now();
  insert into app.game_now_pool (user_id, game_type, entered_at, expires_at)
  values (p_user, p_game, v_now, v_now + make_interval(mins => v_set.pool_minutes))
  on conflict (user_id) do update set game_type = excluded.game_type, entered_at = excluded.entered_at,
                                      expires_at = excluded.expires_at;

  -- Whoever has waited longest and fits, both ways. Locked so two joiners never take the same person.
  select * into v_other from app.game_now_pool o
   where o.user_id <> p_user and o.expires_at > now() and app.game_now_compatible(p_user, o.user_id)
   order by o.entered_at
   limit 1
   for update skip locked;

  if v_other.user_id is not null then
    v_lo := least(p_user, v_other.user_id);
    v_hi := greatest(p_user, v_other.user_id);
    delete from app.game_now_pool where user_id in (p_user, v_other.user_id);
    -- The game is the one the person who waited longer asked for; the card names it and either may decline.
    insert into app.game_now_pairings (user_lo, user_hi, game_type, decide_by)
    values (v_lo, v_hi, v_other.game_type, now() + make_interval(secs => v_set.decide_seconds));
  end if;

  return query select * from app.game_now_status(p_user);
end;
$function$;

commit;
