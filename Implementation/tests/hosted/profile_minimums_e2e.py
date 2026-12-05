#!/usr/bin/env python3
"""profile_minimums_e2e.py — CR-075 mandatory profile completion on DEV, hosted (product owner, 2026-12-05; 0131, 0132).

`tests/sql/660_profile_minimums.sql` proves the rules locally. This checks the DEV project the way the app does —
authenticated HTTP through the gateway, real bytes into the private bucket — as the synthetic Alice (rule 59):

  * `profile-readiness` serves the server's minimums (6 photos, 3 answers) and Alice's counts, with the policy version;
  * `profile-onboarding-complete` REFUSES (409 profile_incomplete) below the minimums — with five photos, with six
    photos and two answers — and a claimed slot whose upload never happened is not a photo (0132);
  * POSITIVE CONTROL: six photos WAITING for review + three answers finish onboarding (200), recorded by the server;
  * waiting photos do not make Alice complete for Discover; six APPROVED ones do (`profile_complete`);
  * removing one takes her out (`profile_complete` false) and never un-finishes onboarding.
Alice is left with six approved photos and three answers, so the other suites still find her discoverable.

    set -a; . ./.env; set +a
    python -I tests/hosted/profile_minimums_e2e.py
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import photo_replace_e2e as h  # noqa: E402

THREE = [
    {"question": "ideal_sunday", "answer": "A long walk and a slow breakfast."},
    {"question": "ask_me_about", "answer": "The sourdough starter I keep alive."},
    {"question": "small_joy", "answer": "Fresh snow."},
]


def main():
    check, sql, http = h.check, h.sql, h.http
    alice_tok, alice_id = h.token(h.ALICE)
    if not alice_tok:
        print("could not obtain a token")
        return 1
    alice = h.caller(alice_tok)

    def upload(shade, hold):
        body = {"content_type": "image/png", "byte_size": len(h.png(shade))}
        status, slot = alice("media-slot", body)
        if status != 200:
            return None
        http("PUT", slot["upload_url"], {"content-type": "image/png"}, raw=h.png(shade))
        status, _ = alice("media-confirm", {"media_id": slot["media_id"], "hold_for_review": hold})
        return slot["media_id"] if status == 200 else None

    def req():
        _, out = alice("profile-readiness", {})
        return out.get("requirements") or {}, out

    print("Profile minimums (CR-075) — hosted")
    check("Alice is a synthetic account", sql(f"select app.is_synthetic_account('{alice_id}') as s")[0]["s"] is True)
    # A fresh start for Alice's photos, answers and finish marker (synthetic fixture; nothing real is touched).
    sql(f"update app.profile_media set state = 'removed', retired_at = coalesce(retired_at, now()) "
        f"where user_id = '{alice_id}' and state in ('pending_review', 'approved')")
    sql(f"update app.profile_media set retired_at = now() where user_id = '{alice_id}' and state = 'rejected' "
        f"and retired_at is null")
    sql(f"update app.profiles set onboarding_completed_at = null where user_id = '{alice_id}'")
    alice("profile-upsert", {"display_name": "Alice", "gender_identity": "woman", "bio": "Test fixture profile."})
    alice("interests-set", {"tags": ["hiking", "cooking", "wine", "dogs"]})
    alice("profile-prompts-set", {"answers": []})

    r, _ = req()
    check("readiness serves the server's minimums and the policy version",
          r.get("min_public_photos") == 6 and r.get("min_answers") == 3 and r.get("policy_version") == 1, str(r))
    check("a fresh profile has nothing counted and is not finished",
          r.get("photos_counted") == 0 and r.get("answers") == 0 and r.get("onboarding_completed") is False, str(r))

    print("\n=== below the minimums, finishing is refused")
    status, slot = alice("media-slot", {"content_type": "image/png", "byte_size": len(h.png(20))})
    check("a CLAIMED slot whose upload never happened is not a photo (0132)",
          status == 200 and req()[0].get("photos_counted") == 0, str(req()[0]))
    alice("media-remove", {"media_id": slot["media_id"]})
    ids = [upload(30 + i * 10, True) for i in range(5)]
    status, out = alice("profile-onboarding-complete", {})
    check("five photos: refused (409 profile_incomplete)", status == 409 and "profile_incomplete" in str(out),
          f"{status} {str(out)[:120]}")
    ids.append(upload(90, True))
    alice("profile-prompts-set", {"answers": THREE[:2]})
    status, out = alice("profile-onboarding-complete", {})
    check("six photos and two answers: still refused", status == 409, f"{status} {str(out)[:120]}")

    print("\n=== six WAITING photos + three answers finish onboarding")
    alice("profile-prompts-set", {"answers": THREE})
    r, full = req()
    check("onboarding met, Discover not (photos waiting)",
          r.get("photos_counted") == 6 and r.get("photos_approved") == 0 and r.get("answers") == 3
          and r.get("onboarding_met") is True and r.get("discover_met") is False, str(r))
    check("...and the profile is not complete for Discover", full.get("profile_complete") is False, str(full)[:200])
    status, out = alice("profile-onboarding-complete", {})
    check("POSITIVE CONTROL: finishing is accepted (200)", status == 200 and out.get("completed") is True,
          f"{status} {str(out)[:120]}")
    check("...and recorded by the server", req()[0].get("onboarding_completed") is True)

    print("\n=== Discover needs six APPROVED photos")
    for mid in ids:
        sql(f"select app.review_media('{mid}', true, 'profile-minimums-e2e')")
    r, full = req()
    check("POSITIVE CONTROL: six approved + three answers — complete for Discover",
          r.get("discover_met") is True and full.get("profile_complete") is True, str(r))
    status, _ = alice("media-remove", {"media_id": ids[0]})
    r, full = req()
    check("removing one takes the profile out of Discover",
          status == 200 and r.get("discover_met") is False and full.get("profile_complete") is False, str(r))
    check("...and never un-finishes onboarding", r.get("onboarding_completed") is True, str(r))

    # Leave Alice discoverable for the other suites: six approved photos and three answers.
    mid = upload(200, True)
    sql(f"select app.review_media('{mid}', true, 'profile-minimums-e2e')")
    check("cleanup: Alice is back at six approved photos and three answers", req()[0].get("discover_met") is True)
    print("")
    print(f"{h.CHECKS} checks   FAILURES: {h.FAILURES}")
    return 1 if h.FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
