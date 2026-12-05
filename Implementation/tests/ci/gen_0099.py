"""Generate 0099 — app.construct_game_round copied from 0085 with ONE change: the session row is locked."""
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
M = Path(__file__).resolve().parents[2] / "supabase" / "migrations"
src = (M / "0085_account_restrictions.sql").read_text(encoding="utf-8")
i = src.index("create or replace function app.construct_game_round(")
j = src.index("\n$$;", i) + len("\n$$;")
fn = src[i:j]
old = """  select * into v_session from app.game_sessions s
   where s.id = p_session_id
     and (s.user_lo = p_actor_id or s.user_hi = p_actor_id);
"""
new = """  -- 0099: THE SESSION ROW IS LOCKED, so two constructions for one session run one after the other. Without it,
  -- two players asking for the next round at the same moment could both see "no open round" and build round N and
  -- round N+1 — each then answers a different round and the session can never complete (measured on DEV by
  -- tests/hosted/game_round_race.py: 5 of 15 simultaneous requests went wrong). The second caller now waits, its
  -- open-round check sees the first caller's committed round, and it is refused as "a round is still open" — which
  -- games-round answers by serving that round (rule 78).
  select * into v_session from app.game_sessions s
   where s.id = p_session_id
     and (s.user_lo = p_actor_id or s.user_hi = p_actor_id)
     for update;
"""
assert fn.count(old) == 1
fn = fn.replace(old, new)
sql = """-- 0099 — M11-F: serialise round construction per session (a concrete defect, found 2026-11-20).
--
-- `games-round` serves an OPEN round to the second caller and constructs only when none is open (rule 78), but
-- nothing serialised two simultaneous constructions. tests/hosted/game_round_race.py made both players ask at the
-- same instant: of 15 simultaneous requests, two answered 500 (both built the same round_index), two answered 409, and
-- one gave the two players DIFFERENT rounds (0 and 1) — a session that can never complete (`round_still_open`), the
-- signature of the intermittent failure recorded in M11-F §9. The function below is 0085's, unchanged except that
-- the session row is taken FOR UPDATE. No table, grant or rule changes.
begin;

""" + fn + """

revoke all on function app.construct_game_round(uuid, uuid) from public, anon, authenticated;

commit;
"""
(M / "0099_round_construction_lock.sql").write_text(sql, encoding="utf-8", newline="\n")
print("written")
