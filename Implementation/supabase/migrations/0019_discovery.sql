-- 0019 — Discovery.
--
-- M6. Candidate selection, and the controls that govern it.
--
-- Four rules this migration exists to hold:
--
--   * **Age eligibility is the gate** (rule 63). A candidate who is not `eligible` is
--     invisible, and an asker who is not `eligible` gets no feed. Both directions.
--   * **Distance is a band computed from the cell** (rule 43). No coordinate, no cell
--     index and no metre value leaves the domain layer — only an i18n band key.
--   * **Per-pair rules take the stricter of the two** (rule 11). The ceiling shown with a
--     candidate is `policy.pair_ceiling()`, never the asker's own.
--   * **Every policy-derived decision records its policy version** (rule 45). A feed row
--     carries both policies, because a cross-border pair is derived from two.
--
-- Purpose: discovery. Retention class: derived, no independent retention — these rows are
-- deleted with their user and hold no personal data beyond the user reference.


begin;

-- ---------------------------------------------------------------- D-M5-10
-- "Hide my distance entirely" — the control deferred to M6 at the M5 gate.
--
-- Decided here as: a per-user boolean that suppresses the band for OTHER viewers, and
-- does not remove the user from distance-filtered results. Removing them from filtering
-- would make the control a visibility penalty, which is how a privacy control stops being
-- used; and leaving them in while hiding the number is exactly the minimisation posture
-- FDD E2 already takes with banding.
alter table app.profile_preferences
  add column if not exists hide_distance boolean not null default false;

comment on column app.profile_preferences.hide_distance is
  'D-M5-10, decided at M6. Suppresses the distance BAND shown to other viewers. It does
   NOT remove the user from distance-filtered results: a privacy control that costs reach
   is a control people switch off. The filter runs server-side on a band the viewer never
   receives.';

-- ---------------------------------------------------------------- decisions
create type app.discovery_decision as enum ('pass', 'like', 'invite_to_play');

comment on type app.discovery_decision is
  'DS-01 offers three actions (M2-Surface-Language §1): Pass, Like, Invite to play.
   Invite is its own decision rather than a like with a flag, because it carries a
   different intent and the Play tab reads it.';

create table app.discovery_decisions (
  actor_id    uuid not null references app.users(id) on delete cascade,
  subject_id  uuid not null references app.users(id) on delete cascade,
  decision    app.discovery_decision not null,
  decided_at  timestamptz not null default now(),

  -- rule 45: the pair ceiling shown at decision time was derived from two policies.
  policy_a_id      uuid not null,
  policy_a_version integer not null,
  policy_b_id      uuid not null,
  policy_b_version integer not null,
  effective_ceiling app.intensity_level not null,

  primary key (actor_id, subject_id),
  constraint discovery_no_self check (actor_id <> subject_id)
);

comment on table app.discovery_decisions is
  'One row per (actor, subject). A decision is replaced, never duplicated — the primary
   key is the dedupe. Purpose: discovery. Retention: deleted with either user.';

-- The feed query''s hot path: "subjects this actor has already decided on".
create index discovery_decisions_actor_idx
  on app.discovery_decisions (actor_id, subject_id);
-- The match check''s path: "did this subject already like the actor back?"
create index discovery_decisions_subject_idx
  on app.discovery_decisions (subject_id, actor_id)
  where decision in ('like', 'invite_to_play');

-- ---------------------------------------------------------------- release capability
-- M0 7.2 says release state gates registration and discovery, but nothing yet says WHICH
-- states permit discovery. Rule 7 forbids answering that with a conditional in code, so
-- it is a policy table — and a state absent from it does not permit discovery, which is
-- the fail-closed direction.
create table policy.release_state_capabilities (
  release_state       app.release_state primary key,
  discovery_permitted boolean not null,
  registration_permitted boolean not null,
  note                text not null
);

insert into policy.release_state_capabilities
  (release_state, discovery_permitted, registration_permitted, note) values
  ('dev',         true,  true,
   'Non-production only. Synthetic fixtures; discovery is permitted so the feed can be
    exercised at all. Production provisioning is prohibited (rule 3), so this row cannot
    describe real users.'),
  ('internal',    true,  false,
   'Internal testers already hold accounts; discovery among them is the point.'),
  ('closed_beta', true,  true,  'Invited cohort, discovery within the cohort.'),
  ('public',      true,  true,  'Open.');

comment on table policy.release_state_capabilities is
  'What a release state permits. Jurisdictional and lifecycle difference is DATA, not a
   conditional on state in application code (rule 7). A state missing from this table
   permits nothing — discovery fails closed.';

alter table policy.release_state_capabilities enable row level security;
-- No policy, no grant: readable only through the domain layer''s definer functions.

-- ---------------------------------------------------------------- distance filter
-- Defined before the feed that calls it, so the dependency reads in one direction.
create or replace function app.within_distance(
  p_a uuid,
  p_b uuid,
  p_max_km smallint
)
returns boolean
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $$
declare
  a app.user_location_cells;
  b app.user_location_cells;
  v_cfg app.location_cell_configs;
  v_dist_m double precision;
begin
  select * into a from app.user_location_cells where user_id = p_a;
  select * into b from app.user_location_cells where user_id = p_b;

  -- Unknown position is not a match. Serving someone whose distance we cannot
  -- establish would quietly ignore the filter the user set.
  if a.user_id is null or b.user_id is null then
    return false;
  end if;
  if a.config_id <> b.config_id then
    return false;  -- mid-reconfiguration; refuse rather than compare resolutions
  end if;

  select * into v_cfg from app.location_cell_configs where id = a.config_id;

  v_dist_m := sqrt(
      power((a.cell_lat_idx - b.cell_lat_idx) * v_cfg.resolution_m, 2) +
      power((a.cell_lon_idx - b.cell_lon_idx) * v_cfg.resolution_m, 2)
  );

  return v_dist_m <= (p_max_km::double precision * 1000.0);
end;
$$;

revoke all on function app.within_distance from public, anon, authenticated;

comment on function app.within_distance is
  'Server-side distance filter on cell centres. The computed metre value NEVER leaves
   this function — callers receive a boolean, and viewers receive a band key. Returns
   false on unknown position rather than passing the filter.';

-- ---------------------------------------------------------------- cross-border eligibility
-- M0 9.2. Whether two users may be shown to each other at all.
--
-- Distinct from the content ceiling: a pair can be mutually discoverable while their
-- effective ceiling is Icebreaker. Conflating the two would silently hide people rather
-- than restraining what they can do together.
create or replace function app.pair_discoverable(
  p_a uuid,
  p_b uuid,
  p_at timestamptz default now()
)
returns boolean
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $$
declare
  a app.users;
  b app.users;
  ra policy.resolved;
  rb policy.resolved;
begin
  select * into a from app.users where id = p_a;
  select * into b from app.users where id = p_b;

  if a.id is null or b.id is null then
    return false;  -- fails closed
  end if;

  -- Rule 63, both directions. An ineligible account is inert AND invisible.
  if a.age_eligibility_state <> 'eligible' or b.age_eligibility_state <> 'eligible' then
    return false;
  end if;

  if a.deleted_at is not null or b.deleted_at is not null then
    return false;
  end if;

  ra := policy.resolve(a.jurisdiction_code, p_at);
  rb := policy.resolve(b.jurisdiction_code, p_at);

  -- A jurisdiction whose release state does not permit discovery hides its users from
  -- everyone, including from each other. Release state is per-jurisdiction, not global
  -- (M0 7.2), and which states permit discovery is policy data, not a conditional here.
  if not exists (
        select 1 from policy.release_state_capabilities c
         where c.release_state = ra.release_state and c.discovery_permitted)
     or not exists (
        select 1 from policy.release_state_capabilities c
         where c.release_state = rb.release_state and c.discovery_permitted) then
    return false;
  end if;

  return true;
end;
$$;

revoke all on function app.pair_discoverable from public, anon, authenticated;

comment on function app.pair_discoverable is
  'M0 9.2 cross-border eligibility. Fails closed on an unknown user, an ineligible user
   on EITHER side, a deleted user, or a jurisdiction not open for discovery. Deliberately
   separate from the content ceiling: a discoverable pair may still be held at Icebreaker,
   and conflating the two would hide people instead of restraining them.';

-- ---------------------------------------------------------------- the feed
create or replace function app.discovery_feed(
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

  -- The asker must be eligible too. An ineligible account browsing a feed would be
  -- "inert" in name only (rule 63).
  if actor.id is null or actor.age_eligibility_state <> 'eligible'
     or actor.deleted_at is not null then
    return;  -- empty, not an error: existence parity (TDD E2)
  end if;

  select * into actor_prefs from app.profile_preferences where user_id = p_actor;
  if actor_prefs.user_id is null then
    return;  -- no preferences set yet; nothing to serve
  end if;

  return query
  select
      u.id,
      p.display_name,
      p.birth_date,
      p.bio,
      -- The subject's own choice suppresses the band for this viewer (D-M5-10).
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

revoke all on function app.discovery_feed from public, anon, authenticated;

comment on function app.discovery_feed is
  'Returns candidates with a BAND, never a distance, a coordinate or a cell index
   (rule 43). Carries both policy versions because a cross-border pair decision is
   derived from two (rule 45). Returns empty rather than erroring for an ineligible
   asker, so a refusal is shaped like an empty feed (TDD E2).';

-- ---------------------------------------------------------------- RLS
alter table app.discovery_decisions enable row level security;

-- Defence in depth only (rule 42). The domain layer is the sole writer; there is no
-- insert or update policy here at all, so even a correct-looking client write fails.
create policy discovery_decisions_select_own on app.discovery_decisions
  for select to authenticated using (actor_id = app.current_user_id());

grant select on app.discovery_decisions to authenticated;

commit;
