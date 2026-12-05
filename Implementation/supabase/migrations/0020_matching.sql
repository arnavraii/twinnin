-- 0020 — Matching.
--
-- M6. The exit gate is "two-user match E2E passes", and this is the half of it that
-- decides whether a match exists.
--
-- Three things that are easy to get wrong and are therefore structural here:
--
--   * **A match is one row for two people, not two rows.** Storing a side each invites
--     the two to disagree, and a match that exists for one user and not the other is a
--     bug that looks like a UI glitch. The pair is ordered and uniquely constrained.
--   * **A match is created by the server inside the same transaction as the decision
--     that caused it** (rule 44). The decision and the match and the audit row succeed or
--     fail together.
--   * **A match is not a connection.** CN-03 exists precisely because matched and
--     connected are different capabilities (M2-Surface-Language §3.1), and FDD B3 keeps
--     the conversation scopes immutable. M6 creates the match; M8 creates the connection.


begin;

-- ---------------------------------------------------------------- matches
create table app.matches (
  id          uuid primary key default gen_random_uuid(),

  -- Ordered pair. `user_lo < user_hi` by uuid, enforced, so the unique constraint
  -- actually prevents a duplicate rather than merely looking like it does.
  user_lo     uuid not null references app.users(id) on delete cascade,
  user_hi     uuid not null references app.users(id) on delete cascade,

  matched_at  timestamptz not null default now(),
  ended_at    timestamptz,
  end_reason  text,

  -- rule 45 — a pair decision is derived from two policies and must name both.
  policy_a_id       uuid not null,
  policy_a_version  integer not null,
  policy_b_id       uuid not null,
  policy_b_version  integer not null,
  effective_ceiling app.intensity_level not null,

  constraint matches_ordered check (user_lo < user_hi),
  constraint matches_end_has_reason check (ended_at is null or end_reason is not null)
);

-- One live match per pair. A pair that ended and re-matched gets a new row, so the
-- partial index is on the live ones only.
create unique index matches_live_pair on app.matches (user_lo, user_hi)
  where ended_at is null;

create index matches_lo_idx on app.matches (user_lo) where ended_at is null;
create index matches_hi_idx on app.matches (user_hi) where ended_at is null;

comment on table app.matches is
  'One row per matched pair, ordered by uuid so the unique constraint is real. A match is
   NOT a connection (CN-03, FDD B3): it grants play, not chat, calls or date plans. M8
   creates the connection.';

comment on column app.matches.effective_ceiling is
  'min(ceiling(A), ceiling(B)) at match time, from policy.pair_ceiling (rule 11). It is
   recorded rather than recomputed on read so the decision can name the policy versions
   that produced it — but it is re-derived at session start, because a policy edit after
   the match must apply (FDD A4). This column is evidence, not an authority.';

-- ---------------------------------------------------------------- the decision path
-- The single writer. Decision + match + audit in one function body (rule 44).
create or replace function app.record_discovery_decision(
  p_actor    uuid,
  p_subject  uuid,
  p_decision app.discovery_decision,
  p_at       timestamptz default now()
)
returns table (
  matched           boolean,
  match_id          uuid,
  effective_ceiling app.intensity_level
)
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $$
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
$$;

revoke all on function app.record_discovery_decision from public, anon, authenticated;

comment on function app.record_discovery_decision is
  'The sole writer of app.discovery_decisions and app.matches (rule 42). A refusal returns
   the SAME shape as a non-match, so the response does not disclose whether the subject
   exists or is gated (TDD E2). Concurrent mutual likes are made safe by the partial
   unique index plus `on conflict do nothing`, not by a lock.';

-- ---------------------------------------------------------------- reading matches
create or replace function app.list_matches(p_user uuid, p_at timestamptz default now())
returns table (
  match_id          uuid,
  counterparty_id   uuid,
  display_name      text,
  matched_at        timestamptz,
  distance_band     text,
  effective_ceiling app.intensity_level,
  connected         boolean
)
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $$
begin
  if not exists (select 1 from app.users u
                  where u.id = p_user
                    and u.age_eligibility_state = 'eligible'
                    and u.deleted_at is null) then
    return;  -- empty, not an error
  end if;

  return query
  select m.id,
         other.id,
         p.display_name,
         m.matched_at,
         case when sp.hide_distance then null
              else app.distance_band_between(p_user, other.id) end,
         -- Re-derived, not read from the match row: a policy edit after the match must
         -- apply (FDD A4). The stored column is evidence of what was decided then.
         pc.effective_ceiling,
         -- M6 creates matches only. Connections are M8, so this is false by
         -- construction rather than by a missing join — CN-03 renders from it.
         false
    from app.matches m
    join app.users other
      on other.id = case when m.user_lo = p_user then m.user_hi else m.user_lo end
    join app.profiles p on p.user_id = other.id
    left join app.profile_preferences sp on sp.user_id = other.id
    cross join lateral policy.pair_ceiling(
      (select jurisdiction_code from app.users where id = p_user),
      other.jurisdiction_code, 'spicy', p_at) pc
   where (m.user_lo = p_user or m.user_hi = p_user)
     and m.ended_at is null
     and other.deleted_at is null
     -- A counterparty who has become ineligible disappears from the list rather than
     -- appearing as an unusable row. Rule 63 is a visibility rule, not only a gate.
     and other.age_eligibility_state = 'eligible'
   order by m.matched_at desc;
end;
$$;

revoke all on function app.list_matches from public, anon, authenticated;

comment on function app.list_matches is
  'Band, never a distance. Re-derives the pair ceiling rather than trusting the stored
   column, so a policy edit after the match applies (FDD A4). Hides a counterparty who
   has become ineligible.';

-- ---------------------------------------------------------------- RLS
alter table app.matches enable row level security;

-- Defence in depth only (rule 42): select for the two participants, and no write policy
-- of any kind, so the domain function remains the sole writer.
create policy matches_select_participant on app.matches
  for select to authenticated
  using (user_lo = app.current_user_id() or user_hi = app.current_user_id());

grant select on app.matches to authenticated;

commit;
