-- 0110_game_now.sql — functional completion (2026-11-25). FDD 5.5, M0 S2 ("baseline only"), M1 PL-04..PL-07,
-- PL-10, FDD 5.9 / rule 29 on private decisions.
--
-- FOUND IN THE AUDIT: no pool, no pairing, no player-found card. FDD §9 criterion 2 names "match OR enter Game Now".
--
-- BASELINE ONLY (M0 S2): an availability pool, an eligibility filter, an accept/decline card. No ranking, no queue
-- prioritisation, no wait-time prediction.
--
-- ELIGIBILITY is never weaker than discovery's: a pair may be paired only if EACH could be shown the other in Discover
-- (app.pair_discoverable both ways: eligibility, release state, blocks, restrictions), both profiles are complete,
-- each person's stated preferences and distance admit the other, neither has passed on the other, and they are not
-- already playing. Rule 63: an account that is not interactive never enters the pool.
--
-- PRIVACY OF THE CARD (rule 29, PL-10 non-attributing). Accepting and declining are private. The pairing STARTS only on
-- two accepts, revealed at once (a mutual outcome is not a disclosure). Anything else — a decline, two declines, no
-- answer — is revealed as ONE `closed` state and ONLY when the fixed decision window ends, so the time until "it
-- didn't start" never says whether, or when, the other person declined.
--
-- PROVISIONAL CONFIGURATION, never compiled in: the pool lifetime, the decision window and how long a pair that did
-- not start is kept apart. `policy.game_now_settings`, with a review-due marker; listed for the product owner.
--
-- ORDERING uses clock_timestamp(), not now(): "the latest pairing" and "a pool entry newer than it" must be strict
-- even when both happen inside one transaction, where now() is constant.
--
-- A Game Now session is an ordinary game session with no match (`match_id` null): every new pairing starts at
-- Icebreaker (rule 15) and the same round construction, Keep Talking and connection paths apply.

begin;

create table policy.game_now_settings (
  id                 boolean primary key default true check (id),
  pool_minutes       smallint not null check (pool_minutes between 1 and 120),
  decide_seconds     smallint not null check (decide_seconds between 10 and 600),
  repeat_block_hours smallint not null check (repeat_block_hours between 0 and 720),
  provisional        boolean  not null,
  review_due         date     not null,
  decision_ref       text     not null
);
comment on table policy.game_now_settings is
  'Game Now timings (FDD 5.5). PROVISIONAL: the approved documents do not fix them. One row.';
insert into policy.game_now_settings (pool_minutes, decide_seconds, repeat_block_hours, provisional, review_due, decision_ref)
values (10, 45, 24, true, date '2027-01-31', 'M11H functional completion 2026-11-25 — provisional, for product-owner review');

create table app.game_now_pool (
  user_id    uuid primary key references app.users (id) on delete cascade,
  game_type  app.game_type not null,
  entered_at timestamptz not null default clock_timestamp(),
  expires_at timestamptz not null,
  constraint game_now_pool_expiry check (expires_at > entered_at)
);
comment on table app.game_now_pool is
  'PL-04. Who is available to play right now, and which game they asked for. Presence only: no location, no ranking.
   A row expires; nothing here is history.';

create type app.game_now_state as enum ('open', 'started', 'closed');

create table app.game_now_pairings (
  id          uuid primary key default gen_random_uuid(),
  user_lo     uuid not null references app.users (id) on delete cascade,
  user_hi     uuid not null references app.users (id) on delete cascade,
  game_type   app.game_type not null,
  created_at  timestamptz not null default clock_timestamp(),
  decide_by   timestamptz not null,
  lo_accept   boolean null,
  hi_accept   boolean null,
  state       app.game_now_state not null default 'open',
  session_id  uuid null references app.game_sessions (id) on delete set null,
  constraint game_now_pairings_ordered check (user_lo < user_hi),
  constraint game_now_pairings_started check (state <> 'started' or session_id is not null)
);
create index game_now_pairings_lo on app.game_now_pairings (user_lo, created_at desc);
create index game_now_pairings_hi on app.game_now_pairings (user_hi, created_at desc);
comment on table app.game_now_pairings is
  'PL-06. A proposed pairing and each person''s PRIVATE accept/decline. Started only on two accepts; otherwise
   closed, revealed only at decide_by (rule 29).';

alter table app.game_now_pool enable row level security;
create policy game_now_pool_select_own on app.game_now_pool for select to authenticated
  using (user_id = app.current_user_id());
alter table app.game_now_pairings enable row level security;
create policy game_now_pairings_select_own on app.game_now_pairings for select to authenticated
  using (app.current_user_id() in (user_lo, user_hi));
revoke all on app.game_now_pool, app.game_now_pairings from anon, authenticated;

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, disposition) values
  ('policy.game_now_settings', false, 'none', null, 'Game Now timings', 'not_applicable');
insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, on_user_delete, disposition) values
  ('app.game_now_pool', true, 'user', 'match_and_game', 'who is available to play right now (FDD 5.5)', 'cascade', 'pending_policy'),
  ('app.game_now_pairings', true, 'shared', 'match_and_game', 'a proposed Game Now pairing and each person''s private answer',
   'cascade', 'pending_policy');
insert into privacy.export_rules (table_name, mode, own_filter, columns, reason) values
  ('app.game_now_pool', 'own_rows', 't.user_id = $1', array['game_type', 'entered_at', 'expires_at'],
   'their own availability only'),
  ('app.game_now_pairings', 'own_rows', '$1 in (t.user_lo, t.user_hi)', array['game_type', 'created_at', 'state'],
   'that a pairing was proposed and how it ended; never the other person''s id or answer');

-- ---------------------------------------------------------------- eligibility
create or replace function app.game_now_compatible(p_a uuid, p_b uuid)
returns boolean
language sql stable
security definer
set search_path = app, policy, pg_temp
as $fn$
  select p_a <> p_b
     and app.pair_discoverable(p_a, p_b, now())
     and app.pair_discoverable(p_b, p_a, now())
     and (select c.is_complete from app.profile_completeness(p_a) c)
     and (select c.is_complete from app.profile_completeness(p_b) c)
     and not exists (select 1 from app.discovery_decisions d
                      where d.decision = 'pass'
                        and ((d.actor_id = p_a and d.subject_id = p_b) or (d.actor_id = p_b and d.subject_id = p_a)))
     and not exists (select 1 from app.game_sessions s
                      where s.status = 'active' and s.user_lo = least(p_a, p_b) and s.user_hi = greatest(p_a, p_b))
     and not exists (select 1 from app.game_now_pairings g, policy.game_now_settings st
                      where g.user_lo = least(p_a, p_b) and g.user_hi = greatest(p_a, p_b) and g.state <> 'started'
                        and g.created_at > now() - make_interval(hours => st.repeat_block_hours))
     and exists (
       select 1
         from app.profile_preferences pa, app.profile_preferences pb, app.profiles fa, app.profiles fb
        where pa.user_id = p_a and pb.user_id = p_b and fa.user_id = p_a and fb.user_id = p_b
          and (cardinality(pa.seeking_genders) = 0 or fb.matching_category = any (pa.seeking_genders))
          and (cardinality(pb.seeking_genders) = 0 or fa.matching_category = any (pb.seeking_genders))
          and extract(year from age(now(), fb.birth_date)) between pa.age_min and pa.age_max
          and extract(year from age(now(), fa.birth_date)) between pb.age_min and pb.age_max
          and app.within_distance(p_a, p_b, pa.max_distance_km)
          and app.within_distance(p_b, p_a, pb.max_distance_km));
$fn$;
revoke all on function app.game_now_compatible(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- session creation (rule 15)
create or replace function app.game_now_start_session(p_pairing app.game_now_pairings)
returns uuid
language plpgsql volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare v_pc record; v_reach app.intensity_level; v_session uuid;
begin
  select * into v_pc from policy.pair_ceiling(
    (select jurisdiction_code from app.users where id = p_pairing.user_lo),
    (select jurisdiction_code from app.users where id = p_pairing.user_hi));
  if v_pc.effective_ceiling is null then
    raise exception 'no pair ceiling in force' using errcode = 'no_data_found';
  end if;
  select least(v_pc.effective_ceiling,
               (select comfort_ceiling from app.users where id = p_pairing.user_lo),
               (select comfort_ceiling from app.users where id = p_pairing.user_hi)) into v_reach;
  insert into app.game_sessions (game_type, user_lo, user_hi, match_id, intensity_level, reachable_ceiling,
                                 policy_a_id, policy_a_version, policy_b_id, policy_b_version)
  values (p_pairing.game_type, p_pairing.user_lo, p_pairing.user_hi, null, 'icebreaker', v_reach,
          v_pc.policy_a_id, v_pc.policy_a_version, v_pc.policy_b_id, v_pc.policy_b_version)
  returning id into v_session;
  return v_session;
end;
$fn$;
revoke all on function app.game_now_start_session(app.game_now_pairings) from public, anon, authenticated;

-- ---------------------------------------------------------------- the caller's state
-- One row, about the caller only. `closed` is shown only after decide_by, whatever happened before it.
create or replace function app.game_now_status(p_user uuid)
returns table (state text, pairing_id uuid, game_type app.game_type, counterparty_name text,
               decided boolean, session_id uuid)
language plpgsql volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
#variable_conflict use_column
declare v_p app.game_now_pairings; v_pool app.game_now_pool; v_other uuid; v_mine boolean;
begin
  -- The caller's most recent pairing, if it is recent enough to still be the thing on their screen.
  select * into v_p from app.game_now_pairings g
   where p_user in (g.user_lo, g.user_hi) and g.created_at > now() - interval '15 minutes'
   order by g.created_at desc limit 1;
  select * into v_pool from app.game_now_pool where user_id = p_user;

  if v_p.id is not null and v_p.state = 'open' and v_p.decide_by <= now() then
    -- The window is over: the outcome is now `closed` for both alike, whatever was answered.
    update app.game_now_pairings set state = 'closed' where id = v_p.id and state = 'open';
    v_p.state := 'closed';
  end if;

  if v_p.id is not null and v_p.state = 'open' then
    v_other := case when p_user = v_p.user_lo then v_p.user_hi else v_p.user_lo end;
    v_mine  := case when p_user = v_p.user_lo then v_p.lo_accept else v_p.hi_accept end;
    -- Before the window ends the caller sees only their OWN decision, never the other's.
    return query select case when v_mine is null then 'found' else 'decided' end, v_p.id, v_p.game_type,
                        (select display_name from app.profiles where user_id = v_other), v_mine is not null, null::uuid;
    return;
  end if;

  -- A pool entry NEWER than the last pairing is what the caller is doing now ("try again").
  if v_pool.user_id is not null and (v_p.id is null or v_pool.entered_at > v_p.created_at) then
    if v_pool.expires_at <= now() then
      delete from app.game_now_pool where user_id = p_user;
      return query select 'unavailable', null::uuid, v_pool.game_type, null::text, false, null::uuid;
      return;
    end if;
    return query select 'searching', null::uuid, v_pool.game_type, null::text, false, null::uuid;
    return;
  end if;

  if v_p.id is not null and v_p.state = 'started' then
    v_other := case when p_user = v_p.user_lo then v_p.user_hi else v_p.user_lo end;
    return query select 'started', v_p.id, v_p.game_type, (select display_name from app.profiles where user_id = v_other),
                        true, v_p.session_id;
    return;
  end if;
  if v_p.id is not null and v_p.state = 'closed' then
    return query select 'closed', v_p.id, v_p.game_type, null::text, true, null::uuid;
    return;
  end if;
  return query select 'idle', null::uuid, null::app.game_type, null::text, false, null::uuid;
end;
$fn$;
revoke all on function app.game_now_status(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- enter the pool, and pair if someone fits
create or replace function app.game_now_enter(p_user uuid, p_game app.game_type)
returns table (state text, pairing_id uuid, game_type app.game_type, counterparty_name text,
               decided boolean, session_id uuid)
language plpgsql volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
#variable_conflict use_column
declare v_set policy.game_now_settings; v_other app.game_now_pool; v_lo uuid; v_hi uuid;
begin
  if not app.is_interactive(p_user) then
    raise exception 'not interactive' using errcode = 'insufficient_privilege';
  end if;
  -- One pairing at a time: an open one is returned as it stands.
  if exists (select 1 from app.game_now_pairings g where p_user in (g.user_lo, g.user_hi) and g.state = 'open'
               and g.decide_by > now()) then
    return query select * from app.game_now_status(p_user);
    return;
  end if;

  select * into v_set from policy.game_now_settings;
  delete from app.game_now_pool where expires_at <= now();
  insert into app.game_now_pool (user_id, game_type, expires_at)
  values (p_user, p_game, clock_timestamp() + make_interval(mins => v_set.pool_minutes))
  on conflict (user_id) do update set game_type = excluded.game_type, entered_at = clock_timestamp(),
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
$fn$;
revoke all on function app.game_now_enter(uuid, app.game_type) from public, anon, authenticated;

create or replace function app.game_now_leave(p_user uuid)
returns void
language sql volatile
security definer
set search_path = app, pg_temp
as $fn$
  delete from app.game_now_pool where user_id = p_user;
$fn$;
revoke all on function app.game_now_leave(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- the private card decision
create or replace function app.game_now_respond(p_user uuid, p_pairing uuid, p_accept boolean)
returns text
language plpgsql volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare v_p app.game_now_pairings; v_prior boolean; v_session uuid;
begin
  select * into v_p from app.game_now_pairings where id = p_pairing for update;
  if v_p.id is null or p_user not in (v_p.user_lo, v_p.user_hi) then
    raise exception 'no such pairing' using errcode = 'no_data_found';
  end if;
  v_prior := case when p_user = v_p.user_lo then v_p.lo_accept else v_p.hi_accept end;
  if v_prior is not null then
    if v_prior = p_accept then return 'recorded'; end if;
    raise exception 'a Game Now answer is final once recorded' using errcode = 'check_violation';
  end if;
  if v_p.state <> 'open' or v_p.decide_by <= now() then
    raise exception 'the decision window has ended' using errcode = 'invalid_parameter_value';
  end if;

  if p_user = v_p.user_lo then
    update app.game_now_pairings set lo_accept = p_accept where id = v_p.id returning * into v_p;
  else
    update app.game_now_pairings set hi_accept = p_accept where id = v_p.id returning * into v_p;
  end if;

  -- Two accepts, and the pair still fits NOW (stored is not current): the session starts. Anything else waits for
  -- the window to end, so the outcome of a decline is never revealed early.
  if v_p.lo_accept and v_p.hi_accept
     and app.is_interactive(v_p.user_lo) and app.is_interactive(v_p.user_hi)
     and app.pair_discoverable(v_p.user_lo, v_p.user_hi, now()) and app.pair_discoverable(v_p.user_hi, v_p.user_lo, now())
  then
    v_session := app.game_now_start_session(v_p);
    update app.game_now_pairings set state = 'started', session_id = v_session where id = v_p.id;
  end if;
  return 'recorded';
end;
$fn$;
revoke all on function app.game_now_respond(uuid, uuid, boolean) from public, anon, authenticated;
comment on function app.game_now_respond is
  'PL-06. The caller''s PRIVATE, final answer. Constant ''recorded''. Starts the session on two accepts (re-checked
   now); otherwise the pairing closes at decide_by, and only then is `closed` shown, to both alike (rule 29).';

commit;
