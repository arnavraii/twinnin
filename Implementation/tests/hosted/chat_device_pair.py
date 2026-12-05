"""Builds a connected pair with a message already waiting, for the device run.

The device user (A) needs a conversation that already has something in it, so
the capture shows a THREAD rather than an empty surface — and the message has to
arrive from the counterparty as themselves, through the deployed endpoint, so
that what is on screen is a real incoming message.

Prints the defines the device build needs, and the conversation id the device
script asserts against. DEV only; accounts are synthetic and on the reserved
`.invalid` TLD (rule 59). No token is printed here: the device session is minted
separately by `review_token.py`, which already owns that job, and nothing in
this file or in a captured frame carries a token value (rule 50).

    set -a; . ./.env; set +a
    python -I tests/hosted/chat_device_pair.py
"""

import sys
import uuid

sys.path.insert(0, "tests/hosted")

import chat_e2e as chat  # noqa: E402
import new_user_match_e2e as base  # noqa: E402


def main() -> int:
    a = base.build_profile("dev-chat-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("dev-chat-b", "CA-ON", base.TORONTO, "Bo")
    if a is None or b is None:
        return 1

    session, conv = chat.connect(a, b)
    if conv is None:
        return 1

    # The counterparty speaks first, as themselves, through the deployed
    # endpoint. Writing the row directly would make the capture a picture of a
    # fixture rather than of the product.
    for line in (
        "I did not expect us to agree on that one.",
        "Free tomorrow evening?",
    ):
        status, _ = b["call"](
            "chat-send",
            {"conversation_id": conv, "body": line,
             "client_token": str(uuid.uuid4())},
        )
        if not base.check("Bo's message was accepted", 200 <= status < 300, str(status)):
            return 1

    print()
    print("TWINNIN_DEVICE_CONVERSATION=%s" % conv)
    print()
    print("Mint the device session for A, then build with it:")
    print("  REVIEW_EMAIL=%s python -I tests/hosted/review_token.py" % a["email"])
    print("  --dart-define=TWINNIN_REVIEW_USER_ID=%s" % a["id"])
    print()
    print("  device user : %s" % a["email"])
    print("  counterparty: %s" % b["email"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
