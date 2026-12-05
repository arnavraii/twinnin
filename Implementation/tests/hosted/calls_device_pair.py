"""Builds a connected pair for the M8-D device run, and prints what to build with.

The device user (A) needs a live connection with a persistent conversation, so
that the capture shows the real call entry points on a real connection rather
than a surface assembled for a screenshot. The counterparty (B) is a real DEV
account whose media participant joins the room from the command line during the
run — two-way audio and video are measured at the SFU, not described.

DEV only; accounts are synthetic and on the reserved `.invalid` TLD (rule 59).
No token is printed here: `review_token.py` already owns that job, and nothing in
this file or in a captured frame carries a token value (rule 50).

    set -a; . ./.env; set +a
    python -I tests/hosted/calls_device_pair.py
"""

import sys

sys.path.insert(0, "tests/hosted")

import chat_e2e as chat  # noqa: E402
import new_user_match_e2e as base  # noqa: E402


def main() -> int:
    a = base.build_profile("dev-call-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("dev-call-b", "CA-ON", base.TORONTO, "Bo")
    if a is None or b is None:
        return 1

    _session, conv = chat.connect(a, b)
    if conv is None:
        return 1

    conn = chat.one(
        "select id from app.connections where conversation_id = '%s';" % conv
    )
    if conn is None:
        base.check("the pair has a live connection", False, "none found")
        return 1

    print()
    print("TWINNIN_DEVICE_CONNECTION=%s" % conn)
    print("TWINNIN_DEVICE_CONVERSATION=%s" % conv)
    print("TWINNIN_DEVICE_PARTNER_ID=%s" % b["id"])
    print("TWINNIN_DEVICE_PARTNER=%s" % b["email"])
    print()
    print("Mint the device session for A, then build with it:")
    print("  REVIEW_EMAIL=%s python -I tests/hosted/review_token.py" % a["email"])
    print("  --dart-define=TWINNIN_REVIEW_USER_ID=%s" % a["id"])
    print()
    print("  device user : %s" % a["email"])
    print("  counterparty: %s  (joins the room from the CLI)" % b["email"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
