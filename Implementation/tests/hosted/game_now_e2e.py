#!/usr/bin/env python3
"""game_now_e2e.py — FDD 5.5 Game Now on hosted DEV, through the deployed `games-now` function.

Two synthetic people (built from nothing, near each other, mutually preferred) use Game Now:
  * the first `enter` is `searching`; the second is paired with the first, on the first person's game;
  * both see `found` naming the other; one decline is NOT revealed before the fixed window ends (rule 29), and at the
    end both see the same `closed` naming nobody;
  * after the repeat-block, a different pair (a third person) accepts twice and a session STARTS at Icebreaker with
    no match, visible in games-state for both;
  * `leave` empties the pool; an unknown action is 400. (An inert account being refused entry is proven by SQL
    suite 550 P1, not here.)

The decline path waits the real decision window (policy.game_now_settings.decide_seconds) — it is not shortened on
DEV: a shortened window would test a configuration nobody will run.

SYNTHETIC ONLY (`.invalid`, rule 59), left in place (eligibility evidence is append-only); teardown removes their
location cells and any pool entries.

    set -a; . ./.env; set +a
    python -I tests/hosted/game_now_e2e.py
"""

import sys
import time

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402

check = base.check
sql = base.sql


def now(p, body):
    return p["call"]("games-now", body)


def main():
    print("Game Now (FDD 5.5), hosted DEV   run %s" % base.STAMP)
    people = []
    try:
        a = base.build_profile("gna", "CA-ON", base.NEARBY, "Gia")
        b = base.build_profile("gnb", "CA-ON", base.TORONTO, "Hal")
        c = base.build_profile("gnc", "CA-ON", base.TORONTO, "Ivo")
        people = [p for p in (a, b, c) if p]
        if len(people) < 3:
            return 1
        for p in people:
            p["call"]("preferences-update", {"age_min": 18, "age_max": 99, "max_distance_km": 100,
                                             "hide_distance": False})
        # Other DEV runs may have left people in the pool; this run's pairings are checked by name, and the pool is
        # cleared of this run's people at the end.
        status, st = now(a, {"action": "status"})
        check("POSITIVE CONTROL: games-now is live and answers `idle`", status == 200 and st.get("state") == "idle",
              "%s %s" % (status, st))

        print("\n=== pairing, and a private decline")
        status, st = now(a, {"action": "enter", "game_type": "guess_me"})
        check("the first person is `searching`", status == 200 and st.get("state") in ("searching", "found"), str(st))
        status, sb = now(b, {"action": "enter", "game_type": "would_you_rather"})
        paired = sb.get("state") == "found" and sb.get("counterparty_name") == "Gia"
        check("the second is PAIRED with the first, on the first person's game",
              paired and sb.get("game_type") == "guess_me", str(sb))
        if not paired:
            return 1
        _, sa = now(a, {"action": "status"})
        check("the first sees the card naming the second", sa.get("state") == "found"
              and sa.get("counterparty_name") == "Hal", str(sa))
        status, r = now(a, {"action": "respond", "pairing_id": sb["pairing_id"], "accept": True})
        check("an answer is `{recorded: true}`", status == 200 and r == {"recorded": True}, "%s %s" % (status, r))
        now(b, {"action": "respond", "pairing_id": sb["pairing_id"], "accept": False})
        _, sa = now(a, {"action": "status"})
        check("rule 29: the decline is NOT revealed early — A still sees only its own `decided`",
              sa.get("state") == "decided", str(sa))
        secs = sql("select decide_seconds from policy.game_now_settings")[0]["decide_seconds"]
        print("  waiting the real decision window (%ss)" % secs)
        time.sleep(secs + 2)
        _, sa = now(a, {"action": "status"})
        _, sb2 = now(b, {"action": "status"})
        check("at the end both see the SAME `closed`, naming nobody",
              sa.get("state") == sb2.get("state") == "closed"
              and sa.get("counterparty_name") is None and sb2.get("counterparty_name") is None, "%s %s" % (sa, sb2))

        print("\n=== a pairing that starts")
        status, sc = now(c, {"action": "enter", "game_type": "chemistry_cards"})
        status, sa = now(a, {"action": "enter", "game_type": "chemistry_cards"})
        pairing = sa.get("pairing_id") if sa.get("counterparty_name") == "Ivo" else None
        if not check("A is paired with the third person (B is kept apart after the pairing that did not start)",
                     pairing is not None, str(sa)):
            return 1
        now(a, {"action": "respond", "pairing_id": pairing, "accept": True})
        now(c, {"action": "respond", "pairing_id": pairing, "accept": True})
        _, sa = now(a, {"action": "status"})
        _, sc = now(c, {"action": "status"})
        check("two accepts START it, for both, with one session", sa.get("state") == sc.get("state") == "started"
              and sa.get("session_id") and sa.get("session_id") == sc.get("session_id"), "%s %s" % (sa, sc))
        rows = sql("select intensity_level::text lvl, match_id from app.game_sessions where id = '%s'" % sa.get("session_id"))
        check("an ordinary session at Icebreaker with no match (rule 15)", rows and rows[0]["lvl"] == "icebreaker"
              and rows[0]["match_id"] is None, str(rows))
        _, gs = a["call"]("games-state", {})
        check("the session is in games-state, naming the other player",
              any(s.get("id") == sa.get("session_id") and s.get("counterparty_id") == c["id"]
                  for s in gs.get("sessions") or []), str(gs)[:200])

        print("\n=== leaving and refusals")
        now(b, {"action": "enter", "game_type": "guess_me"})
        status, out = now(b, {"action": "leave"})
        rows = sql("select count(*)::int n from app.game_now_pool where user_id = '%s'" % b["id"])
        check("leave empties the person's pool entry", status == 200 and rows[0]["n"] == 0, "%s %s" % (status, rows))
        status, out = now(b, {"action": "nope"})
        check("an unknown action is 400", status == 400, "%s %s" % (status, out))
        return 0
    finally:
        for p in people:
            sql("delete from app.game_now_pool where user_id = '%s'" % p["id"])
            sql("delete from app.user_location_cells where user_id = '%s'" % p["id"])
        if people:
            ids = ",".join("'%s'" % p["id"] for p in people)
            rows = sql("select count(*)::int n from app.user_location_cells where user_id in (%s)" % ids)
            check("teardown: no synthetic account can be discovered or paired again", rows[0]["n"] == 0, str(rows))
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, base.FAILURES))


if __name__ == "__main__":
    rc = main()
    sys.exit(1 if (rc or base.FAILURES) else 0)
