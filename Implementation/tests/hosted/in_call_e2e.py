#!/usr/bin/env python3
"""in_call_e2e.py — product owner decisions 3 and 5 (2026-11-26) on hosted DEV, through the deployed functions.

IN-CALL GAMES. Two synthetic people reach a connection, place and accept a real call, then:
  * calls-game `state` offers a game only on the CONNECTED call (positive control first), and a stranger sees nothing
    and cannot invite through it;
  * both tapping gives ONE invitation; accepting it starts ONE session both people see, at Icebreaker;
  * the call is untouched by the game — still connected, its media key unchanged (compared by digest, never printed);
  * a round is played inside the call through the ordinary games-* functions;
  * ending the CALL leaves the game active and resumable, and the call then offers nothing.

REACTIONS (PL-22). Before the reveal a reaction is 409 `round_not_revealed`; after it, `{recorded: true}`, and the
other person reads it; an unapproved reaction is 400; a stranger is 404.

GAME NOW PUSH (FDD 5.14). A pairing queues one `game_now.found` per person, pointing at the pairing, with the
counterparty as actor (for delivery-time block/eligibility suppression) — and the template names nobody and no game.
Delivery-time withdrawal is proven in SQL 560 N2/N3; this harness never claims DEV's real notification queue.

SYNTHETIC ONLY (`.invalid`, rule 59), left in place like every hosted harness's; teardown removes location cells and
pool entries so nobody surfaces in another run.

    set -a; . ./.env; set +a
    python -I tests/hosted/in_call_e2e.py
"""

import sys
import uuid

sys.path.insert(0, "tests/hosted")

import chat_e2e as chat  # noqa: E402
import new_user_match_e2e as base  # noqa: E402

check = base.check
sql = base.sql
one = chat.one


def dispatch():
    """Runs the hosted worker as the scheduler does: by job secret, never a session (notifications_e2e's form)."""
    import os
    return base.http(
        "POST", "%s/functions/v1/notifications-dispatch" % base.API,
        {"apikey": base.ANON, "content-type": "application/json", "x-region": "ca-central-1",
         "x-job-secret": os.environ.get("TWINNIN_JOB_SECRET", "")},
        {})


def drain(pairing):
    """Runs the worker until this run's rows are processed. DEV has NO scheduler running the dispatcher, so its queue
    holds a backlog of earlier runs' synthetic rows and one run claims only the 50 oldest; the worker is run here
    exactly as the scheduler would run it, never by changing what it selects (hosted isolation by the suite's own data).
    """
    out = {}
    for _ in range(80):
        status, out = dispatch()
        left = sql("select count(*)::int n from app.notifications where game_now_pairing_id = '%s' "
                   "and state = 'pending'" % pairing)[0]["n"]
        if status != 200 or left == 0 or out.get("claimed") == 0:
            break
    return out


def key_digest(call_id):
    rows = sql("select md5(coalesce(e2ee_key, '')) d, state::text s from app.calls where id = '%s'" % call_id)
    return (rows[0]["d"], rows[0]["s"]) if rows else (None, None)


def main():
    print("In-call games, reactions and the Game Now push, hosted DEV   run %s" % base.STAMP)
    people = []
    try:
        a = base.build_profile("ica", "CA-ON", base.NEARBY, "Ada")
        b = base.build_profile("icb", "CA-ON", base.TORONTO, "Bo")
        c = base.build_profile("icc", "CA-ON", base.TORONTO, "Cy")
        people = [p for p in (a, b, c) if p]
        if len(people) < 3:
            return 1

        _, conv = chat.connect(a, b)
        if conv is None:
            return 1
        conn = one("select id from app.connections where conversation_id = '%s';" % conv)

        print("\n=== a real call")
        status, started = a["call"]("calls-start", {"connection_id": conn, "medium": "voice"})
        call_id = (started or {}).get("call_id")
        if not check("A places a call", status == 201 and call_id, "%s %s" % (status, str(started)[:160])):
            return 1
        status, st = a["call"]("calls-game", {"action": "state", "call_id": call_id})
        check("a RINGING call offers no game", status == 200 and st.get("available") is False, str(st))
        status, _ = b["call"]("calls-accept", {"call_id": call_id})
        check("B accepts", status == 200, str(status))
        digest_before = key_digest(call_id)

        print("\n=== in-call games")
        status, st = a["call"]("calls-game", {"action": "state", "call_id": call_id})
        check("POSITIVE CONTROL: the connected call offers a game, nothing pending",
              status == 200 and st == {"available": True, "invitation": None, "session": None}, "%s %s" % (status, st))
        status, st = c["call"]("calls-game", {"action": "state", "call_id": call_id})
        check("a stranger sees nothing", status == 200 and st.get("available") is False
              and st.get("invitation") is None and st.get("session") is None, str(st))
        status, out = c["call"]("calls-game", {"action": "invite", "call_id": call_id, "game_type": "guess_me"})
        check("a stranger cannot invite through someone else's call", status == 404, "%s %s" % (status, out))

        status, inv = a["call"]("calls-game", {"action": "invite", "call_id": call_id,
                                              "game_type": "would_you_rather"})
        inv_id = (inv or {}).get("invitation_id")
        check("A invites from the call", status == 200 and inv_id, "%s %s" % (status, inv))
        status, inv2 = b["call"]("calls-game", {"action": "invite", "call_id": call_id, "game_type": "guess_me"})
        check("both tapping gives ONE invitation", status == 200 and inv2.get("invitation_id") == inv_id, str(inv2))
        _, sb = b["call"]("calls-game", {"action": "state", "call_id": call_id})
        check("B sees it as theirs to answer, with the game",
              (sb.get("invitation") or {}).get("mine") is False
              and sb["invitation"].get("game_type") == "would_you_rather", str(sb))
        rows = sql("select count(*)::int n from app.game_invitations where id = '%s' and call_id = '%s'"
                   % (inv_id, call_id))
        check("the invitation is an ordinary one, recorded with its call", rows and rows[0]["n"] == 1, str(rows))

        status, _ = b["call"]("games-invitation-respond", {"invitation_id": inv_id, "accept": True})
        _, sa = a["call"]("calls-game", {"action": "state", "call_id": call_id})
        _, sb = b["call"]("calls-game", {"action": "state", "call_id": call_id})
        session = (sa.get("session") or {}).get("id")
        check("accepting starts ONE session that both people see",
              status == 200 and session and (sb.get("session") or {}).get("id") == session, "%s %s" % (sa, sb))
        rows = sql("select intensity_level::text l, call_id from app.game_sessions where id = '%s'" % session)
        check("at Icebreaker, recorded with its call (rule 15)",
              rows and rows[0]["l"] == "icebreaker" and rows[0]["call_id"] == call_id, str(rows))
        check("the CALL is untouched by the game: still connected, media key unchanged",
              key_digest(call_id) == digest_before and digest_before[1] == "connected", "")
        status, out = a["call"]("calls-game", {"action": "invite", "call_id": call_id, "game_type": "guess_me"})
        check("a second game while one is active is 409", status == 409, "%s %s" % (status, out))

        print("\n=== a round inside the call, and reactions")
        a["call"]("games-ready", {"session_id": session})
        b["call"]("games-ready", {"session_id": session})
        status, rnd = a["call"]("games-round", {"session_id": session})
        if not check("a round is served in the call", status == 200, "%s %s" % (status, str(rnd)[:160])):
            return 1
        keys = [o.get("option_key") for o in (rnd.get("options") or [])]
        idx = rnd["round_index"]
        a["call"]("games-answer", {"session_id": session, "round_index": idx, "option_key": keys[0]})
        status, out = a["call"]("games-reactions", {"action": "send", "session_id": session, "round_index": idx,
                                                   "reaction": "was_fun"})
        check("no reaction before the reveal (409 round_not_revealed)",
              status == 409 and out.get("error") == "round_not_revealed", "%s %s" % (status, out))
        b["call"]("games-answer", {"session_id": session, "round_index": idx, "option_key": keys[-1]})
        status, out = a["call"]("games-reactions", {"action": "send", "session_id": session, "round_index": idx,
                                                   "reaction": "was_fun"})
        check("after the reveal: `{recorded: true}`", status == 200 and out == {"recorded": True}, "%s %s" % (status, out))
        status, out = b["call"]("games-reactions", {"action": "list", "session_id": session, "round_index": idx})
        check("the other person reads it", status == 200 and out == {"mine": None, "theirs": "was_fun"},
              "%s %s" % (status, out))
        status, out = a["call"]("games-reactions", {"action": "send", "session_id": session, "round_index": idx,
                                                   "reaction": "thumbs_up"})
        check("an unapproved reaction is 400", status == 400, "%s %s" % (status, out))
        status, out = c["call"]("games-reactions", {"action": "list", "session_id": session, "round_index": idx})
        check("a stranger is 404", status == 404, "%s %s" % (status, out))
        status, out = a["call"]("games-reactions", {"action": "list", "session_id": str(uuid.uuid4()),
                                                   "round_index": 0})
        check("a session that does not exist is the SAME 404", status == 404, "%s %s" % (status, out))

        print("\n=== the call ends; the game does not")
        status, _ = a["call"]("calls-end", {"call_id": call_id})
        _, gs = b["call"]("games-state", {})
        check("ending the call leaves the game active and resumable",
              status == 200 and any(s.get("id") == session for s in gs.get("sessions") or []), str(gs)[:200])
        _, st = b["call"]("calls-game", {"action": "state", "call_id": call_id})
        check("an ended call offers nothing", st.get("available") is False and st.get("session") is None, str(st))

        print("\n=== Game Now: the player-found push")
        for p in (b, c):
            p["call"]("preferences-update", {"age_min": 18, "age_max": 99, "max_distance_km": 100,
                                             "hide_distance": False})
        # B and A are connected and have a live session; C and B are strangers who can be paired.
        b["call"]("games-now", {"action": "enter", "game_type": "guess_me"})
        status, sc = c["call"]("games-now", {"action": "enter", "game_type": "guess_me"})
        pairing = sc.get("pairing_id")
        if not check("C is paired", status == 200 and sc.get("state") == "found" and pairing, str(sc)):
            return 1
        rows = sql("select recipient_id::text r, actor_id::text a, state::text s from app.notifications "
                   "where class = 'game_now.found' and game_now_pairing_id = '%s' order by recipient_id" % pairing)
        pair = sorted([b["id"], c["id"]])
        check("ONE push queued per person, pointing at the pairing, actor = the other person",
              len(rows) == 2 and [r["r"] for r in rows] == pair
              and all(r["a"] != r["r"] and r["a"] in pair for r in rows), str(rows))
        rows = sql("select locale, title, coalesce(body, '') body from app.notification_templates "
                   "where class = 'game_now.found' order by locale")
        check("the push names nobody and no game, in all three locales",
              len(rows) == 3 and not any("{name}" in r["title"] + r["body"] or "Guess" in r["title"] + r["body"]
                                         for r in rows), str(rows))
        cols = sql("select column_name from information_schema.columns where table_schema = 'app' "
                   "and table_name = 'notifications'")
        check("the queue row still has no column that could carry content",
              not any(c_["column_name"] in ("body", "title", "text", "game_type", "counterparty_name")
                      for c_ in cols), str([c_["column_name"] for c_ in cols]))
        # THE HOSTED DISPATCHER (2026-11-26), with DEV's stub provider: the real claim, suppression and completion
        # path short of the phone. A registered device makes "sent" mean the payload was handed to the provider.
        for p in (b, c):
            p["call"]("notifications-register", {"token": "tok-%s-%s" % (base.STAMP, p["id"][:8]),
                                                 "platform": "android"})
        status, out = dispatch()
        check("the hosted dispatcher runs by job secret, on the stub provider",
              status == 200 and out.get("provider") == "stub", "%s %s" % (status, str(out)[:160]))
        drain(pairing)
        rows = sql("select state::text s from app.notifications where game_now_pairing_id = '%s'" % pairing)
        check("an OPEN card's push is handed to the provider for both people",
              len(rows) == 2 and all(r["s"] == "sent" for r in rows), str(rows))
        c["call"]("games-now", {"action": "respond", "pairing_id": pairing, "accept": False})
        b["call"]("games-now", {"action": "respond", "pairing_id": pairing, "accept": False})

        # A person who has ALREADY answered is never pushed about it; the other person still is.
        secs = sql("select decide_seconds from policy.game_now_settings")[0]["decide_seconds"]
        print("  waiting out C's first card (%ss): a decided person is not re-paired before it closes" % secs)
        import time
        time.sleep(secs + 2)
        d = base.build_profile("icd", "CA-ON", base.NEARBY, "Di")
        if d:
            people.append(d)
            d["call"]("preferences-update", {"age_min": 18, "age_max": 99, "max_distance_km": 100,
                                             "hide_distance": False})
            d["call"]("notifications-register", {"token": "tok-%s-d" % base.STAMP, "platform": "android"})
            d["call"]("games-now", {"action": "enter", "game_type": "guess_me"})
            status, sc2 = c["call"]("games-now", {"action": "enter", "game_type": "guess_me"})
            p2 = sc2.get("pairing_id")
            if check("C is paired again, with D (B is kept apart for 24 h)", sc2.get("state") == "found" and p2,
                     str(sc2)):
                c["call"]("games-now", {"action": "respond", "pairing_id": p2, "accept": True})
                drain(p2)
                rows = {r["r"]: r["s"] for r in sql(
                    "select recipient_id::text r, state::text s from app.notifications "
                    "where game_now_pairing_id = '%s'" % p2)}
                check("the person who already answered gets NO push (withdrawn at delivery)",
                      rows.get(c["id"]) == "suppressed", str(rows))
                check("PAIRED CONTROL: the other person's push is still sent",
                      rows.get(d["id"]) == "sent", str(rows))
                d["call"]("games-now", {"action": "respond", "pairing_id": p2, "accept": False})
        return 0
    finally:
        for p in people:
            p["call"]("games-now", {"action": "leave"})
            sql("delete from app.user_location_cells where user_id = '%s'" % p["id"])
        if people:
            ids = "','".join(p["id"] for p in people)
            rows = sql("select (select count(*) from app.user_location_cells where user_id in ('%s')) "
                       "+ (select count(*) from app.game_now_pool where user_id in ('%s')) as n" % (ids, ids))
            check("teardown: no synthetic account can be discovered or paired again",
                  rows and rows[0]["n"] == 0, str(rows))
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, base.FAILURES))


if __name__ == "__main__":
    rc = main()
    sys.exit(1 if (rc or base.FAILURES) else 0)
