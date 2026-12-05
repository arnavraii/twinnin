#!/usr/bin/env python3
"""account_management_e2e.py — functional completion (2026-11-25), hosted DEV, through the deployed functions.

Two synthetic people are built from nothing, match, play a game to the end and both say Keep Talking, so a real
connection exists (connection_safety_e2e's chain, imported, never re-proven). Then:

  * account-settings: the person's OWN locale, comfort, region and profile; a language switch and a comfort change
    are stored and read back; an unsupported locale and Spicy are refused as 400s, never 5xx.
  * connections-unmatch: the connection is gone from BOTH people's lists and the match is ended. A repeat, and an
    unmatch of a stranger, get the SAME answer (no probing). No block is recorded.
  * safety-blocks: after a block, the blocker sees the person on their list and the blocked person sees nothing;
    unblock empties the list, restores nothing, and is audited.

PAIRED POSITIVE CONTROLS (rule 74): every "gone" check is preceded by the same read succeeding with the row present.

SYNTHETIC ONLY: `.invalid` accounts (rule 59), LEFT IN PLACE like every hosted harness's. They cannot be deleted
raw: `app.age_eligibility_evidence` is append-only and refuses the cascade (M11-B: a deletion only ever runs through
`privacy.execute_account_deletion`). The first draft tried an Auth delete; the platform answered 23001 and the
teardown check failed, which was the TEST being wrong (rule 58). Teardown instead removes their synthetic location
cells, as the device journeys do, so neither can appear in another run's discovery feed.

    set -a; . ./.env; set +a
    python -I tests/hosted/account_management_e2e.py
"""

import sys
import uuid

sys.path.insert(0, "tests/hosted")

import connection_safety_e2e as cs  # noqa: E402
import new_user_match_e2e as base  # noqa: E402

check = base.check
sql = base.sql


def undiscoverable(uid):
    """Removes the synthetic account's location cell, so it can never surface in another run's feed."""
    sql("delete from app.user_location_cells where user_id = '%s'" % uid)


def ids(listing, key="connections"):
    return [r.get("counterparty_id") for r in (listing.get(key) or [])]


def main():
    print("Functional completion — account management, hosted DEV   run %s" % base.STAMP)
    a = b = None
    try:
        print("\n=== two people, matched, played, connected")
        a = base.build_profile("ama", "CA-ON", base.NEARBY, "Ari")
        b = base.build_profile("amb", "CA-ON", base.TORONTO, "Bea")
        if a is None or b is None:
            return 1
        match_id = cs.match_them(a, b)
        session = match_id and cs.play_to_completion(a, b, match_id)
        if not session:
            return 1
        a["call"]("games-keep-talking", {"session_id": session, "keep": True})
        status, both = b["call"]("games-keep-talking", {"session_id": session, "keep": True})
        if not check("the pair is CONNECTED (mutual)", status == 200 and both.get("outcome") == "mutual", str(both)):
            return 1

        print("\n=== account-settings (AC-02/05/07/10)")
        status, s = a["call"]("account-settings", {})
        check("POSITIVE CONTROL: the person's own settings are served", status == 200 and s.get("locale") == "en-CA",
              "%s %s" % (status, str(s)[:200]))
        check("...with their own jurisdiction, named in both languages",
              (s.get("jurisdiction") or {}).get("code") == "CA-ON"
              and bool((s.get("jurisdiction") or {}).get("name_fr")), str(s)[:200])
        check("...their own profile, for editing", (s.get("profile") or {}).get("display_name") == "Ari", str(s)[:200])
        check("...and comfort defaults to Icebreaker", s.get("comfort") == "icebreaker", str(s)[:200])
        check("...and nothing about anyone else", "counterparty_id" not in str(s) and b["id"] not in str(s))

        status, s = a["call"]("account-settings", {"locale": "fr-CA"})
        check("a language switch is stored and read back", status == 200 and s.get("locale") == "fr-CA",
              "%s %s" % (status, str(s)[:200]))
        rows = sql("select locale from app.users where id = '%s'" % a["id"])
        check("...on the SERVER's copy, which prompts and notifications read", rows and rows[0]["locale"] == "fr-CA",
              str(rows))
        status, out = a["call"]("account-settings", {"locale": "de-DE"})
        check("an unsupported locale is a 400, never a 5xx", status == 400 and out.get("error") == "locale_unsupported",
              "%s %s" % (status, out))
        status, s = a["call"]("account-settings", {"comfort": "flirty"})
        check("a comfort change is stored and read back", status == 200 and s.get("comfort") == "flirty",
              "%s %s" % (status, str(s)[:200]))
        status, out = a["call"]("account-settings", {"comfort": "spicy"})
        check("Spicy is refused as a 400 (FDD 5.9)", status == 400 and out.get("error") == "comfort_invalid",
              "%s %s" % (status, out))
        rows = sql("select count(*)::int as n from audit.events where event_type = 'consent.comfort_changed' "
                   "and subject_id = '%s'" % a["id"])
        check("the comfort change is in the audit ledger (rule 44)", rows and rows[0]["n"] == 1, str(rows))

        print("\n=== connections-unmatch (CN-13, FDD 5.4)")
        for who, other in ((a, b), (b, a)):
            status, out = who["call"]("connections-list", method="GET")
            check("POSITIVE CONTROL: %s sees the connection before unmatch" % who["label"],
                  status == 200 and other["id"] in ids(out), str(out)[:200])
        status, out = a["call"]("connections-unmatch", {"user_id": b["id"]})
        check("unmatch answers 200 {unmatched: true}", status == 200 and out == {"unmatched": True},
              "%s %s" % (status, out))
        for who, other in ((a, b), (b, a)):
            status, out = who["call"]("connections-list", method="GET")
            check("%s: the connection is GONE from the list" % who["label"],
                  status == 200 and other["id"] not in ids(out), str(out)[:200])
        status, out = a["call"]("matches-list", method="GET")
        check("the match is gone from matches-list", status == 200 and b["id"] not in ids(out, "matches"),
              str(out)[:200])
        rows = sql("select count(*)::int as n from app.user_blocks where blocker_id in ('%s','%s')"
                   % (a["id"], b["id"]))
        check("unmatch recorded NO block", rows and rows[0]["n"] == 0, str(rows))
        status, again = a["call"]("connections-unmatch", {"user_id": b["id"]})
        status2, stranger = a["call"]("connections-unmatch", {"user_id": str(uuid.uuid4())})
        check("a repeat and a stranger get the SAME answer (no probing)",
              status == status2 == 200 and again == stranger == {"unmatched": True}, "%s %s" % (again, stranger))
        status, out = a["call"]("connections-unmatch", {"user_id": a["id"]})
        check("unmatching yourself is a 400", status == 400, "%s %s" % (status, out))

        print("\n=== safety-blocks (SF-05)")
        status, out = a["call"]("safety-blocks", {"action": "list"})
        check("POSITIVE CONTROL: the list is served, and empty before any block",
              status == 200 and out.get("blocks") == [], "%s %s" % (status, out))
        a["call"]("safety-block", {"user_id": b["id"]})
        status, out = a["call"]("safety-blocks", {"action": "list"})
        listed = [r for r in (out.get("blocks") or []) if r.get("user_id") == b["id"]]
        check("the blocker sees whom they blocked, by name", status == 200 and listed
              and listed[0].get("display_name") == "Bea", str(out)[:200])
        status, out = b["call"]("safety-blocks", {"action": "list"})
        check("the blocked person sees NOTHING about who blocked them", status == 200 and out.get("blocks") == [],
              str(out)[:200])
        status, out = a["call"]("safety-blocks", {"action": "unblock", "user_id": b["id"]})
        check("unblock answers 200", status == 200 and out.get("unblocked") is True, "%s %s" % (status, out))
        status, out = a["call"]("safety-blocks", {"action": "list"})
        check("...and the list is empty again", status == 200 and out.get("blocks") == [], str(out))
        status, out = a["call"]("connections-list", method="GET")
        check("...and unblock restored NOTHING (still no connection)", b["id"] not in ids(out), str(out)[:200])
        rows = sql("select count(*)::int as n from audit.events where event_type in "
                   "('connection.unmatched', 'safety.block_removed') and actor_id = '%s'" % a["id"])
        check("unmatch and unblock are both in the audit ledger", rows and rows[0]["n"] == 2, str(rows))
        status, out = a["call"]("safety-blocks", {"action": "nope"})
        check("an unknown action is a 400", status == 400, "%s %s" % (status, out))
        return 0
    finally:
        for p in (a, b):
            if p:
                undiscoverable(p["id"])
        if a and b:
            rows = sql("select count(*)::int as n from app.user_location_cells where user_id in ('%s','%s')"
                       % (a["id"], b["id"]))
            check("teardown: neither synthetic account can be discovered again", rows and rows[0]["n"] == 0,
                  str(rows))
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, base.FAILURES))


if __name__ == "__main__":
    rc = main()
    sys.exit(1 if (rc or base.FAILURES) else 0)
