-- 0111_functional_completion_fixes.sql — two defects found by the full SQL regression (2026-11-25), fixed forward
-- because 0109 and 0110 are already applied on DEV (rule 53).
--
--   1. Suite 010 ("RLS on every table"): policy.escalation_settings (0109) and policy.game_now_settings (0110) were
--      created without row level security. They hold no personal data and no client role can reach the policy schema
--      (rule 73), but RLS on every table is the defence-in-depth rule, and a table without it is a defect.
--   2. Suite 550 P3, intermittent: app.game_now_enter read clock_timestamp() TWICE (entered_at's default and the
--      expiry), so the entry's lifetime could differ from the policy's by microseconds. The clock is now read once.

begin;

alter table policy.escalation_settings enable row level security;
alter table policy.game_now_settings enable row level security;

create or replace function app.game_now_enter(p_user uuid, p_game app.game_type)
returns table (state text, pairing_id uuid, game_type app.game_type, counterparty_name text,
               decided boolean, session_id uuid)
language plpgsql volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
#variable_conflict use_column
declare v_set policy.game_now_settings; v_other app.game_now_pool; v_lo uuid; v_hi uuid; v_now timestamptz := clock_timestamp();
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
$fn$;
commit;
