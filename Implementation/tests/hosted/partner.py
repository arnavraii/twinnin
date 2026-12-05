#!/usr/bin/env python3
"""partner.py — the OTHER player, driven from the host while the device plays.

The device is one participant. A two-user game needs a second, and faking them on
the device would prove nothing: the whole claim being evidenced at the renderer
checkpoint is that the stage is driven by **real hosted two-user state**, not by a
local simulation of a partner.

So this acts as bob — a separate synthetic account, its own hosted JWT, calling
the same deployed endpoints the device calls. Nothing here touches the database
directly; it plays.

    python -I partner.py accept       # accept the device's invitation
    python -I partner.py ready        # confirm readiness
    python -I partner.py answer a     # answer the open round with option key 'a'
    python -I partner.py state        # what the server says bob can see

Synthetic data only (rule 59).
"""

import json
import os
import sys
import urllib.error
import urllib.request

API = os.environ["SUPABASE_URL"].rstrip("/")
ANON = os.environ["SUPABASE_ANON_KEY"]
SERVICE = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
EMAIL = os.environ.get("PARTNER_EMAIL", "bob.m7@twinnin-dev.invalid")


def http(method, url, headers, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("content-type", "application/json")
    for k, v in headers.items():
        req.add_header(k, v)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"raw": raw[:300]}


def token():
    """A real token from the hosted auth service, the same way the device got one."""
    _, link = http(
        "POST",
        f"{API}/auth/v1/admin/generate_link",
        {"apikey": SERVICE, "authorization": f"Bearer {SERVICE}"},
        {"type": "magiclink", "email": EMAIL},
    )
    _, verified = http(
        "POST",
        f"{API}/auth/v1/verify",
        {"apikey": ANON},
        {"type": "magiclink", "email": EMAIL, "token": link.get("email_otp", "")},
    )
    return verified.get("access_token", "")


TOKEN = token()


def fn(name, body=None):
    return http(
        "POST",
        f"{API}/functions/v1/{name}",
        {"apikey": ANON, "authorization": f"Bearer {TOKEN}"},
        body or {},
    )


def state():
    _, s = fn("games-state")
    return s


command = sys.argv[1] if len(sys.argv) > 1 else "state"
s = state()

if command == "state":
    print(json.dumps(s, indent=2))

elif command == "accept":
    pending = [i for i in s.get("invitations", []) if i.get("is_invitee")]
    if not pending:
        print("no invitation addressed to this account")
        sys.exit(1)
    print(fn("games-invitation-respond",
             {"invitation_id": pending[0]["id"], "accept": True}))

elif command == "ready":
    sessions = s.get("sessions", [])
    if not sessions:
        print("no active session")
        sys.exit(1)
    print(fn("games-ready", {"session_id": sessions[0]["id"]}))

elif command == "answer":
    # An INDEX (0 or 1) or a literal key. The index form exists because the
    # catalogue's option keys are not uniform — one tranche of fixtures uses
    # `early`/`late` and another `a`/`b` — and a harness that hard-codes a key
    # silently answers the wrong prompt family. The index is resolved against
    # the round the SERVER served, which is the only thing that knows.
    choice = sys.argv[2] if len(sys.argv) > 2 else "0"
    sessions = s.get("sessions", [])
    if not sessions:
        print("no active session")
        sys.exit(1)
    session_id = sessions[0]["id"]
    # Ask for the round the SERVER has open. The partner does not choose a prompt
    # either — it receives the same source and version the device received, in its
    # own locale.
    status, rnd = fn("games-round", {"session_id": session_id})
    if status != 200:
        print("round:", status, rnd)
        sys.exit(1)
    options = [o["option_key"] for o in rnd.get("options", [])]
    key = options[int(choice)] if choice in ("0", "1") and options else choice
    print("round", rnd["round_index"], rnd["prompt_text"], "->", key)
    print(fn("games-answer", {
        "session_id": session_id,
        "round_index": rnd["round_index"],
        "option_key": key,
    }))

else:
    print(__doc__)
    sys.exit(2)
