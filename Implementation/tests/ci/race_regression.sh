#!/usr/bin/env bash
# race_regression.sh — the concurrent-round regression stays part of the game regression (M11-F, 2026-11-20).
#
# 0099 fixed a race: two players asking for the next round at the same instant could be given DIFFERENT rounds, and
# the session could never complete. The proof is a HOSTED probe (tests/hosted/game_round_race.py), so CI cannot run
# it; what CI holds is that the standard game regression still runs it, that it still fails on any mismatch, and that
# the lock it depends on is still in the latest definition of app.construct_game_round.
set -uo pipefail
cd "$(dirname "$0")/../.."
FAILED=0
grep -q "tests/hosted/game_round_race.py" tests/hosted/e2e_game_session.sh \
  || { echo "FAIL: e2e_game_session.sh no longer runs the concurrent-round race probe"; FAILED=1; }
R=tests/hosted/game_round_race.py
[ -f "$R" ] || { echo "FAIL: $R is missing"; exit 1; }
grep -q "threading.Barrier(2)" "$R" || { echo "FAIL: the probe no longer releases both players together"; FAILED=1; }
grep -q 'sys.exit(0 if clean == len(results) else 1)' "$R" || { echo "FAIL: the probe no longer fails on a mismatch"; FAILED=1; }
latest=$(grep -l "create or replace function app.construct_game_round(" supabase/migrations/*.sql | sort | tail -1)
awk '/create or replace function app.construct_game_round\(/{f=1} f&&/for update;/{ok=1} f&&/^\$\$;/{exit} END{exit !ok}' "$latest" \
  || { echo "FAIL: the latest construct_game_round ($latest) no longer locks the session row"; FAILED=1; }
[ "$FAILED" -eq 0 ] && { echo "PASS: the concurrent-round regression is wired, strict, and the lock is present ($latest)"; exit 0; }
exit 1
