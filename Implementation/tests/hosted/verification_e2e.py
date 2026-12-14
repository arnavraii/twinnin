"""verification_e2e.py — 0140 (CR-085) against HOSTED DEV, through the gateway: video selfie verification, built
DISABLED, exercised with a SYNTHETIC capture only (an abstract generated image — nobody's face, rule 59).

    python -I tests/hosted/verification_e2e.py

Creates its OWN synthetic owner and moderator operators (deactivated in `finally`) and its own synthetic account.

  CLOSED (as shipped): status says nothing is available; a consent, a start and a reward redemption are REFUSED;
    a withdrawal WORKS (rule 57: never blocked, even with every switch off).
  OPEN for the run (video_verification on DEV only, restored in `finally` and verified): the verification consent is
    accepted while AI training stays refused (its own gate); five prompts, centre first; the server-named upload; the
    capture waits for a human.
  REVIEW: a moderator is forbidden; the owner's queue shows the capture and the person's approved photos as SIGNED
    links that serve (positive control, rule 74) and never a path; a rejection needs a reason code; the approval
    DELETES the capture (Storage's own listing) and makes the person PHOTO VERIFIED; it is audited.
  WITHDRAWAL ends PHOTO VERIFIED. Teardown: the account is deleted through the audited DEV path.
"""

import io
import json
import sys
import urllib.request

from PIL import Image, ImageDraw

sys.path.insert(0, "tests/hosted")

import admin_dev  # noqa: E402
import new_user_match_e2e as base  # noqa: E402
from restriction_e2e import op, sign_in  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")
FAILURES = 0
CHECKS = 0


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name, "" if ok or not detail else "  — %s" % detail))
    if not ok:
        FAILURES += 1
    return ok


def fetch(url):
    try:
        with urllib.request.urlopen(url, timeout=20) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, b""
    except Exception:  # noqa: BLE001
        return None, b""


def synthetic_capture() -> bytes:
    """A strip of five abstract panels, one per prompt — no person, no face."""
    im = Image.new("RGB", (640, 160), (20, 18, 16))
    d = ImageDraw.Draw(im)
    for i in range(5):
        d.ellipse([i * 128 + 24, 30, i * 128 + 104, 130], fill=(200 - i * 25, 160, 90 + i * 20))
    out = io.BytesIO()
    im.save(out, "JPEG", quality=80)
    return out.getvalue()


def switch(on: bool):
    base.sql("select policy.set_feature_availability('video_verification', %s, 'verification_e2e', "
             "'hosted E2E: set for this run only (the owner''s setting is restored in finally)')"
             % ("true" if on else "false"))


def switch_state() -> bool:
    return base.sql("select available from policy.feature_availability where feature = 'video_verification'")[0][
        "available"]


def main() -> int:
    # The owner may have opened verification on DEV (CR-085). Remember it; the run closes it to test the CLOSED state
    # and puts back EXACTLY what was there.
    was_open = switch_state()
    owner = admin_dev.operator("verifyowner", "owner", "Verification e2e")
    moderator = admin_dev.operator("verifymod", "moderator", "Verification e2e moderator")
    if not check("the run's own synthetic owner and moderator operators exist", bool(owner and moderator)):
        return 1
    a = None
    try:
        a = base.build_profile("verify", "CA-ON", base.NEARBY, "Verify")
        if a is None:
            return 1
        call = a["call"]

        # ---------------------------------------------------------------- CLOSED, as shipped
        switch(False)
        st, s = call("verification", {"action": "status"})
        check("CLOSED: status answers and nothing is available",
              st == 200 and s.get("video_available") is False and s.get("training_available") is False
              and s.get("reward_available") is False and s.get("photo_verified") is False, "%s %s" % (st, s))
        st, r = call("verification", {"action": "consent", "kind": "video_verification", "notice_version": 1})
        check("CLOSED: a verification consent is REFUSED 403 feature_unavailable",
              st == 403 and (r or {}).get("error") == "feature_unavailable", "%s %s" % (st, r))
        st, r = call("verification", {"action": "start"})
        check("CLOSED: a start is REFUSED", st == 403, "%s %s" % (st, r))
        st, r = call("verification", {"action": "redeem"})
        check("CLOSED: the reward is REFUSED 403 reward_unavailable",
              st == 403 and (r or {}).get("error") == "reward_unavailable", "%s %s" % (st, r))
        st, r = call("verification-withdraw", {"kind": "video_verification"})
        check("CLOSED: a WITHDRAWAL still works (rule 57)", st == 200 and (r or {}).get("withdrawn") is True,
              "%s %s" % (st, r))

        # ---------------------------------------------------------------- OPEN for this run (DEV only)
        switch(True)
        st, s = call("verification", {"action": "status"})
        check("OPEN: verification available; training OFFERED (CR-086) but collection and reward CLOSED",
              s.get("video_available") is True and s.get("training_offered") is True
              and s.get("training_available") is False and s.get("reward_available") is False, str(s))
        st, r = call("verification", {"action": "consent", "kind": "ai_training", "notice_version": 1})
        check("a training consent needs the verification consent first (409)",
              st == 409 and (r or {}).get("error") == "video_consent_required", "%s %s" % (st, r))
        st, r = call("verification", {"action": "consent", "kind": "video_verification",
                                      "notice_version": s.get("video_notice_version")})
        check("POSITIVE CONTROL: the verification consent is recorded", st == 200, "%s %s" % (st, r))
        st, r = call("verification", {"action": "consent", "kind": "ai_training", "notice_version": 1})
        check("the optional training consent is RECORDED like production (CR-086)", st == 200, "%s %s" % (st, r))
        st, att = call("verification", {"action": "start"})
        prompts = (att or {}).get("prompts") or []
        check("five prompts, centre first", st == 200 and len(prompts) == 5 and prompts[0] == "centre",
              "%s %s" % (st, att))
        attempt = (att or {}).get("attempt_id")
        blob = synthetic_capture()
        for part in ("selfie", "video"):
            st, up = call("verification", {"action": "upload", "attempt_id": attempt, "content_type": "image/jpeg",
                                           "part": part})
            check("the server signs the %s upload (the client never names a path)" % part,
                  st == 200 and "verification-captures" in (up or {}).get("upload_url", ""), "%s %s" % (st, up))
            st, _ = base.http("PUT", up["upload_url"], {"content-type": "image/jpeg", "x-upsert": "true",
                                                        "authorization": "Bearer " + a["token"]}, raw=blob)
            check("the synthetic %s uploads" % part, st in (200, 201), str(st))
        st, r = call("verification", {"action": "confirm", "attempt_id": attempt, "byte_size": len(blob),
                                      "selfie_byte_size": len(blob),
                                      "meta": {"camera": "synthetic", "synthetic": True, "width": 640,
                                               "height": 160, "device_id": "never-kept"}})
        check("confirmed: the capture waits for a human", st == 200, "%s %s" % (st, r))
        meta = base.sql("select capture_meta m from app.photo_verification_attempts where id = '%s'" % attempt)[0]["m"]
        check("only allow-listed metadata is kept", "device_id" not in json.dumps(meta), json.dumps(meta))

        # ---------------------------------------------------------------- REVIEW
        mod = sign_in(moderator["email"], moderator["password"])
        code, out = op(mod, "admin-verification", {"action": "queue"})
        check("a MODERATOR is forbidden", code == 403, "http %s %s" % (code, out))
        own = sign_in(owner["email"], owner["password"])
        code, out = op(own, "admin-verification", {"action": "queue"})
        item = next((x for x in (out or {}).get("attempts", []) if x.get("attempt_id") == attempt), None)
        check("POSITIVE CONTROL: the owner's queue holds the capture", code == 200 and item is not None,
              "http %s %s" % (code, str(out)[:200]))
        status, _ = fetch(item["selfie_url"]) if item and item.get("selfie_url") else (None, b"")
        check("the signed SELFIE link serves the image beside the video", status == 200, "http %s" % status)
        check("...with prompts, the synthetic flag and NO storage path",
              item and item["prompts"] == prompts and item["synthetic"] is True
              and "storage_path" not in json.dumps(out) and "capture_path" not in json.dumps(out))
        status, body = fetch(item["capture_url"]) if item else (None, b"")
        check("the signed capture link serves the synthetic image", status == 200 and body[:2] == b"\xff\xd8",
              "http %s" % status)
        refs = (item or {}).get("reference_urls") or []
        status, _ = fetch(refs[0]) if refs else (None, b"")
        check("...and a reference link serves an approved profile photo", status == 200, "http %s" % status)
        code, out = op(own, "admin-verification", {"action": "decide", "attempt_id": attempt, "approve": False})
        check("a rejection needs a reason code", code == 400 and (out or {}).get("error") == "reason_required",
              "http %s %s" % (code, out))
        code, out = op(own, "admin-verification", {"action": "decide", "attempt_id": attempt, "approve": True})
        check("approve: decided, the capture KEPT (CR-087), nothing copied (training use closed)",
              code == 200 and (out or {}).get("capture") == "kept" and (out or {}).get("copied") is None,
              "http %s %s" % (code, out))
        status, listed = base.http("POST", base.API + "/storage/v1/object/list/verification-captures",
                                   {"apikey": base.SERVICE, "authorization": "Bearer " + base.SERVICE,
                                    "content-type": "application/json"}, {"prefix": a["id"]})
        check("...BOTH parts are still in the bucket (Storage's own listing)",
              status == 200 and len([o for o in (listed or []) if o.get("name")]) == 2, "http %s %s" % (status, listed))
        code, lib = op(own, "admin-verification", {"action": "library"})
        mine = [c for c in (lib or {}).get("captures", []) if c.get("attempt_id") == attempt]
        check("the library lists the selfie and the video, each LABELLED allowed for AI training (consent given first)",
              code == 200 and sorted(c["part"] for c in mine) == ["selfie", "video"]
              and all(c["training_allowed"] is True for c in mine) and "storage_path" not in json.dumps(lib),
              "http %s %s" % (code, str(mine)[:200]))
        st, r = call("verification-withdraw", {"kind": "ai_training"})
        code, lib = op(own, "admin-verification", {"action": "library"})
        mine = [c for c in (lib or {}).get("captures", []) if c.get("attempt_id") == attempt]
        check("a TRAINING withdrawal flips both labels to NOT allowed and keeps the captures",
              st == 200 and len(mine) == 2 and all(c["training_allowed"] is False for c in mine), str(mine)[:200])
        led = base.sql("select count(*) n from audit.events where event_type = 'verification.decided' "
                       "and subject_id = '%s'" % a["id"])[0]["n"]
        check("the decision is audited", int(led) == 1, str(led))
        st, s = call("verification", {"action": "status"})
        check("the person is PHOTO VERIFIED", s.get("photo_verified") is True and s.get("state") == "approved", str(s))
        code, out = op(own, "admin-verification", {"action": "decide", "attempt_id": attempt, "approve": True})
        check("an already-decided attempt is refused", code == 409, "http %s %s" % (code, out))

        # ---------------------------------------------------------------- WITHDRAWAL
        st, r = call("verification-withdraw", {"kind": "video_verification"})
        st2, s = call("verification", {"action": "status"})
        check("withdrawal ends PHOTO VERIFIED", st == 200 and s.get("photo_verified") is False, str(s))
        status, listed = base.http("POST", base.API + "/storage/v1/object/list/verification-captures",
                                   {"apikey": base.SERVICE, "authorization": "Bearer " + base.SERVICE,
                                    "content-type": "application/json"}, {"prefix": a["id"]})
        st, r2 = call("verification", {"action": "erase"})
        check("the DEV-only ERASE works on a database marked dev (0144)",
              st == 200 and (r2 or {}).get("erased") is True, "%s %s" % (st, r2))
        st, s2 = call("verification", {"action": "status"})
        check("...after it: nothing kept, no attempt, no live consent",
              s2.get("captures_kept") == 0 and s2.get("state") == "none" and s2.get("video_consent") is False
              and s2.get("dev_erase") is True, str(s2))
        check("...and DELETES every kept capture (Storage's own listing)",
              status == 200 and not [o for o in (listed or []) if o.get("name")] and (r or {}).get("deleted") == 2,
              "http %s %s %s" % (status, listed, r))
    finally:
        switch(was_open)
        check("the DEV switch is restored to the owner's setting (verified)", switch_state() is was_open,
              "was %s" % was_open)
        if a is not None:
            for r in base.sql("select storage_path p from app.profile_media where user_id = '%s'" % a["id"]) or []:
                base.http("DELETE", base.API + "/storage/v1/object/profile-media/" + r["p"],
                          {"apikey": base.SERVICE, "authorization": "Bearer " + base.SERVICE})
            base.sql("select app.delete_test_account((select id from app.operators where auth_subject = '%s'), "
                     "'%s', 'verification_e2e teardown')" % (owner["auth_subject"], a["id"]))
            left = base.sql("select count(*) n from app.users where id = '%s'" % a["id"])[0]["n"]
            check("teardown: the synthetic account is gone (consents removed by the deletion cascade)",
                  int(left) == 0, str(left))
        for o in (owner, moderator):
            if o:
                base.sql("update app.operators set active = false, deactivated_at = now() where auth_subject = '%s'"
                         % o["auth_subject"])
        check("teardown: the run's operators are deactivated",
              not base.sql("select bool_or(active) a from app.operators where auth_subject in ('%s', '%s')"
                           % (owner["auth_subject"], moderator["auth_subject"]))[0]["a"])
    print("\nCHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
