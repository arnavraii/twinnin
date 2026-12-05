#!/usr/bin/env python3
"""review_token.py — a real hosted token for the device review build.

    python -I review_token.py           # prints: <access> <user_id> <refresh> <expires_in>
    python -I review_token.py --id      # prints the user id alone

The device plays as a synthetic account the same way `partner.py` plays as the
other one: a magic link generated through the admin API and immediately
verified, so what the build carries is **a token the auth service issued**, not
an assertion this harness made up. The server still decides everything the
client is allowed to see (rule 6).

The build takes it through `--dart-define=TWINNIN_REVIEW_ACCESS_TOKEN`, and it
expires after an hour — a review that runs long needs a new build, which is
recorded as an observation against the session-resume gate (rule 79).

Lives in the repository rather than in a scratch directory, because a temp
folder can be cleaned between two halves of the same review and then the only
way back to a running device is to reconstruct this from memory.

DEV ONLY. Synthetic accounts on the reserved `.invalid` TLD (rule 59); the keys
come from the environment and are never printed (rule 50).
"""

import json
import os
import sys
import urllib.error
import urllib.request

EMAIL = os.environ.get("REVIEW_EMAIL", "alice.m7@twinnin-dev.invalid")


def post(url: str, headers: dict, body: dict) -> dict:
    request = urllib.request.Request(
        url, data=json.dumps(body).encode(), method="POST"
    )
    request.add_header("content-type", "application/json")
    for key, value in headers.items():
        request.add_header(key, value)
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            raw = response.read().decode()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as error:
        # The body can carry the address that was asked for, so only the status
        # is reported.
        raise SystemExit(f"auth service refused with HTTP {error.code}")


def main() -> int:
    api = os.environ["SUPABASE_URL"].rstrip("/")
    anon = os.environ["SUPABASE_ANON_KEY"]
    service = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
    # The admin endpoint takes the SERVICE key as its apikey, not the anon key.
    admin = {"apikey": service, "authorization": f"Bearer {service}"}

    link = post(
        f"{api}/auth/v1/admin/generate_link",
        admin,
        {"type": "magiclink", "email": EMAIL},
    )
    verified = post(
        f"{api}/auth/v1/verify",
        {"apikey": anon},
        {"type": "magiclink", "email": EMAIL, "token": link.get("email_otp", "")},
    )
    access_token = verified.get("access_token", "")
    user_id = (verified.get("user") or {}).get("id", "")
    if not access_token or not user_id:
        raise SystemExit("the auth service returned no session for the review account")

    # THE REFRESH GRANT TOO. A review build that cannot refresh cannot exercise
    # the refresh path, and the one thing the device has to prove is that a
    # journey survives expiry. This is NOT a longer-lived token — the lifetime
    # is the project's own `jwt_exp`; it is the same renewal a real sign-in
    # gets.
    refresh_token = verified.get("refresh_token", "")
    expires_in = verified.get("expires_in", 3600)

    if "--id" in sys.argv:
        print(user_id)
    else:
        print(f"{access_token} {user_id} {refresh_token} {expires_in}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
