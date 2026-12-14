#!/usr/bin/env python3
"""request_gate_e2e.py — 0137, hosted, through the gateway with real sign-ins (synthetic DEV accounts only).

No REQUEST until the six profile essentials are complete (owner, 2026-12-10):
   * readiness reports the person's OWN essentials and `may_send_requests`;
   * without "Looking for", a Spark (like) and joining Game Now are refused 403 `profile_essentials_incomplete`;
   * a PASS is never refused;
   * POSITIVE CONTROL: with it back, the same Spark passes the gate.
The likes and passes target an id that does not exist, so nothing is recorded about anybody (the gate runs before
the subject is looked at). Bob's details are restored in `finally` and verified.

    set -a; . ./.env; set +a
    python -I tests/hosted/request_gate_e2e.py
"""

import json
import os
import sys
import uuid

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import photo_replace_e2e as h  # noqa: E402


def main():
    check = h.check
    bob = h.caller(h.token(h.BOB)[0])
    nobody = str(uuid.uuid4())

    st, before = bob("profile-details", {})
    original = {k: v for k, v in (before.get("details") or {}).items()
                if k not in ("user_id", "updated_at") and v not in (None, False, "not_specified")}
    check("Bob's own details are served", st == 200, str(st))
    # Synthetic Bob is given any essential he lacks (CR-082 added height and lifestyle), and keeps them after.
    needed = {"intent": "long_term", "height_cm": 178, "smoking": "never", "drinking": "socially",
              "cannabis": "never"}
    missing = {k: v for k, v in needed.items() if not original.get(k)}
    if missing:
        original = {**original, **missing, **({"intent_public": True} if "intent" in missing else {})}
        bob("profile-details-set", {"details": original})

    try:
        st, ready = bob("profile-readiness", {})
        ess = ready.get("essentials") or {}
        check("POSITIVE CONTROL: with every essential, readiness says he may send",
              st == 200 and ess.get("complete") is True and ess.get("may_send_requests") is True, json.dumps(ess))
        st, r = bob("discovery-decide", {"subject_id": nobody, "decision": "like"})
        check("POSITIVE CONTROL: his Spark passes the gate (200, no match — the subject does not exist)",
              st == 200 and r.get("matched") is False, f"{st} {r}")

        # Remove "Looking for" (the whole set is replaced, without it).
        without = {k: v for k, v in original.items() if k not in ("intent", "intent_public")}
        st, _ = bob("profile-details-set", {"details": without})
        check("'Looking for' removed for the test", st == 200, str(st))
        st, ready = bob("profile-readiness", {})
        ess = ready.get("essentials") or {}
        check("readiness reports 'Looking for' missing and that he may NOT send",
              ess.get("looking_for") is False and ess.get("may_send_requests") is False, json.dumps(ess))
        check("...and he stays discoverable-eligible: the essentials are not a Discover gate",
              (ready.get("requirements") or {}).get("intent_required") is False)
        st, r = bob("discovery-decide", {"subject_id": nobody, "decision": "like"})
        check("a Spark is REFUSED 403 profile_essentials_incomplete",
              st == 403 and "profile_essentials_incomplete" in json.dumps(r), f"{st} {r}")
        st, r = bob("discovery-decide", {"subject_id": nobody, "decision": "pass"})
        check("a PASS is never refused", st == 200, f"{st} {r}")
        st, r = bob("games-now", {"action": "enter", "game_type": "would_you_rather"})
        check("joining Game Now is REFUSED 403 profile_essentials_incomplete",
              st == 403 and "profile_essentials_incomplete" in json.dumps(r), f"{st} {r}")

        # CR-082 (0139): height and each lifestyle answer are essentials too — each refused on its own.
        for key in ("height_cm", "smoking", "drinking", "cannabis"):
            fact = "height" if key == "height_cm" else key
            st, _ = bob("profile-details-set", {"details": {k: v for k, v in original.items()
                                                            if k not in (key, key.replace("_cm", "") + "_public")}})
            st, ready = bob("profile-readiness", {})
            ess = ready.get("essentials") or {}
            st2, r = bob("discovery-decide", {"subject_id": nobody, "decision": "like"})
            check(f"without {fact}: readiness says missing, and a Spark is REFUSED 403",
                  ess.get(fact) is False and ess.get("may_send_requests") is False and st2 == 403,
                  f"{json.dumps(ess)} {st2}")
        bob("profile-details-set", {"details": {**original, "smoking": "prefer_not_to_say",
                                                "smoking_public": False}})
        st, ready = bob("profile-readiness", {})
        ess = ready.get("essentials") or {}
        check("POSITIVE CONTROL: 'Prefer not to say' is an answer — he may send again",
              ess.get("smoking") is True and ess.get("may_send_requests") is True, json.dumps(ess))
    finally:
        bob("profile-details-set", {"details": original})
        st, back = bob("profile-details", {})
        check("Bob's details are restored", (back.get("details") or {}).get("intent") == original.get("intent"))

    print(f"\n{h.CHECKS} checks   FAILURES: {h.FAILURES}")
    return 1 if h.FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
