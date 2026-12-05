#!/usr/bin/env python3
"""connection_safety_e2e.py — M8-A, hosted: mutual Keep Talking -> connection, then safety.

Two accounts created from nothing play a game to completion, both say Keep
Talking, and the server creates the connection and its persistent conversation.
Then one of them reports the other, and then blocks them, and the relationship
ends everywhere it existed.

    invite -> accept -> ready -> round -> both answer -> complete
      -> keep talking (one) -> keep talking (both) -> CONNECTION
      -> connections-list -> matches-list.connected
      -> safety-report -> safety-block -> gone from both lists, both directions

WHAT THIS IS FOR. The local SQL suite proves the domain functions. It cannot
prove the hosted layers: the gateway, JWT verification, role mapping and
function placement do not exist locally (rule 60). So every step here is an HTTP
call to a deployed function with a real Auth JWT.

PAIRED POSITIVE CONTROLS (rule 74). Every "it is gone" check below is preceded
by the same read SUCCEEDING a moment earlier, and every refusal is preceded by
the same call succeeding for the caller entitled to make it. M5's hosted run
passed 35/35 against a project that could not serve a single domain endpoint,
and an empty list proves nothing on its own.

The account-building half is imported from `new_user_match_e2e`, which owns it;
the two steps there that are not the client's own path (admin `generate_link`,
and media approval through `app.review_media` because `TWINNIN_REVIEWER_SECRET`
is unset on DEV) are documented in that file and apply here too.

Synthetic accounts on the reserved `.invalid` TLD (rule 59), left in place.

    set -a; . ./.env; set +a
    python -I tests/hosted/connection_safety_e2e.py
"""

import os
import sys

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402

API = base.API
ANON = base.ANON
TORONTO = base.TORONTO
NEARBY = base.NEARBY

check = base.check
http = base.http
sql = base.sql


def match_them(a, b):
    """A mutual like, so a session has something to exist on."""
    a["call"]("preferences-update",
              {"age_min": 18, "age_max": 99, "max_distance_km": 100,
               "hide_distance": False})
    b["call"]("preferences-update",
              {"age_min": 18, "age_max": 99, "max_distance_km": 100,
               "hide_distance": False})

    a["call"]("discovery-decide", {"subject_id": b["id"], "decision": "like"})
    status, out = b["call"]("discovery-decide",
                            {"subject_id": a["id"], "decision": "like"})
    ok = status == 200 and out.get("matched") is True
    check("a mutual like produces a match", ok, "%s %s" % (status, str(out)[:200]))
    return out.get("match_id") if ok else None


def play_to_completion(a, b, match_id):
    """M7's chain, over HTTP. Proven by its own suites; driven here as setup."""
    status, inv = a["call"]("games-invite",
                            {"match_id": match_id, "game_type": "would_you_rather"})
    if not check("an invitation is created", 200 <= status < 300,
                 "%s %s" % (status, str(inv)[:200])):
        return None

    status, resp = b["call"]("games-invitation-respond",
                             {"invitation_id": inv["invitation_id"], "accept": True})
    session = (resp or {}).get("session_id")
    if not check("acceptance creates the session",
                 200 <= status < 300 and bool(session),
                 "%s %s" % (status, str(resp)[:200])):
        return None

    a["call"]("games-ready", {"session_id": session})
    b["call"]("games-ready", {"session_id": session})

    status, rnd = a["call"]("games-round", {"session_id": session})
    if not check("a round is constructed", 200 <= status < 300,
                 "%s %s" % (status, str(rnd)[:200])):
        return None

    options = [o.get("option_key") for o in (rnd.get("options") or [])]
    if not check("the round carries option keys", bool(options), str(rnd)[:200]):
        return None

    a["call"]("games-answer", {"session_id": session, "round_index": rnd["round_index"],
                               "option_key": options[0]})
    b["call"]("games-answer", {"session_id": session, "round_index": rnd["round_index"],
                               "option_key": options[-1]})

    status, comp = a["call"]("games-complete", {"session_id": session})
    check("the session completes",
          200 <= status < 300 and comp.get("status") == "complete",
          "%s %s" % (status, str(comp)[:200]))
    return session


def main():
    print("M8-A hosted — a mutual Keep Talking creates a connection, and safety ends it")
    print("  run id %s" % base.STAMP)

    print("\n=== two people, from nothing")
    a = base.build_profile("ka", "CA-ON", NEARBY, "Ada")
    b = base.build_profile("kb", "CA-ON", TORONTO, "Bo")
    if a is None or b is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1

    print("\n=== a match, and a game played to the end")
    match_id = match_them(a, b)
    if match_id is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1

    # POSITIVE CONTROL for every "gone" check below: both lists are reachable
    # and answer, before anything has been created or ended.
    status, before = a["call"]("connections-list", method="GET")
    check("connections-list is LIVE and answers (positive control)",
          status == 200 and isinstance(before.get("connections"), list),
          "%s %s" % (status, str(before)[:200]))
    check("and it is empty before any connection exists",
          len(before.get("connections") or []) == 0, str(before)[:200])

    session = play_to_completion(a, b, match_id)
    if session is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1

    print("\n=== Keep Talking: one yes, then both")
    status, one = a["call"]("games-keep-talking", {"session_id": session, "keep": True})
    check("ONE yes returns `closed`, not a progress state",
          status == 200 and one.get("outcome") == "closed",
          "%s %s" % (status, str(one)[:200]))

    # And it created nothing. A connection on one person's consent is the whole
    # failure this gate exists to prevent.
    status, mid = a["call"]("connections-list", method="GET")
    check("one yes creates NO connection",
          len(mid.get("connections") or []) == 0, str(mid)[:200])

    status, both = b["call"]("games-keep-talking", {"session_id": session, "keep": True})
    check("both yes returns `mutual` from the SERVER",
          status == 200 and both.get("outcome") == "mutual",
          "%s %s" % (status, str(both)[:200]))

    # The response shape is unchanged by M8-A: no connection id, no counterparty
    # field, no timestamp. What a caller may learn about the other participant
    # is exactly what it was (rule 78).
    check("the outcome carries NOTHING about the other participant",
          set(both.keys()) <= {"outcome"}, str(sorted(both.keys())))

    print("\n=== the connection")
    for who, other in ((a, b), (b, a)):
        status, out = who["call"]("connections-list", method="GET")
        rows = out.get("connections") or []
        ok = status == 200 and len(rows) == 1
        check("%s sees exactly one connection" % who["label"], ok,
              "%s %s" % (status, str(out)[:200]))
        if not ok:
            continue
        row = rows[0]
        check("%s: it names the other participant" % who["label"],
              row.get("counterparty_id") == other["id"], str(row)[:200])
        check("%s: it carries a PERSISTENT conversation" % who["label"],
              bool(row.get("conversation_id")), str(row)[:200])
        check("%s: it carries the level from the originating session" % who["label"],
              row.get("carried_level") == "icebreaker", str(row)[:200])
        check("%s: it names the game it came from" % who["label"],
              row.get("origin_game_type") == "would_you_rather", str(row)[:200])
        # NO DISTANCE on a connection: a relationship surface has no need of a
        # location disclosure (rule 43).
        check("%s: it serves NO distance and no cell" % who["label"],
              not any(k in row for k in ("distance_band", "cell", "latitude")),
              str(sorted(row.keys())))

    status, matches = a["call"]("matches-list", method="GET")
    rows = [m for m in (matches.get("matches") or [])
            if m.get("counterparty_id") == b["id"]]
    check("matches-list now reports connected = true (CN-03)",
          bool(rows) and rows[0].get("connected") is True, str(rows)[:200])

    # The scope is persistent, and the pair's conversation was CREATED, not a
    # mutated temporary one. Read from the database, because no client-facing
    # endpoint serves a conversation scope and none should.
    rows = sql("""
      select c.scope::text as scope, c.origin_session_id::text as origin,
             (select count(*) from app.conversation_participants p
               where p.conversation_id = c.id) as participants
        from app.connections n join app.conversations c on c.id = n.conversation_id
       where n.user_a = least('%s'::uuid, '%s'::uuid)
         and n.user_b = greatest('%s'::uuid, '%s'::uuid)
    """ % (a["id"], b["id"], a["id"], b["id"]))
    row = (rows or [{}])[0]
    check("the conversation is PERSISTENT, from this session, with two participants",
          row.get("scope") == "persistent" and row.get("origin") == session
          and int(row.get("participants") or 0) == 2, str(row)[:200])

    # M8-D's boundary, provider-independent and deliberately not exposed over
    # HTTP: there is no calling endpoint, and this asserts the decision only.
    rows = sql("""
      select permitted, coalesce(reason, '') as reason
        from app.call_eligibility('%s'::uuid,
          (select id from app.connections
            where user_a = least('%s'::uuid, '%s'::uuid)
              and user_b = greatest('%s'::uuid, '%s'::uuid)))
    """ % (a["id"], a["id"], b["id"], a["id"], b["id"]))
    check("a call is PERMITTED for the connected, eligible pair (M8-D boundary)",
          bool(rows) and rows[0].get("permitted") is True, str(rows)[:200])
    check("no calling endpoint is deployed and none is reachable",
          http("POST", API + "/functions/v1/calls-start",
               {"apikey": ANON, "x-region": "ca-central-1",
                "content-type": "application/json"}, {})[0] in (404, 401, 403),
          "a calling endpoint answered")

    print("\n=== report")
    narrative = "A specific and identifying sentence, run %s." % base.STAMP
    status, rep = a["call"]("safety-report",
                            {"user_id": b["id"], "reason": "harassment",
                             "narrative": narrative, "also_block": False})
    check("a report is accepted", status == 200 and rep.get("report_id"),
          "%s %s" % (status, str(rep)[:200]))
    check("and it did NOT block, because it was not asked to",
          rep.get("blocked") is False, str(rep)[:200])

    rows = sql("select count(*) as n from app.user_reports where id = '%s'::uuid "
               "and narrative is not null" % rep["report_id"])
    check("the narrative is stored, once", int(rows[0]["n"]) == 1, str(rows)[:200])

    # RULE 50, the part that matters. The audit ledger is append-only and
    # durable; a free-text account of an incident must not be in a record that
    # can never be corrected — and platform logs leave Canada.
    rows = sql("""
      select count(*) as n from audit.events
       where event_type = 'safety.report_submitted'
         and after_state::text like '%%%s%%'
    """ % base.STAMP)
    check("the narrative reached NO audit row", int(rows[0]["n"]) == 0, str(rows)[:200])

    rows = sql("""
      select count(*) as n from audit.events
       where event_type = 'safety.report_submitted'
         and after_state->>'report_id' = '%s'
    """ % rep["report_id"])
    check("but the report IS audited, by opaque id and reason key (positive control)",
          int(rows[0]["n"]) == 1, str(rows)[:200])

    status, bad = a["call"]("safety-report",
                            {"user_id": a["id"], "reason": "other"})
    check("reporting yourself is refused", status == 400, "%s %s" % (status, str(bad)[:160]))

    status, bad = a["call"]("safety-report", {"user_id": b["id"]})
    check("a report with no reason is refused", status == 400,
          "%s %s" % (status, str(bad)[:160]))

    print("\n=== block")
    # Unauthenticated first, while the connection still exists — so the refusal
    # is authorization and not an unreachable target (rule 74).
    status, _ = http("POST", API + "/functions/v1/safety-block",
                     {"apikey": ANON, "x-region": "ca-central-1",
                      "content-type": "application/json"},
                     {"user_id": b["id"]})
    check("an unauthenticated block is refused", status in (401, 403), str(status))

    status, blocked = a["call"]("safety-block", {"user_id": b["id"]})
    check("the block is accepted", status == 200 and blocked.get("blocked") is True,
          "%s %s" % (status, str(blocked)[:200]))
    check("it ended the connection and the match in one transaction",
          blocked.get("connection_ended") is True and blocked.get("match_ended") is True,
          str(blocked)[:200])

    for who in (a, b):
        status, out = who["call"]("connections-list", method="GET")
        check("%s: the connection is gone from BOTH sides" % who["label"],
              status == 200 and len(out.get("connections") or []) == 0,
              "%s %s" % (status, str(out)[:200]))

        status, out = who["call"]("matches-list", method="GET")
        rest = [m for m in (out.get("matches") or [])
                if m.get("counterparty_id") in (a["id"], b["id"])]
        check("%s: the match is gone too" % who["label"], not rest, str(rest)[:200])

    rows = sql("""
      select (select closed_at is not null from app.conversations c
               join app.connections n on n.conversation_id = c.id
              where n.user_a = least('%s'::uuid, '%s'::uuid)
                and n.user_b = greatest('%s'::uuid, '%s'::uuid)) as conversation_closed,
             app.pair_discoverable('%s'::uuid, '%s'::uuid) as forward,
             app.pair_discoverable('%s'::uuid, '%s'::uuid) as backward
    """ % (a["id"], b["id"], a["id"], b["id"],
           a["id"], b["id"], b["id"], a["id"]))
    row = (rows or [{}])[0]
    check("the persistent conversation is closed with it",
          row.get("conversation_closed") is True, str(row)[:200])
    check("and the pair is invisible to each other in BOTH directions",
          row.get("forward") is False and row.get("backward") is False, str(row)[:200])

    # Idempotent, and the same shape for an account that does not exist — so the
    # control cannot be used to probe for accounts.
    status, again = a["call"]("safety-block", {"user_id": b["id"]})
    check("a repeated block is accepted and inert", status == 200,
          "%s %s" % (status, str(again)[:160]))
    status, nobody = a["call"](
        "safety-block", {"user_id": "00000000-0000-0000-0000-0000000000ff"})
    check("blocking an account that does not exist answers the SAME way",
          status == 200 and nobody.get("blocked") is True,
          "%s %s" % (status, str(nobody)[:160]))

    status, self_block = a["call"]("safety-block", {"user_id": a["id"]})
    check("blocking yourself is refused", status == 400,
          "%s %s" % (status, str(self_block)[:160]))

    print("\n%d checks   FAILURES: %d" % (base.CHECKS, base.FAILURES))
    print("  accounts: %s / %s" % (a["email"], b["email"]))
    return 1 if base.FAILURES else 0


if __name__ == "__main__":
    if "SUPABASE_URL" not in os.environ:
        print("set -a; . ./.env; set +a first")
        sys.exit(2)
    sys.exit(main())
