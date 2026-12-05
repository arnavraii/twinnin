"""venue_fixture_run.py — runs venues_booking_e2e.py under a TEMPORARY, REVERSIBLE switch of
the DEV venue provider to `dev_fixture`, and puts the original configuration back.

    python -I tests/hosted/venue_fixture_run.py      (environment from Implementation/.env)

Approved M11-F decision 3 (2026-11-18): record the original DEV provider configuration, switch
to fixtures, execute the suite, restore the original configuration EVEN IF THE TESTS FAIL, and
verify the restoration independently. Never expose or print an API credential.

How each step avoids handling a secret value:
  * RECORD  — the Management API lists secrets as name + SHA-256 digest, never the value. The
              provider digest is matched against the digests of the two permitted values; the
              Places key's digest is held in memory and only COMPARED, never printed.
  * SWITCH  — only TWINNIN_VENUE_PROVIDER is written. The Places key is not touched.
  * RESTORE — in `finally`, to the value recorded, whatever the suite did.
  * VERIFY  — two independent sources: the secret store's digests (provider back to the recorded
              value; key digest identical to before) AND the deployed endpoint's own report of
              the provider in force, read as a fresh synthetic user.
Exit: 0 suite passed and restored · 1 suite failed · 2 suite not run · 3 restoration NOT verified.
"""

import hashlib
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import new_user_match_e2e as base  # noqa: E402

PROJECT = "xzscnstibtjcdgsygqlt"
NAME = "TWINNIN_VENUE_PROVIDER"
KEY = "TWINNIN_PLACES_API_KEY"
KNOWN = {hashlib.sha256(v.encode()).hexdigest(): v for v in ("google_places", "dev_fixture")}


def mgmt(method, body=None):
    request = urllib.request.Request(
        f"https://api.supabase.com/v1/projects/{PROJECT}/secrets",
        data=None if body is None else json.dumps(body).encode(), method=method,
        headers={"Authorization": "Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"],
                 "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request) as response:
            raw = response.read()
            return response.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as err:
        return err.code, None


def digests():
    status, rows = mgmt("GET")
    if status != 200:
        return None
    return {r["name"]: r.get("value") for r in rows if r["name"] in (NAME, KEY)}


def endpoint_provider(call):
    _code, mode = call("dates-venues", {"areas_only": True})
    return (mode or {}).get("provider", "dev_fixture")


def wait_for(call, want, seconds=90):
    """New function isolates pick up a changed secret; poll until the endpoint agrees."""
    deadline = time.time() + seconds
    while time.time() < deadline:
        if endpoint_provider(call) == want:
            return True
        time.sleep(5)
    return False


def main():
    print("=== record the original configuration")
    before = digests()
    if not before or NAME not in before:
        print("ABORT: could not read the provider secret's digest — nothing was changed")
        return 3
    original = KNOWN.get(before[NAME])
    if original is None:
        print("ABORT: the provider secret holds neither permitted value — nothing was changed")
        return 3
    key_present = KEY in before
    print(f"  {NAME} = {original} (by digest) · {KEY} present: {key_present} (value never read)")

    probe = base.build_profile("vf-probe", "CA-ON", base.NEARBY, "Vi")
    if probe is None:
        print("ABORT: no probe user — nothing was changed")
        return 3
    seen = endpoint_provider(probe["call"])
    print(f"  the deployed endpoint reports provider = {seen}")
    if seen != original:
        print("ABORT: secret store and endpoint disagree before the switch — nothing was changed")
        return 3

    suite = 2
    try:
        print("\n=== switch to dev_fixture (temporary)")
        status, _ = mgmt("POST", [{"name": NAME, "value": "dev_fixture"}])
        print(f"  {NAME}=dev_fixture: http {status}")
        if status not in (200, 201) or not wait_for(probe["call"], "dev_fixture"):
            print("  the endpoint did not report dev_fixture — the suite is NOT RUN")
        else:
            print("\n=== venues_booking_e2e.py")
            here = os.path.dirname(os.path.abspath(__file__))
            suite = subprocess.call([sys.executable, "-I", os.path.join(here, "venues_booking_e2e.py")])
            print(f"\n  suite exit code {suite}")
    finally:
        print("\n=== restore the original configuration (runs whatever the suite did)")
        status, _ = mgmt("POST", [{"name": NAME, "value": original}])
        print(f"  {NAME}={original}: http {status}")

    print("\n=== verify restoration independently")
    after = digests() or {}
    ok_store = KNOWN.get(after.get(NAME)) == original
    ok_key = (KEY in after) == key_present and after.get(KEY) == before.get(KEY)
    ok_live = wait_for(probe["call"], original)
    print(f"  secret store: {NAME} back to {original}: {'PASS' if ok_store else 'FAIL'}")
    print(f"  secret store: {KEY} digest identical to before (not printed): {'PASS' if ok_key else 'FAIL'}")
    print(f"  deployed endpoint reports provider = {original}: {'PASS' if ok_live else 'FAIL'}")
    if not (ok_store and ok_key and ok_live):
        print("RESTORATION NOT VERIFIED — set it by hand: "
              f"python -I tests/hosted/places_secret.py --provider {original}")
        return 3
    return {0: 0, 2: 2}.get(suite, 1)


if __name__ == "__main__":
    sys.exit(main())
