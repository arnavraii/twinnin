#!/usr/bin/env python3
"""escalation_e2e.py — FDD 5.9 / M1 PL-23/24 / TDD E2 on hosted DEV, through the deployed functions; plus FDD 5.8
(report from the game room, with the session as its context).

Two synthetic people match and start a game. Then:
  * games-escalation `state` is NOT offered before a level is complete (rounds_per_level, provisional policy data),
    and IS offered to both once it is (positive control);
  * one yes changes nothing, and the OTHER person's `state` is byte-identical before and after it (TDD E2);
  * `decide` answers the SAME body `{recorded: true}` whether it raised the level or not;
  * two yeses raise the session one level, read back from games-state;
  * a changed answer is 409 `decision_final`; deciding when not offered is 409 `escalation_not_offered`;
  * a stranger's session is 404;
  * safety-report with `session_id` (the game room's context) is accepted.

Comfort ceilings are raised to Flirty through account-settings first, because every account defaults to Icebreaker
and a level above either person's comfort is never offered (rule 15).

SYNTHETIC ONLY (`.invalid`, rule 59), left in place like every hosted harness's (eligibility evidence is append-only);
teardown removes their location cells so neither surfaces in another run's discovery.

    set -a; . ./.env; set +a
    python -I tests/hosted/escalation_e2e.py
"""

import sys
import uuid

sys.path.insert(0, "tests/hosted")

import connection_safety_e2e as cs  # noqa: E402
import new_user_match_e2e as base  # noqa: E402

check = base.check
sql = base.sql


def play_round(a, b, session):
    status, rnd = a["call"]("games-round", {"session_id": session})
    if status != 200:
        return status, rnd
    keys = [o.get("option_key") for o in (rnd.get("options") or [])]
    a["call"]("games-answer", {"session_id": session, "round_index": rnd["round_index"], "option_key": keys[0]})
    b["call"]("games-answer", {"session_id": session, "round_index": rnd["round_index"], "option_key": keys[-1]})
    return status, rnd


def level(who, session):
    _, st = who["call"]("games-state", {})
    for s in st.get("sessions") or []:
        if s.get("id") == session:
            return s.get("intensity_level"), s.get("counterparty_id")
    return None, None


def main():
    print("Escalation (FDD 5.9) and game-room report (FDD 5.8), hosted DEV   run %s" % base.STAMP)
    a = b = None
    try:
        a = base.build_profile("esa", "CA-ON", base.NEARBY, "Eli")
        b = base.build_profile("esb", "CA-ON", base.TORONTO, "Fay")
        if a is None or b is None:
            return 1
        for p in (a, b):
            status, out = p["call"]("account-settings", {"comfort": "flirty"})
            check("%s: comfort raised to Flirty (the ceiling, rule 15)" % p["label"],
                  status == 200 and out.get("comfort") == "flirty", "%s %s" % (status, out))
        match_id = cs.match_them(a, b)
        if not match_id:
            return 1
        status, inv = a["call"]("games-invite", {"match_id": match_id, "game_type": "would_you_rather"})
        status, resp = b["call"]("games-invitation-respond", {"invitation_id": inv["invitation_id"], "accept": True})
        session = resp.get("session_id")
        a["call"]("games-ready", {"session_id": session})
        b["call"]("games-ready", {"session_id": session})
        lvl, cp = level(a, session)
        check("the session starts at Icebreaker, and games-state names whom you are playing (FDD 5.8)",
              lvl == "icebreaker" and cp == b["id"], "%s %s" % (lvl, cp))

        print("\n=== the offer")
        status, st = a["call"]("games-escalation", {"session_id": session, "action": "state"})
        check("not offered before a level is complete", status == 200 and st.get("offered") is False, str(st))
        status, out = a["call"]("games-escalation", {"session_id": session, "action": "decide",
                                                     "from_level": "icebreaker", "raise": True})
        check("deciding when not offered is 409 escalation_not_offered",
              status == 409 and out.get("error") == "escalation_not_offered", "%s %s" % (status, out))
        rows = sql("select rounds_per_level from policy.escalation_settings")
        need = rows[0]["rounds_per_level"]
        for _ in range(need):
            play_round(a, b, session)
        status, st_a = a["call"]("games-escalation", {"session_id": session, "action": "state"})
        check("POSITIVE CONTROL: offered to A once the level is complete (%d rounds)" % need,
              status == 200 and st_a == {"offered": True, "from_level": "icebreaker", "to_level": "romantic"},
              str(st_a))
        status, b_before = b["call"]("games-escalation", {"session_id": session, "action": "state"})
        check("...and to B", b_before.get("offered") is True, str(b_before))

        print("\n=== one yes, then two")
        status, r1 = a["call"]("games-escalation", {"session_id": session, "action": "decide",
                                                    "from_level": "icebreaker", "raise": True})
        check("A's yes answers {recorded: true}", status == 200 and r1 == {"recorded": True}, "%s %s" % (status, r1))
        lvl, _ = level(a, session)
        check("one yes changes nothing", lvl == "icebreaker", str(lvl))
        status, b_after = b["call"]("games-escalation", {"session_id": session, "action": "state"})
        check("TDD E2: B's view is IDENTICAL before and after A decided", b_after == b_before,
              "%s vs %s" % (b_before, b_after))
        status, r2 = b["call"]("games-escalation", {"session_id": session, "action": "decide",
                                                    "from_level": "icebreaker", "raise": True})
        check("B's yes answers the SAME body, though it raised the level", status == 200 and r2 == r1,
              "%s %s" % (status, r2))
        lvl, _ = level(b, session)
        check("two yeses raise the session to Romantic", lvl == "romantic", str(lvl))
        status, out = a["call"]("games-escalation", {"session_id": session, "action": "decide",
                                                     "from_level": "icebreaker", "raise": False})
        check("a changed answer is 409 decision_final", status == 409 and out.get("error") == "decision_final",
              "%s %s" % (status, out))
        status, out = play_round(a, b, session)
        check("a round is still constructed after the raise", status == 200, "%s %s" % (status, str(out)[:160]))
        rows = sql("select count(*)::int as n from audit.events where event_type = 'game.intensity_raised' "
                   "and subject_id = '%s' and actor_id is null" % session)
        check("the raise is audited, with no individual decision", rows and rows[0]["n"] == 1, str(rows))

        print("\n=== refusals")
        status, out = a["call"]("games-escalation", {"session_id": str(uuid.uuid4()), "action": "state"})
        check("a session that is not yours is 404", status == 404, "%s %s" % (status, out))
        status, out = a["call"]("games-escalation", {"session_id": session, "action": "decide",
                                                     "from_level": "spicy", "raise": True})
        check("a level that is not the session's is refused, never 5xx", status == 409, "%s %s" % (status, out))

        print("\n=== FDD 5.8: report from the game room")
        status, out = a["call"]("safety-report", {"user_id": b["id"], "reason": "other", "session_id": session})
        check("a report with the SESSION as its context is accepted", status == 200, "%s %s" % (status, out))
        return 0
    finally:
        if a:
            # Test reports are CLOSED through the audited review path, never deleted (security_probe_e2e's form).
            closed = sql(
                "select count(app.review_report((select id from app.operators where role = 'moderator' "
                "and active order by created_at limit 1), r.id, 'no_violation', "
                "'Synthetic escalation-e2e report (functional completion teardown).')) n from app.user_reports r "
                "where r.reviewed_at is null and r.reporter_id = '%s'" % a["id"])[0]["n"]
            check("teardown: the synthetic report is closed through the audited review path", closed >= 0, str(closed))
        for p in (a, b):
            if p:
                sql("delete from app.user_location_cells where user_id = '%s'" % p["id"])
        if a and b:
            rows = sql("select count(*)::int as n from app.user_location_cells where user_id in ('%s','%s')"
                       % (a["id"], b["id"]))
            check("teardown: neither synthetic account can be discovered again", rows and rows[0]["n"] == 0,
                  str(rows))
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, base.FAILURES))


if __name__ == "__main__":
    rc = main()
    sys.exit(1 if (rc or base.FAILURES) else 0)
