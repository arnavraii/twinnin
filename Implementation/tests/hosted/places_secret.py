#!/usr/bin/env python3
"""places_secret.py — sets the DEV Places key and the venue provider as function secrets.

    # the key arrives on STDIN, straight from gcloud, and is never echoed or printed:
    gcloud services api-keys get-key-string KEY_ID --format="value(keyString)" \\
      | python -I tests/hosted/places_secret.py --key-from-stdin

    # switch the DEV provider (no key involved):
    python -I tests/hosted/places_secret.py --provider google_places
    python -I tests/hosted/places_secret.py --provider dev_fixture

**The key never touches a file, an argument or a log.** Not an argument, because arguments
are visible in process listings and shell history; not a file, because a file is something
that gets committed. It goes from gcloud's stdout into this process's stdin and from here
into Supabase's secret store over TLS, and only its LENGTH and PREFIX SHAPE are reported.

DEV ONLY. The project ref is the Canadian DEV project; the access token is read from the
environment and never printed (rule 50).
"""

import json
import os
import re
import sys
import urllib.error
import urllib.request

PROJECT = "xzscnstibtjcdgsygqlt"


def put(secrets):
    request = urllib.request.Request(
        f"https://api.supabase.com/v1/projects/{PROJECT}/secrets",
        data=json.dumps(secrets).encode(),
        method="POST",
        headers={
            "Authorization": "Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"],
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(request) as response:
            return response.status
    except urllib.error.HTTPError as err:
        return err.code


def main(argv):
    if "--key-from-stdin" in argv:
        key = sys.stdin.read().strip()
        # A SHAPE CHECK, so a gcloud error message is never stored as a key.
        if not re.fullmatch(r"AIza[0-9A-Za-z_-]{35}", key):
            print("refused: stdin is not shaped like a Google API key (length %d)" % len(key))
            return 1
        status = put([{"name": "TWINNIN_PLACES_API_KEY", "value": key}])
        print("TWINNIN_PLACES_API_KEY set: http %s (39 chars, AIza-shaped)" % status)
        return 0 if status in (200, 201) else 1

    if "--provider" in argv:
        value = argv[argv.index("--provider") + 1]
        if value not in ("google_places", "dev_fixture"):
            print("refused: unknown provider")
            return 1
        status = put([{"name": "TWINNIN_VENUE_PROVIDER", "value": value}])
        print("TWINNIN_VENUE_PROVIDER=%s: http %s" % (value, status))
        return 0 if status in (200, 201) else 1

    print(__doc__)
    return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
