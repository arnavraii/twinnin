#!/usr/bin/env bash
# account_provisioning.sh — CR-035, hosted.
#
# THE BLIND SPOT THIS EXISTS TO CLOSE. Every suite before this one seeds `app.users`
# directly in SQL, and every device run used a review token for a pre-provisioned
# fixture. Both bypass account creation entirely, which is why a defect that made every
# real sign-in useless passed 69/69 hosted checks and 144 client tests.
#
# So this suite is built on the opposite rule: **it never seeds `app.users`, and it starts
# every case from a genuinely fresh Auth identity.** It asserts the absence first —
# `auth.users` present, `app.users` absent — because a regression that pre-provisions
# would otherwise pass silently, which is exactly how the defect survived.
#
# Rule 74 throughout: every negative is paired with a positive control proving the path is
# live, and an UNKNOWN is never a pass.
#
# Requires: SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY, SUPABASE_ACCESS_TOKEN.

set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

PASS=0
FAIL=0
REF="${SUPABASE_PROJECT_REF:-xzscnstibtjcdgsygqlt}"
REGION_HDR="x-region: ca-central-1"

# Every Auth identity this suite mints, so none survives the run.
#
# These are synthetic accounts on the reserved `.invalid` TLD and the fiction 555-01xx
# range (rule 59), but leaving them behind would still grow app.users on every run and
# quietly change the starting state of the next one — which is how a fixture blind spot
# gets built, not avoided. Deleting the Auth user cascades to app.users.
CREATED_IDS=""

cleanup() {
  for id in $CREATED_IDS; do
    curl -s -o /dev/null -X DELETE "$SUPABASE_URL/auth/v1/admin/users/$id" -H "apikey: $SUPABASE_SERVICE_ROLE_KEY" -H "authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY"
  done
}
# On success, on failure and on interrupt. A teardown that only runs on the happy path
# leaves exactly the accounts a failing run most needs cleared before the retry.
trap cleanup EXIT INT TERM

ok()   { PASS=$((PASS+1)); printf '  PASS  %s\n' "$1"; }
bad()  { FAIL=$((FAIL+1)); printf '  FAIL  %s\n' "$1"; }
note() { printf '        %s\n' "$1"; }

# A SQL read through the Management API, because `app` is not on the Data API (rule 73)
# and this suite must be able to see the row it is asserting the absence of.
sql() {
  python -I - "$1" <<'PY'
import os, sys, json, urllib.request, urllib.error
ref = os.environ.get("SUPABASE_PROJECT_REF", "xzscnstibtjcdgsygqlt")
req = urllib.request.Request(
    f"https://api.supabase.com/v1/projects/{ref}/database/query",
    data=json.dumps({"query": sys.argv[1]}).encode(), method="POST",
    headers={"Authorization": "Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"],
             "Content-Type": "application/json"})
try:
    # COMPACT. The assertions below grep for "a":1, and json.dumps' default
    # separators emit "a": 1 — a space that made ten correct results read as
    # failures on the first run.
    print(json.dumps(json.load(urllib.request.urlopen(req, timeout=45)),
                     separators=(",", ":")))
except urllib.error.HTTPError as e:
    print(json.dumps({"_error": e.code, "_body": e.read()[:200].decode()}))
except Exception as e:
    print(json.dumps({"_error": type(e).__name__}))
PY
}

# Pulls the signed resolution out of a response body.
#
# Shell tools rather than python: curl writes through Git Bash's /tmp mount and a Windows
# python resolves the same literal path to C:\tmp, so the file one wrote is not the file
# the other opens. That mismatch read as "no resolution issued" on the first run.
resolution_from() {
  grep -o '"resolution":"[^"]*"' "$1" | head -1 | cut -d'"' -f4
}

api() { # method path bearer body
  curl -s -o /tmp/ap_body -w '%{http_code}' -X "$1" \
    -H "apikey: $SUPABASE_ANON_KEY" -H "Authorization: Bearer $3" \
    -H "Content-Type: application/json" -H "$REGION_HDR" \
    ${4:+-d "$4"} "$SUPABASE_URL$2"
}

# ---------------------------------------------------------------- fresh identities
# A genuinely new Auth user per method, on the reserved `.invalid` TLD and the fiction
# 555-01xx range (rule 59). Nothing here touches app.users.
mint() { # method -> prints "<token> <user_id>"
  python -I - "$1" <<'PY'
import os, sys, json, time, urllib.request, urllib.error, secrets
base = os.environ["SUPABASE_URL"]; srv = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
anon = os.environ["SUPABASE_ANON_KEY"]; method = sys.argv[1]

def post(path, body, key):
    req = urllib.request.Request(base + path, data=json.dumps(body).encode(),
        headers={"apikey": key, "Authorization": "Bearer " + key,
                 "Content-Type": "application/json"})
    for _ in range(3):
        try:
            return json.load(urllib.request.urlopen(req, timeout=30))
        except urllib.error.HTTPError as e:
            print("ERR", e.code, e.read()[:120].decode()); return None
        except Exception:
            time.sleep(3)
    return None

tag = secrets.token_hex(4)
if method == "phone":
    # A test-OTP pair configured on the project: no SMS provider, no third party.
    # The number is FIXED, because sms_test_otp pairs are configuration rather than
    # something a run can invent — so the identity is made fresh by deleting the
    # previous run's account first. Without this the phone case silently tests an
    # already-provisioned user, which is the exact blind spot this suite exists to
    # close, reappearing inside the suite that closes it.
    phone, code = "+15555550100", "123456"
    req = urllib.request.Request(
        base + "/auth/v1/admin/users?page=1&per_page=200",
        headers={"apikey": srv, "Authorization": "Bearer " + srv})
    try:
        for u in json.load(urllib.request.urlopen(req, timeout=30)).get("users", []):
            if u.get("phone") in (phone, phone.lstrip("+")):
                d = urllib.request.Request(
                    base + "/auth/v1/admin/users/" + u["id"], method="DELETE",
                    headers={"apikey": srv, "Authorization": "Bearer " + srv})
                urllib.request.urlopen(d, timeout=30)
    except Exception:
        pass
    post("/auth/v1/otp", {"phone": phone, "create_user": True}, anon)
    s = post("/auth/v1/verify", {"type": "sms", "phone": phone, "token": code}, anon)
else:
    # Email and Google both arrive as an email-identified Auth user. Google's real
    # consent screen cannot be driven headlessly, so the GOOGLE case proves the same
    # provisioning path for an identity created exactly as the callback creates one —
    # and the browser legs are proved separately on a device.
    email = f"prov-{method}-{tag}@twinnin.invalid"
    link = post("/auth/v1/admin/generate_link", {"type": "magiclink", "email": email}, srv)
    if not link: raise SystemExit("mint failed")
    s = post("/auth/v1/verify",
             {"type": "email", "email": email, "token": link["email_otp"]}, anon)

if not s: raise SystemExit("mint failed")
print(s["access_token"], s["user"]["id"])
PY
}

echo "CR-035 — account provisioning, hosted. Fresh identities only; app.users never seeded."
echo

# ---------------------------------------------------------------- §1 anonymous refused
echo "§1  the public endpoint, and what it refuses"
code=$(api POST /functions/v1/jurisdiction-resolve "$SUPABASE_ANON_KEY" '{"jurisdiction_code":"CA-ON"}')
if [ "$code" = "200" ] && grep -q '"registration_available":true' /tmp/ap_body; then
  ok "jurisdiction-resolve answers an anonymous caller (positive control: the path is live)"
else
  bad "jurisdiction-resolve did not answer anonymously (HTTP $code)"; note "$(head -c 160 /tmp/ap_body)"
fi

# It must not leak release internals. Rule 73: policy is internal at any grant level.
if grep -qE '"(release_state|gates_passed|approver|policy_version|policy_id)"' /tmp/ap_body; then
  bad "the PUBLIC endpoint leaked release or policy internals"
else
  ok "the public response carries no release state, gate count, approver or policy version"
fi

code=$(api POST /functions/v1/jurisdiction-resolve "$SUPABASE_ANON_KEY" '{"jurisdiction_code":"CA-ZZ"}')
if [ "$code" = "200" ] && grep -q '"registration_available":false' /tmp/ap_body; then
  ok "an unknown jurisdiction answers 'not available' rather than enumerating"
else
  bad "an unknown jurisdiction did not answer not-available (HTTP $code)"
fi

# account-provision with no credential at all.
code=$(api POST /functions/v1/account-provision "" '{"resolution":"x"}')
if [ "$code" = "401" ]; then
  ok "an anonymous caller cannot provision (401)"
else
  bad "an anonymous provision attempt returned $code, not 401"
fi
echo

# ---------------------------------------------------------------- §2-§4 per method
for METHOD in email phone google; do
  echo "§   a fresh $METHOD identity"
  read -r TOKEN AUID <<<"$(mint "$METHOD")"
  CREATED_IDS="$CREATED_IDS $AUID"
  if [ -z "${TOKEN:-}" ] || [ "${TOKEN:-}" = "ERR" ]; then
    bad "$METHOD: could not mint a fresh Auth identity"; echo; continue
  fi

  # THE ASSERTION THAT CLOSES THE BLIND SPOT. auth present, app absent, before anything.
  before=$(sql "select (select count(*) from auth.users where id='$AUID') a,
                       (select count(*) from app.users  where id='$AUID') d")
  if echo "$before" | grep -q '"_error"'; then
    bad "$METHOD: could not read the database — UNAVAILABLE, not a pass"; note "$before"; echo; continue
  fi
  if echo "$before" | grep -q '"a":1' && echo "$before" | grep -q '"d":0'; then
    ok "$METHOD: auth.users present, app.users ABSENT — the fixture blind spot is not in play"
  else
    bad "$METHOD: the starting state was not a fresh unprovisioned identity: $before"
  fi

  # An ordinary endpoint must refuse an authenticated-but-unprovisioned caller. This is
  # the defect's signature, and it must survive the repair.
  code=$(api POST /functions/v1/age-eligibility-status "$TOKEN" '{}')
  if [ "$code" = "401" ]; then
    ok "$METHOD: an ordinary endpoint still refuses an unprovisioned caller (401)"
  else
    bad "$METHOD: an unprovisioned caller reached an ordinary endpoint (HTTP $code)"
  fi

  # Forged and absent resolutions, before the real one.
  code=$(api POST /functions/v1/account-provision "$TOKEN" '{"resolution":"forged.signature"}')
  if [ "$code" = "400" ]; then
    ok "$METHOD: a forged jurisdiction resolution is refused"
  else
    bad "$METHOD: a forged resolution returned $code, not 400"
  fi
  code=$(api POST /functions/v1/account-provision "$TOKEN" '{}')
  if [ "$code" = "400" ]; then
    ok "$METHOD: a missing jurisdiction resolution is refused"
  else
    bad "$METHOD: a missing resolution returned $code, not 400"
  fi

  # The real resolution, then provisioning.
  api POST /functions/v1/jurisdiction-resolve "$SUPABASE_ANON_KEY" '{"jurisdiction_code":"CA-ON"}' >/dev/null
  RES=$(resolution_from /tmp/ap_body)
  if [ -z "$RES" ]; then bad "$METHOD: no resolution issued"; echo; continue; fi

  code=$(api POST /functions/v1/account-provision "$TOKEN" "{\"resolution\":\"$RES\",\"locale\":\"en-CA\"}")
  if [ "$code" = "200" ] && grep -q '"created":true' /tmp/ap_body; then
    ok "$METHOD: provisioned (created=true)"
  else
    bad "$METHOD: provisioning returned $code"; note "$(head -c 200 /tmp/ap_body)"
  fi

  # Provisioning must NOT make anyone interactive.
  if grep -q '"age_eligibility_state":"unknown"' /tmp/ap_body; then
    ok "$METHOD: the new account is age-eligibility unknown — provisioning grants nothing"
  else
    bad "$METHOD: a freshly provisioned account is not 'unknown'"
  fi

  # The row and its audit entry, read from the database rather than inferred.
  after=$(sql "select (select count(*) from app.users where id='$AUID') d,
                      (select count(*) from audit.events
                        where event_type='user.provisioned' and subject_id='$AUID'
                          and actor_type='service') v,
                      (select count(*) from app.users
                        where id='$AUID' and age_eligibility_state='unknown') u")
  if echo "$after" | grep -q '"d":1' && echo "$after" | grep -q '"v":1'; then
    ok "$METHOD: app.users created and audited transactionally as actor=service"
  else
    bad "$METHOD: the row or its audit event is missing: $after"
  fi

  # Idempotence: the retry a client makes after an uncertain network result.
  code=$(api POST /functions/v1/account-provision "$TOKEN" "{\"resolution\":\"$RES\",\"locale\":\"en-CA\"}")
  if [ "$code" = "200" ] && grep -q '"created":false' /tmp/ap_body; then
    ok "$METHOD: a retry reconciles to the same account (created=false)"
  else
    bad "$METHOD: a retry returned $code"; note "$(head -c 160 /tmp/ap_body)"
  fi
  dupes=$(sql "select count(*) c from app.users where id='$AUID'")
  if echo "$dupes" | grep -q '"c":1'; then
    ok "$METHOD: still exactly one account row after the retry"
  else
    bad "$METHOD: the retry duplicated something: $dupes"
  fi

  # A MALFORMED correlation id must not fail the request.
  #
  # Run here, on an account that already exists, so it exercises the header and only
  # the header — a 200 with created=false.
  #
  # This is the defect the first device run found and every curl check missed: the
  # client sent sixteen hex characters, several domain functions pass that value into a
  # `uuid` parameter, and provisioning 500'd after doing its work. curl sent no header
  # at all, so the server generated its own and the whole class was invisible. The
  # header is sent here deliberately, in the shape the client actually used.
  api POST /functions/v1/jurisdiction-resolve "$SUPABASE_ANON_KEY" '{"jurisdiction_code":"CA-ON"}' >/dev/null
  RES_BAD=$(resolution_from /tmp/ap_body)
  code=$(curl -s -o /tmp/ap_body -w '%{http_code}' -X POST     -H "apikey: $SUPABASE_ANON_KEY" -H "Authorization: Bearer $TOKEN"     -H "Content-Type: application/json" -H "$REGION_HDR"     -H "x-correlation-id: 083e73e8e119cb03"     -d "{\"resolution\":\"$RES_BAD\",\"locale\":\"en-CA\"}"     "$SUPABASE_URL/functions/v1/account-provision")
  if [ "$code" = "200" ]; then
    ok "$METHOD: a non-UUID correlation id is normalised, not a 500"
  else
    bad "$METHOD: a non-UUID correlation id returned $code"; note "$(head -c 160 /tmp/ap_body)"
  fi


  # CR-027 concept 2, recorded in the DOMAIN and not merely in Auth.
  #
  # `app.mark_account_verified` existed since 0018 with no caller but fixtures, so a
  # real user who had just confirmed a code was routed back to the contact screen they
  # had completed. Asserted alongside the rule-64 half: concept 2 true, concept 1 still
  # unknown, in the same row at the same moment.
  concept=$(sql "select (select count(*) from app.users
                          where id='$AUID' and account_verified_at is not null) verified,
                        (select count(*) from app.users
                          where id='$AUID' and age_eligibility_state='unknown') unknown_age")
  if echo "$concept" | grep -q '"verified":1' && echo "$concept" | grep -q '"unknown_age":1'; then
    ok "$METHOD: concept 2 recorded, concept 1 still unknown — five concepts stay five"
  else
    bad "$METHOD: account verification was not recorded in the domain: $concept"
  fi

  # NOW the gate: provisioned, but not yet age eligible. Every interaction surface must
  # still refuse. This is rule 14/63 at the only moment it has ever been testable.
  blocked=0; reached=""
  for ep in discovery-feed discovery-decide matches-list games-invite games-state preferences-update; do
    c=$(api POST "/functions/v1/$ep" "$TOKEN" '{}')
    case "$c" in
      403|400) blocked=$((blocked+1)) ;;
      401)     blocked=$((blocked+1)) ;;
      *)       reached="$reached $ep:$c" ;;
    esac
  done
  if [ -z "$reached" ]; then
    ok "$METHOD: discovery, matching, games, messaging and preferences all still refuse ($blocked/6)"
  else
    bad "$METHOD: a provisioned-but-ineligible account reached:$reached"
  fi

  # And the positive control for THAT gate: age-eligibility-status is now reachable,
  # where moments ago it was 401. Without this, "everything is refused" would pass just
  # as well if provisioning had done nothing at all.
  code=$(api POST /functions/v1/age-eligibility-status "$TOKEN" '{}')
  if [ "$code" = "200" ]; then
    ok "$METHOD: the age-eligibility flow is now REACHABLE (was 401 before provisioning)"
  else
    bad "$METHOD: age-eligibility-status still returns $code after provisioning"
  fi
  echo
done

# ---------------------------------------------------------------- §5 cross-user
echo "§5  one caller may not provision another"
read -r T1 U1 <<<"$(mint email)"
read -r T2 U2 <<<"$(mint email)"
CREATED_IDS="$CREATED_IDS $U1 $U2"
if [ -n "${T1:-}" ] && [ -n "${U2:-}" ]; then
  api POST /functions/v1/jurisdiction-resolve "$SUPABASE_ANON_KEY" '{"jurisdiction_code":"CA-ON"}' >/dev/null
  RES=$(resolution_from /tmp/ap_body)
  # There is no user_id field in the request body at all, so this attempt names a user
  # the endpoint has nowhere to put. The assertion is that U2 is untouched.
  api POST /functions/v1/account-provision "$T1" \
    "{\"resolution\":\"$RES\",\"user_id\":\"$U2\",\"locale\":\"en-CA\"}" >/dev/null
  cross=$(sql "select (select count(*) from app.users where id='$U1') one,
                      (select count(*) from app.users where id='$U2') two")
  if echo "$cross" | grep -q '"one":1' && echo "$cross" | grep -q '"two":0'; then
    ok "a caller naming another user provisioned ONLY itself; the named account does not exist"
  else
    bad "cross-user provisioning was not prevented: $cross"
  fi
else
  bad "could not mint the two identities for the cross-user case"
fi

echo
echo "----------------------------------------------------------------"
echo "PASS $PASS   FAIL $FAIL"
[ "$FAIL" -eq 0 ] || exit 1
