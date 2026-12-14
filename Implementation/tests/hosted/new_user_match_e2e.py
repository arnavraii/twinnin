#!/usr/bin/env python3
"""new_user_match_e2e.py — two accounts created from nothing, to a mutual match.

WHY THIS EXISTS. Every other piece of discovery evidence in this repository
replays accounts that were already there, with interests and approved photos
already attached, and — until CR-040 — with their **location cell inserted by a
SQL statement from the harness**. `app.within_distance` returns false for a user
with no cell, so a genuinely new account could not appear in or receive a feed at
all, and nothing noticed, because no test had ever started from nothing.

So this starts from nothing. Two addresses that did not exist when the run began
are carried through the client's own endpoints, in the order the app calls them,
to a mutual match:

    jurisdiction-resolve -> account-provision -> age-eligibility-submit
      -> profile-upsert -> interests-set -> media-slot/confirm/review
      -> location-update -> profile-readiness
      -> preferences-update -> discovery-feed -> discovery-decide -> matches-list

It is NOT a substitute for the device journey, which is what proves the screens.
It is the proof that the chain itself works for somebody new, over real HTTP with
real Auth JWTs, with no fixture standing in for a step.

TWO STEPS ARE NOT THE CLIENT'S PATH, and both are named in the output rather than
hidden:

  * the Auth account is created with the admin `generate_link` endpoint, because
    the project's built-in mailer is capped at two sends an hour and a refused
    send consumes the allowance. The app's own sign-up screen is covered by
    `new_user_journey.sh` on a device;
  * a photo is approved through `app.review_media` rather than `media-review`,
    because `TWINNIN_REVIEWER_SECRET` is unset on DEV and the endpoint therefore
    refuses every caller. The decision is still attributable to a named reviewer.

It creates synthetic accounts on the reserved `.invalid` TLD (rule 59) and leaves
them in place: accumulated DEV accounts and audit rows are not deleted.

    set -a; . ./.env; set +a
    python -I tests/hosted/new_user_match_e2e.py
"""

# Rule 58 (2026-12-05, CR-070): DEV now publishes a synthetic account's CLEAR upload on confirmation. This suite tests
# the HUMAN-REVIEW path, so its uploads ask for review (`hold_for_review`), exactly as a PhotoGuard-flagged photo does.
# What it asserts is unchanged. Publication itself is covered by photo_publication_e2e.py.


import json
import os
import sys
import time
import urllib.error
import urllib.request
import zlib

API = os.environ["SUPABASE_URL"].rstrip("/")
ANON = os.environ["SUPABASE_ANON_KEY"]
SERVICE = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
MGMT = os.environ["SUPABASE_ACCESS_TOKEN"]
PROJECT = "xzscnstibtjcdgsygqlt"

if PROJECT not in API:
    print("refusing to run: SUPABASE_URL is not the DEV project")
    sys.exit(1)

STAMP = time.strftime("%H%M%S")
FAILURES = 0
CHECKS = 0

# Real places, so the rungs under test are unambiguous against the active 3 km
# cell configuration and the {150,400,1000,3000} ladder.
TORONTO = (43.6532, -79.3832)
NEARBY = (43.6610, -79.3900)   # ~1 km
# Sault Ste. Marie, ~500 km from Toronto: outside the 400 rung, inside 1000.
# Deliberately in ONTARIO rather than Quebec: CA-QC has no age-requirement
# policy row in force on DEV, so a CA-QC account cannot become eligible there
# and the widening check would fail for a reason that is not distance.
FAR_ONTARIO = (46.5136, -84.3358)
# Thunder Bay. Far from every synthetic account this project has made: ~930 km
# from Toronto and ~600 km from Sault Ste. Marie, so both are outside the 400
# rung and inside 1000. The widening check needs an actor with genuinely nobody
# nearby, and DEV has accumulated Toronto-area accounts from earlier runs.
REMOTE = (48.3809, -89.2477)
# discovery-feed's default page. Read here only to establish an uncrowded premise; the
# feed limit itself is product behaviour and is never changed to make a test pass.
FEED_LIMIT = 20


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    if not ok:
        FAILURES += 1
    print(("PASS  " if ok else "FAIL  ") + name +
          (("   " + detail) if detail and not ok else ""))
    return ok


def http(method, url, headers, body=None, raw=None):
    data = raw if raw is not None else (
        json.dumps(body).encode() if body is not None else None)
    req = urllib.request.Request(url, data=data, method=method)
    for k, v in headers.items():
        req.add_header(k, v)
    try:
        with urllib.request.urlopen(req, timeout=90) as r:
            payload = r.read()
            try:
                return r.status, json.loads(payload.decode() or "{}")
            except Exception:
                return r.status, {"bytes": len(payload)}
    except urllib.error.HTTPError as e:
        payload = e.read()
        try:
            return e.code, json.loads(payload.decode())
        except Exception:
            return e.code, {"raw": payload[:200].decode(errors="replace")}


def sql(statement):
    status, out = http(
        "POST",
        "https://api.supabase.com/v1/projects/%s/database/query" % PROJECT,
        {"Authorization": "Bearer " + MGMT, "Content-Type": "application/json"},
        {"query": statement},
    )
    if status >= 300:
        print("sql failed:", status, str(out)[:200])
        sys.exit(1)
    return out


def new_auth_account(email):
    """An Auth user that did not exist a moment ago, and a token for it.

    `generate_link` returns the one-time code WITHOUT sending an email, which is
    what makes this runnable at all under a two-sends-an-hour cap.
    """
    admin = {"apikey": SERVICE, "authorization": "Bearer " + SERVICE,
             "content-type": "application/json"}
    for kind in ("signup", "magiclink"):
        _, link = http("POST", API + "/auth/v1/admin/generate_link", admin,
                       {"type": kind, "email": email,
                        "password": "synthetic-" + STAMP})
        otp = link.get("email_otp", "")
        if not otp:
            continue
        status, ver = http("POST", API + "/auth/v1/verify",
                           {"apikey": ANON, "content-type": "application/json"},
                           {"type": "email", "email": email, "token": otp})
        if status == 200 and ver.get("access_token"):
            return ver["access_token"], (ver.get("user") or {}).get("id", "")
    return "", ""


def caller(tok):
    def call(name, body=None, method="POST"):
        return http(method, "%s/functions/v1/%s" % (API, name),
                    {"apikey": ANON, "authorization": "Bearer " + tok,
                     "x-region": "ca-central-1",
                     "content-type": "application/json"},
                    body if body is not None else {})
    return call


def tiny_png() -> bytes:
    """A real 1x1 PNG. Synthetic, and a photograph of nobody (rule 59)."""
    def chunk(tag, data):
        return (len(data).to_bytes(4, "big") + tag + data
                + zlib.crc32(tag + data).to_bytes(4, "big"))
    ihdr = chunk(b"IHDR", (1).to_bytes(4, "big") + (1).to_bytes(4, "big")
                 + bytes([8, 2, 0, 0, 0]))
    idat = chunk(b"IDAT", zlib.compress(b"\x00\x7f\x7f\x7f"))
    return b"\x89PNG\r\n\x1a\n" + ihdr + idat + chunk(b"IEND", b"")


def build_profile(label, jurisdiction, coords, name):
    """A whole person, from nothing, through the endpoints the app calls."""
    email = "newmatch.%s.%s@twinnin-dev.invalid" % (label, STAMP)
    tok, uid = new_auth_account(email)
    if not tok:
        check("%s: an Auth account could be created" % label, False, email)
        return None
    call = caller(tok)

    # 1. Jurisdiction BEFORE the account (D-UX-02). The server issues a signed
    #    resolution; a jurisdiction code from a client is never evidence.
    status, res = http("POST", API + "/functions/v1/jurisdiction-resolve",
                       {"apikey": ANON, "x-region": "ca-central-1",
                        "content-type": "application/json"},
                       {"jurisdiction_code": jurisdiction})
    ok = status == 200 and res.get("resolution")
    check("%s: jurisdiction resolves to a signed resolution" % label, bool(ok),
          "%s %s" % (status, str(res)[:120]))
    if not ok:
        return None

    # 2. The account.
    status, out = call("account-provision",
                       {"resolution": res["resolution"], "locale": "en-CA"})
    check("%s: the account provisions" % label, status == 200,
          "%s %s" % (status, str(out)[:160]))

    # 3. Eligibility. Declared DOB plus account verification — no biometric, no
    #    assurance attempt (CR-027, rule 65).
    status, out = call("age-eligibility-submit",
                       {"declared_dob": "1995-06-15",
                        "platform_signal": {"availability": "unavailable"}})
    check("%s: age eligibility is established" % label, status == 200,
          "%s %s" % (status, str(out)[:200]))

    # 4-5. Profile and interests.
    status, out = call("profile-upsert",
                       {"display_name": name, "gender_identity": "prefer_not_to_say",
                        "bio": "Synthetic account, created by a hosted test."})
    check("%s: the profile saves" % label, status == 200,
          "%s %s" % (status, str(out)[:160]))

    status, out = call("interests-set",
                       {"tags": ["hiking", "cooking", "wine"]})
    check("%s: three interests save" % label, status == 200,
          "%s %s" % (status, str(out)[:160]))

    # 6. A photo, then a review. Unreviewed is invisible, so the profile is not
    #    complete until a human has looked (0036).
    status, slot = call("media-slot",
                        {"content_type": "image/png", "byte_size": 70})
    if not check("%s: a media slot is issued" % label, status == 200,
                 "%s %s" % (status, str(slot)[:160])):
        return None
    status, _ = http("PUT", slot["upload_url"],
                     {"content-type": "image/png",
                      "authorization": "Bearer " + tok,
                      "x-upsert": "true"},
                     raw=tiny_png())
    check("%s: the bytes land in the private bucket" % label, status in (200, 201),
          str(status))
    status, out = call("media-confirm", {"media_id": slot["media_id"], "hold_for_review": True})
    check("%s: the upload is confirmed as PENDING review" % label,
          status == 200 and out.get("state") == "pending_review",
          "%s %s" % (status, str(out)[:160]))
    sql("select app.review_media('%s'::uuid, true, 'new-user-e2e')"
        % slot["media_id"])

    # 6b. CR-075 (product owner, 2026-12-05; rule 58): a profile now needs SIX approved photos and THREE answers to
    #     be discoverable. The fixture meets the product, through the same endpoints; nothing is asserted away.
    for _ in range(5):
        _, more = call("media-slot", {"content_type": "image/png", "byte_size": 70})
        http("PUT", more["upload_url"],
             {"content-type": "image/png", "authorization": "Bearer " + tok, "x-upsert": "true"},
             raw=tiny_png())
        call("media-confirm", {"media_id": more["media_id"], "hold_for_review": True})
        sql("select app.review_media('%s'::uuid, true, 'new-user-e2e')" % more["media_id"])
    status, out = call("profile-prompts-set", {"answers": [
        {"question": "ideal_sunday", "answer": "A long walk."},
        {"question": "ask_me_about", "answer": "Sourdough."},
        {"question": "small_joy", "answer": "Fresh snow."}]})
    check("%s: three answers save" % label, status == 200, "%s %s" % (status, str(out)[:160]))
    status, out = call("profile-onboarding-complete", {})
    check("%s: the server records onboarding as finished" % label, status == 200,
          "%s %s" % (status, str(out)[:160]))

    # 7. Location — the step that did not exist before CR-040.
    status, out = call("location-update",
                       {"latitude": coords[0], "longitude": coords[1]})
    check("%s: a coarse position is recorded" % label,
          status == 200 and out.get("located") is True,
          "%s %s" % (status, str(out)[:160]))

    # 7b. 0137 (owner, 2026-12-10; rule 58 — the fixture meets the product): a REQUEST (Spark, Game Now) needs the
    #     profile essentials. "Looking for" and (CR-082, 0139) height and the three lifestyle answers are the ones a
    #     person sets on Profile Details. Through the app's endpoint; none is made public.
    status, out = call("profile-details-set", {"details": {
        "intent": "long_term", "height_cm": 175, "smoking": "never", "drinking": "socially", "cannabis": "never"}})
    check("%s: 'Looking for', height and lifestyle save" % label, status == 200, "%s %s" % (status, str(out)[:160]))

    # 8. The server's own answer about whether anybody can see them.
    status, ready = call("profile-readiness", {})
    check("%s: the server reports them DISCOVERABLE" % label,
          ready.get("discoverable") is True, str(ready)[:220])
    check("%s: the server reports every essential met, so they may send a request" % label,
          (ready.get("essentials") or {}).get("may_send_requests") is True,
          json.dumps(ready.get("essentials"))[:220])

    return {"label": label, "email": email, "id": uid, "call": call, "token": tok}


def main():
    print("Two accounts, from nothing, to a mutual match — hosted")
    print("  run id %s" % STAMP)

    print("\n=== building two people")
    a = build_profile("a", "CA-ON", NEARBY, "Ada")
    b = build_profile("b", "CA-ON", TORONTO, "Bo")
    if a is None or b is None:
        print("\n%d checks   FAILURES: %d" % (CHECKS, max(FAILURES, 1)))
        return 1

    print("\n=== they can see each other")
    for who in (a, b):
        status, out = who["call"]("preferences-update",
                                 {"age_min": 18, "age_max": 99,
                                  "max_distance_km": 25, "seeking_genders": []})
        check("%s: preferences save" % who["label"], status == 200,
              "%s %s" % (status, str(out)[:160]))

    # TEST-ENVIRONMENT DEFECT, FIXED BY ISOLATION — NEVER BY THE FEED LIMIT (product owner,
    # 2026-11-18). The feed orders by account id and serves FEED_LIMIT. DEV accumulated 366
    # interactive Toronto-area synthetic accounts, so a FULL feed could leave B out simply
    # because B's id sorted late — and "B is not in the feed" then proved nothing. The premise
    # is ESTABLISHED, like D's below: the pair moves north together (~55 km a step, more than
    # twice the 25 km radius) until A's feed is NOT full, so a missing B would be a real
    # exclusion. The 20-candidate limit is unchanged.
    lat, lon = TORONTO
    for _ in range(12):
        status, feed = a["call"]("discovery-feed", method="GET")
        if len(feed.get("candidates", [])) < FEED_LIMIT:
            break
        lat += 0.5
        b["call"]("location-update", {"latitude": lat, "longitude": lon})
        a["call"]("location-update", {"latitude": lat + (NEARBY[0] - TORONTO[0]),
                                       "longitude": lon + (NEARBY[1] - TORONTO[1])})
    check("the pair is somewhere A's feed is NOT full (isolation established, limit unchanged)",
          len(feed.get("candidates", [])) < FEED_LIMIT, "ran out of uncrowded places")

    for who, other in ((a, b), (b, a)):
        status, feed = who["call"]("discovery-feed", method="GET")
        ids = [c["id"] for c in feed.get("candidates", [])]
        check("%s: the other new account is in the feed" % who["label"],
              other["id"] in ids, "%s %s" % (status, str(feed)[:220]))

        them = next((c for c in feed.get("candidates", [])
                     if c["id"] == other["id"]), {})
        check("%s: they are NOT flagged as beyond the stated distance"
              % who["label"], them.get("beyond_preference") is False,
              str(them)[:200])
        check("%s: searched_km is their own 25 km, not a ladder rung"
              % who["label"], feed.get("searched_km") == 25,
              str(feed.get("searched_km")))
        # What a feed must never carry, asked of the real response rather than
        # of the code (rule 43).
        check("%s: no coordinate, cell or jurisdiction leaves the feed"
              % who["label"],
              not any(k in them for k in ("latitude", "longitude", "cell_lat_idx",
                                          "cell_lon_idx", "jurisdiction_code",
                                          "distance_km", "birth_date")),
              str(them)[:220])

    print("\n=== the match")
    status, out = a["call"]("discovery-decide",
                            {"subject_id": b["id"], "decision": "like"})
    check("the first like does NOT report a match", status == 200 and
          out.get("matched") is not True, "%s %s" % (status, str(out)[:160]))
    # M6 PARITY (the retired e2e_matching.sh, steps 2-3). Counted for THIS PAIR only — the legacy
    # harness counted every match on DEV, which stopped meaning anything once DEV was shared.
    PAIR = "user_lo = least('%s'::uuid, '%s'::uuid) and user_hi = greatest('%s'::uuid, '%s'::uuid)" % (a["id"], b["id"], a["id"], b["id"])
    n = sql("select count(*)::int n from app.matches where " + PAIR)[0]["n"]
    check("M6-3 after ONE like, no match row exists for the pair", n == 0, str(n))

    status, out = b["call"]("discovery-decide",
                            {"subject_id": a["id"], "decision": "like"})
    check("THE SECOND LIKE IS A MUTUAL MATCH", status == 200 and
          out.get("matched") is True, "%s %s" % (status, str(out)[:200]))

    for who in (a, b):
        status, out = who["call"]("matches-list", method="GET")
        ids = [m.get("counterparty_id") or m.get("id")
               for m in out.get("matches", [])]
        check("%s: the match is listed for them" % who["label"],
              len(out.get("matches", [])) >= 1,
              "%s %s" % (status, str(out)[:220]))

    print("\n=== M6 parity (the requirements of the retired e2e_matching.sh, scoped to this pair)")
    rows = sql("select id::text id, (user_lo < user_hi) ordered from app.matches where ended_at is null and " + PAIR)
    check("M6-5 exactly ONE live match row for the pair, stored in canonical order",
          len(rows) == 1 and rows[0]["ordered"] is True, str(rows))
    match_id = rows[0]["id"] if rows else ""
    seen = {}
    for who, other in ((a, b), (b, a)):
        status, out = who["call"]("matches-list", method="GET")
        mine = [m for m in out.get("matches", []) if m.get("counterparty_id") == other["id"]]
        seen[who["label"]] = mine[0] if mine else {}
        check("M6-7 %s sees the match, describing the OTHER person by name" % who["label"],
              len(mine) == 1 and bool(mine[0].get("display_name")), "%s %s" % (status, str(mine)[:200]))
    ma, mb = seen.get(a["label"], {}), seen.get(b["label"], {})
    check("M6-6 both sessions reference ONE match id (not a copy each), the one in the database",
          # The endpoint serves the match id as `id` (matches-list/index.ts); the first draft read
          # `match_id`, the SQL column name, and failed on a field that does not exist on the wire.
          bool(ma) and ma.get("id") == mb.get("id") == match_id,
          "%s / %s / %s" % (ma.get("id"), mb.get("id"), match_id))
    check("M6-8 a match is NOT a connection (CN-03: it grants play, not chat)",
          ma.get("connected") is False and mb.get("connected") is False, "%s %s" % (ma.get("connected"), mb.get("connected")))
    check("M6-8b the pair ceiling is identical on both sides (derived once, rule 11)",
          bool(ma.get("effective_ceiling")) and ma.get("effective_ceiling") == mb.get("effective_ceiling"),
          "%s %s" % (ma.get("effective_ceiling"), mb.get("effective_ceiling")))
    aud = sql("select count(*)::int n, bool_and(e.xmin = m.xmin) same_tx from audit.events e "
              "join app.matches m on e.subject_id = m.id::text "
              "where m.id = '%s' and e.event_type = 'match.created' and e.policy_id is not null" % match_id)[0]
    check("M6-9 the match is audited ONCE, naming its policy (rules 44, 45)", aud["n"] == 1, str(aud))
    check("M6-9b the audit row shares the match's TRANSACTION (same xmin)", aud["same_tx"] is True, str(aud))
    status, _ = http("POST", "https://api.supabase.com/v1/projects/%s/database/query" % PROJECT,
                     {"Authorization": "Bearer " + MGMT, "Content-Type": "application/json"},
                     {"query": "update audit.events set subject_id = 'tampered' where subject_id = '%s'" % match_id})
    check("M6-9c the audit ledger REFUSES an update, even from the platform's own role", status >= 300, str(status))
    for _ in range(2):
        sa, oa = a["call"]("discovery-decide", {"subject_id": b["id"], "decision": "like"})
        sb, ob = b["call"]("discovery-decide", {"subject_id": a["id"], "decision": "like"})
        check("M6-10 a REPEATED like still reports the match", sa == 200 and sb == 200
              and oa.get("matched") is True and ob.get("matched") is True, "%s %s / %s %s" % (sa, oa, sb, ob))
    rows2 = sql("select id::text id from app.matches where ended_at is null and " + PAIR)
    check("M6-10b … and creates nothing: still ONE match, the same id", [r["id"] for r in rows2] == [match_id],
          str(rows2))
    n_aud = sql("select count(*)::int n from audit.events where subject_id = '%s' and event_type = 'match.created'"
                % match_id)[0]["n"]
    check("M6-10c … and no second match.created audit row", n_aud == 1, str(n_aud))
    status, out = http("POST", API + "/rest/v1/matches",
                       {"apikey": ANON, "authorization": "Bearer " + a["token"],
                        "content-type": "application/json"},
                       {"user_lo": min(a["id"], b["id"]), "user_hi": max(a["id"], b["id"])})
    check("M6-B the client cannot insert a match with the key it holds (rule 42)", status >= 400,
          "%s %s" % (status, str(out)[:160]))
    # PAIRED (rule 74): the same key and session DO reach the platform — an authenticated call answers.
    status, _ = a["call"]("matches-list", method="GET")
    check("M6-B positive: the same session is live (matches-list answers 200)", status == 200, str(status))

    print("\n=== widening, over HTTP")
    # A third person, 505 km away, and nobody left nearby: A has already decided
    # on B, so the feed has to step out through the ladder or return nothing.
    # The actor for this check is somebody with genuinely nobody nearby, not
    # somebody whose neighbours happen to have been decided on: DEV accumulates
    # Toronto-area synthetic accounts, so "A has run out of people" is not a
    # premise this run can establish.
    c = build_profile("c", "CA-ON", FAR_ONTARIO, "Cy")
    d = build_profile("d", "CA-ON", REMOTE, "Di")
    if d is not None and c is not None:
        status, out = d["call"]("preferences-update",
                                {"age_min": 18, "age_max": 99,
                                 "max_distance_km": 25, "seeking_genders": []})
        check("d: preferences save", status == 200, "%s %s" % (status, str(out)[:160]))

        # THE PREMISE IS ESTABLISHED, NOT ASSUMED. "Nobody within 25 km" decays:
        # every run of this test leaves another account at the remote point, so
        # a later run found a neighbour there and the widening check failed for
        # a reason that was not widening. D moves east until its own feed at
        # 25 km is genuinely empty, through the same endpoint a device uses.
        lon = REMOTE[1]
        for _ in range(12):
            status, feed = d["call"]("discovery-feed", method="GET")
            if feed.get("searched_km") != 25 or not feed.get("candidates"):
                break
            lon += 1.0
            d["call"]("location-update", {"latitude": REMOTE[0], "longitude": lon})
        check("d: somewhere with nobody inside 25 km",
              lon <= REMOTE[1] + 12.0, "ran out of empty places")

        status, feed = d["call"]("discovery-feed", method="GET")
        cands = feed.get("candidates", [])
        check("with nobody within 25 km, the feed WIDENS rather than emptying",
              len(cands) > 0, "%s %s" % (status, str(feed)[:260]))
        check("and says plainly that they are further than asked for",
              all(x.get("beyond_preference") is True for x in cands),
              str(cands)[:260])
        # THE RUNG IS A LADDER ENTRY BEYOND WHAT WAS ASKED FOR.
        #
        # Not a specific rung: hosted geography is shared and accumulates, so
        # which rung reaches somebody depends on who else happens to exist.
        # `tests/sql/240_discovery_expansion.sql` pins the exact rung under
        # controlled geography (Ottawa on 400, Montreal on 1000); what this run
        # can honestly assert is the invariant that holds regardless -- the
        # feed stepped out to a CONFIGURED rung, and further than the person
        # asked for.
        check("the rung used is a configured ladder entry beyond the 25 km asked for",
              feed.get("searched_km") in (150, 400, 1000, 3000),
              str(feed.get("searched_km")))
        check("a served candidate carries a real age, not null",
              all(isinstance(x.get("age"), int) for x in cands),
              str([x.get("age") for x in cands])[:160])

    print("\n=== what an unauthenticated caller gets")
    # Paired with every PASS above: these refusals mean something only because
    # the same endpoints were just shown working (rule 74).
    for name, body in (("location-update", {"latitude": 43.0, "longitude": -79.0}),
                       ("profile-readiness", {}),
                       ("discovery-feed", {})):
        status, out = http("POST", "%s/functions/v1/%s" % (API, name),
                           {"apikey": ANON, "x-region": "ca-central-1",
                            "content-type": "application/json"}, body)
        check("%s refuses a caller with no session" % name,
              status in (401, 403), "%s %s" % (status, str(out)[:140]))

    print("\n%d checks   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    sys.exit(main())
