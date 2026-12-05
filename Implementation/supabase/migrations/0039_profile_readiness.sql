-- 0039_profile_readiness.sql
--
-- Readiness has to include location, because without a cell nobody is reachable.
--
-- CR-040. Forward-only (rule 53): `app.profile_completeness` is not edited and
-- not dropped.
--
-- WHAT WAS WRONG WITH THE ANSWER. `app.profile_completeness` reports a profile,
-- three interests and an approved photo. A user who has all three and no
-- location cell is nonetheless **invisible in both directions**:
-- `app.within_distance` returns false for a user with no cell, so they appear in
-- nobody's feed and nobody appears in theirs. Telling them their profile is
-- complete and they are discoverable would be false, and it would be false in
-- the one direction that wastes their time — they would wait for a feed that
-- cannot arrive.
--
-- WHY NOT JUST CHANGE `profile_completeness`. Adding a column to a function's
-- returns-table needs a drop, which is destructive DDL and belongs in its own
-- migration behind its own authorization. More importantly 0036 made
-- `profile_completeness` the SUBJECT-side condition of `app.discovery_feed`, and
-- the subject half of the location requirement is already enforced there by the
-- distance filter itself. So this adds the fuller answer beside it.
--
-- AND WHY THEY CANNOT DRIFT. `app.profile_readiness` does not restate what
-- complete means — it calls `app.profile_completeness` and adds the location
-- term. There is still exactly one definition of three-interests-and-a-photo.

begin;

create or replace function app.profile_readiness(p_user_id uuid)
returns table (
  has_profile      boolean,
  interest_count   integer,
  approved_media   integer,
  pending_media    integer,
  -- Whether a cell is on file. NOT the cell, and not its resolution: a client
  -- that held its own cell index could compare it against a served band to
  -- narrow somebody else's position (D-M5-07 as modified).
  has_location     boolean,
  -- The 0036 definition, unchanged and not restated.
  profile_complete boolean,
  -- That, AND reachable. The name says which question it answers.
  is_ready         boolean
)
language sql
stable
security definer
set search_path = app, pg_temp
as $$
  select
    c.has_profile,
    c.interest_count,
    c.approved_media,
    c.pending_media,
    exists (select 1 from app.user_location_cells l where l.user_id = p_user_id),
    c.is_complete,
    c.is_complete
      and exists (select 1 from app.user_location_cells l where l.user_id = p_user_id)
    from app.profile_completeness(p_user_id) c;
$$;

comment on function app.profile_readiness is
  'CR-040. What a profile still needs before anybody can be shown it AND before
   it can reach anybody: app.profile_completeness, plus a location cell. Reports
   `has_location` as a fact and never the cell. Says nothing about age
   eligibility, which is a separate concept (rule 64).';

revoke all on function app.profile_readiness(uuid) from public, anon, authenticated;

commit;
