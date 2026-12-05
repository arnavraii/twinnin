#!/usr/bin/env python3
"""places_key_restriction.py — proves the DEV Places key's API restriction by behaviour.

    gcloud services api-keys get-key-string KEY_ID --format="value(keyString)" \\
      | python -I tests/hosted/places_key_restriction.py PLACE_ID

A console screenshot of "restricted to Places API (New)" says what was configured; this says
what Google enforces. Paired, so neither result can be an accident of an unreachable target:

  POSITIVE — a Places Details call with only the `id` field (Place Details Essentials IDs
             Only, which Google bills at no charge) succeeds with the key;
  NEGATIVE — the same key calling an API that IS ENABLED on the project but NOT on the key
             (Identity Toolkit) is refused as blocked by the key's restriction, not as
             "API not enabled".

The key arrives on stdin, is held in this process's memory, sent in a header, and never
printed, logged or written.
"""

import json
import re
import sys
import urllib.error
import urllib.request


def get(url, headers):
    req = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"{}")


def main(argv):
    key = sys.stdin.read().strip()
    if not re.fullmatch(r"AIza[0-9A-Za-z_-]{35}", key):
        print("refused: stdin is not shaped like a Google API key")
        return 1
    place = argv[0]

    status, out = get(
        "https://places.googleapis.com/v1/places/%s" % place,
        {"X-Goog-Api-Key": key, "X-Goog-FieldMask": "id"},
    )
    ok_pos = status == 200 and out.get("id") == place
    print("%s  POSITIVE: the key reaches Places (IDs only): http %s"
          % ("PASS" if ok_pos else "FAIL", status))

    # Identity Toolkit's ordinary key-authenticated endpoint: a key that may use the API
    # gets a 400 about the empty request; a key that may not gets a 403 naming the block.
    req = urllib.request.Request(
        "https://identitytoolkit.googleapis.com/v1/accounts:lookup",
        data=b"{}",
        method="POST",
        headers={"X-Goog-Api-Key": key, "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req) as r:
            status, out = r.status, {}
    except urllib.error.HTTPError as e:
        raw = e.read() or b"{}"
        try:
            status, out = e.code, json.loads(raw)
        except ValueError:
            status, out = e.code, {}
    err = out.get("error", {})
    reasons = [d.get("reason") for d in err.get("details", []) if isinstance(d, dict)]
    blocked = status == 403 and ("API_KEY_SERVICE_BLOCKED" in reasons
                                 or "blocked" in err.get("message", "").lower())
    print("%s  NEGATIVE: the key is BLOCKED from an enabled non-Places API: http %s %s"
          % ("PASS" if blocked else "FAIL", status, ",".join(r for r in reasons if r)))
    return 0 if ok_pos and blocked else 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
