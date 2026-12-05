"""Sends one message as the counterparty, for the M8-C device capture.

Through the deployed endpoint as themselves, so the notification the device
check then inspects was produced by the product rather than written into a
table by the harness.

    TWINNIN_DEVICE_PARTNER=<email> TWINNIN_DEVICE_CONVERSATION=<uuid> \
      python -I tests/hosted/notifications_device_send.py
"""

import os
import sys
import uuid

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402


def main() -> int:
    email = os.environ.get("TWINNIN_DEVICE_PARTNER", "")
    conv = os.environ.get("TWINNIN_DEVICE_CONVERSATION", "")
    if not email or not conv:
        print("set TWINNIN_DEVICE_PARTNER and TWINNIN_DEVICE_CONVERSATION")
        return 1

    token, _uid = base.new_auth_account(email)
    if not token:
        print("could not sign in as the counterparty")
        return 1

    status, out = base.caller(token)(
        "chat-send",
        {"conversation_id": conv,
         "body": "Sent while the device was watching.",
         "client_token": str(uuid.uuid4())},
    )
    if not (200 <= status < 300):
        print("send failed: %s %s" % (status, str(out)[:200]))
        return 1
    print("  the counterparty sent a message through the deployed endpoint")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
