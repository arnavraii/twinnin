-- 0045 — M8-A reads: the connection list, and `connected` stops being a constant.
--
-- `app.list_matches` has returned a hardcoded `false` for `connected` since 0020, and
-- 0020 said why: inferring the flag from a row M8 had not created yet would mean the
-- first M8 migration silently changed what the endpoint claims. This is that migration,
-- making the change deliberately and in the open rather than as a side effect.
--
-- CN-03 is the reason the flag exists: matched and connected are DIFFERENT capabilities
-- (M2-Surface-Language §3.1). A match grants play. A connection grants the persistent
-- conversation, and later calls and date plans. The client renders the difference.

begin;

-- ---------------------------------------------------------------- the connection list
create or replace function app.list_connections(
  p_user uuid,
  p_at   timestamptz default now()
)
returns table (
  connection_id    uuid,
  counterparty_id  uuid,
  display_name     text,
  conversation_id  uuid,
  carried_level    app.intensity_level,
  origin_game_type app.game_type,
  connected_at     timestamptz
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
begin
  -- An account that is not eligible is INERT AND INVISIBLE (rule 14, rule 63): it has no
  -- connections to read, and that is an empty list rather than an error — the same shape
  -- an eligible user with no connections receives.
  if not exists (select 1 from app.users u
                  where u.id = p_user
                    and u.age_eligibility_state = 'eligible'
                    and u.deleted_at is null) then
    return;
  end if;

  return query
  select c.id,
         other.id,
         p.display_name,
         c.conversation_id,
         conv.carried_level,
         s.game_type,
         c.created_at
    from app.connections c
    join app.users other
      on other.id = case when c.user_a = p_user then c.user_b else c.user_a end
    join app.profiles p on p.user_id = other.id
    left join app.conversations conv on conv.id = c.conversation_id
    left join app.game_sessions s on s.id = c.origin_session_id
   where (c.user_a = p_user or c.user_b = p_user)
     and c.ended_at is null
     and other.deleted_at is null
     -- A counterparty who has become ineligible disappears from the list rather than
     -- appearing as an unusable row (rule 63 is a visibility rule, not only a gate), and
     -- a blocked pair disappears for the same reason — defence in depth, since
     -- `app.block_user` already ended the connection in its own transaction.
     and other.age_eligibility_state = 'eligible'
     and not app.pair_blocked(p_user, other.id)
   order by c.created_at desc;
end;
$fn$;

revoke all on function app.list_connections(uuid, timestamptz)
  from public, anon, authenticated;

comment on function app.list_connections is
  'Live connections for a user, counterparty-summarised. Returns the conversation id and
   the level CARRIED from the originating session (FDD C3) — chat preserves the game it
   came from. Empty for an ineligible user, which is the same shape as having none.

   NO DISTANCE. A connection is a relationship, not a discovery result; serving a band
   here would add a location disclosure to a surface that has no need of one (rule 43).';

-- ---------------------------------------------------------------- `connected` is real
-- 0020's body, with the constant replaced by a lookup. Copied mechanically rather than
-- retyped (the discipline of 0041 and 0044) so that nothing else about the list changes
-- while this one value does.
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
as $fn$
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
         -- M8-A. Was `false` by construction; now a live connection for this pair. The
         -- change is this migration's whole point, and 0020's comment predicted it.
         exists (
           select 1 from app.connections c
            where c.user_a = least(p_user, other.id)
              and c.user_b = greatest(p_user, other.id)
              and c.ended_at is null)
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
$fn$;

revoke all on function app.list_matches from public, anon, authenticated;

comment on function app.list_matches is
  'Live matches for a user. `connected` is a LIVE CONNECTION for the pair (M8-A) — it was
   a hardcoded false from 0020 until this migration, deliberately, so that the flag could
   not change meaning as a side effect of some other work. CN-03 renders from it: matched
   and connected are different capabilities.';

commit;
