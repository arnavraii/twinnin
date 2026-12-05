"""The counterparty answers the device user's call, as themselves (M8-D).

Through the DEPLOYED `calls-accept` endpoint, signed in as B, so the call the
device then shows as connected was answered by the product rather than by an
UPDATE from the harness. An earlier version of the device script set
`state = 'connected'` in SQL; that is a fixture wearing the costume of evidence,
and it would have passed against a product whose accept path was broken.

Prints the room, so the device script can ask the SFU about it.

    TWINNIN_DEVICE_PARTNER=<email> TWINNIN_DEVICE_CALL=<uuid> \
      python -I tests/hosted/calls_device_accept.py
"""

import os
import sys

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402


def main() -> int:
    email = os.environ.get("TWINNIN_DEVICE_PARTNER", "")
    call_id = os.environ.get("TWINNIN_DEVICE_CALL", "")
    if not email or not call_id:
        print("set TWINNIN_DEVICE_PARTNER and TWINNIN_DEVICE_CALL")
        return 1

    token, _uid = base.new_auth_account(email)
    if not token:
        print("could not sign in as the counterparty")
        return 1

    status, out = base.caller(token)("calls-accept", {"call_id": call_id})
    if not (200 <= status < 300):
        print("accept failed: %s %s" % (status, str(out)[:200]))
        return 1

    join = out.get("join") or {}
    if not join.get("token"):
        print("the accept returned no join grant")
        return 1

    # The token itself is NOT printed (rule 50). What is printed is that one was
    # issued and that it is short-lived, which is what the run needs to know.
    print("  the counterparty accepted through the deployed endpoint")
    print("  state=%s expires_in=%ss" % (out.get("state"), join.get("expires_in")))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
