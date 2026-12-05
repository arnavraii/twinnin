#!/usr/bin/env bash
# authorization.sh — hosted Data API authorization, with paired controls.
#
# The previous hosted result (35/35) is no longer sufficient evidence, and this
# script exists because of why. Several of its negative tests passed **because
# the target schema was unreachable**, not because authorization refused them.
# A test that passes for that reason proves nothing about RLS or about the
# domain boundary; it proves the schema was not published. Recorded as a
# verification defect in `M6-Harness-Integrity.md`.
#
# So every control here is a PAIR:
#
#   POSITIVE — the authorized operation succeeds through the intended path.
#   NEGATIVE — the equivalent unauthorized operation reaches the intended
#              security boundary and is refused FOR THE RIGHT REASON.
#
# And the negatives are checked at **two** boundaries, because the outer one
# can hide the inner:
#
#   transport     — the Data API does not publish the domain schemas at all.
#   authorization — even with the schema in hand, the grants and RLS refuse.
#                   Checked directly against the hosted database as the
#                   `authenticated` role, so it cannot pass by unreachability.
#
# Required: SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY,
#           SUPABASE_DB_URL. All server-side; none is committed.

set -uo pipefail

cd "$(dirname "$0")/../.."          # Implementation/

: "${SUPABASE_URL:?set SUPABASE_URL}"
: "${SUPABASE_ANON_KEY:?set SUPABASE_ANON_KEY}"
: "${SUPABASE_SERVICE_ROLE_KEY:?set SUPABASE_SERVICE_ROLE_KEY}"
: "${SUPABASE_DB_URL:?set SUPABASE_DB_URL}"

EVIDENCE="${EVIDENCE_DIR:-./hosted-evidence}"
mkdir -p "$EVIDENCE"
OUT="$EVIDENCE/authorization.txt"
: > "$OUT"

PASS=0
FAIL=0
say()  { echo "$*" | tee -a "$OUT"; }
ok()   { PASS=$((PASS+1)); say "PASS  $1"; }
bad()  { FAIL=$((FAIL+1)); say "FAIL  $1"; }

psql_q() {
  MSYS_NO_PATHCONV=1 docker run --rm -i postgres:15 \
    psql "$SUPABASE_DB_URL" -tAc "$1" 2>&1
}

# A user JWT for the authenticated-role checks, minted by the auth service for
# a synthetic account rather than hand-rolled.
USER_EMAIL="authz.probe@twinnin-dev.invalid"
USER_ID=$(curl -s -X POST "$SUPABASE_URL/auth/v1/admin/users" \
  -H "apikey: $SUPABASE_SERVICE_ROLE_KEY" \
  -H "authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY" \
  -H 'content-type: application/json' \
  -d "{\"email\":\"$USER_EMAIL\",\"email_confirm\":true}" \
  | "${PYTHON_BIN:-python}" -c 'import json,sys; print(json.load(sys.stdin).get("id",""))')

if [ -z "$USER_ID" ]; then
  USER_ID=$(psql_q "select id::text from auth.users where email = '$USER_EMAIL' limit 1" | tr -d '[:space:]')
fi

OTP=$(curl -s -X POST "$SUPABASE_URL/auth/v1/admin/generate_link" \
  -H "apikey: $SUPABASE_SERVICE_ROLE_KEY" \
  -H "authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY" \
  -H 'content-type: application/json' \
  -d "{\"type\":\"magiclink\",\"email\":\"$USER_EMAIL\"}" \
  | "${PYTHON_BIN:-python}" -c 'import json,sys; print(json.load(sys.stdin).get("email_otp",""))')

USER_JWT=$(curl -s -X POST "$SUPABASE_URL/auth/v1/verify" \
  -H "apikey: $SUPABASE_ANON_KEY" -H 'content-type: application/json' \
  -d "{\"type\":\"email\",\"email\":\"$USER_EMAIL\",\"token\":\"$OTP\"}" \
  | "${PYTHON_BIN:-python}" -c 'import json,sys; print(json.load(sys.stdin).get("access_token",""))')

[ -n "$USER_JWT" ] || { say "could not obtain a user JWT; cannot run authorization controls"; exit 1; }
say "probe user and session established"
say ""

# ================================================================ A. transport
say "=== A. the Data API does not publish the domain schemas ==="

CONFIG=$(psql_q "select 1")   # connectivity sanity before drawing conclusions
[ "$CONFIG" = "1" ] || { say "cannot reach the database"; exit 1; }

for schema in app policy; do
  CODE=$(curl -s -o /tmp/az.json -w '%{http_code}' \
    "$SUPABASE_URL/rest/v1/users?select=id&limit=1" \
    -H "apikey: $SUPABASE_ANON_KEY" \
    -H "authorization: Bearer $USER_JWT" \
    -H "Accept-Profile: $schema")
  BODY=$(head -c 300 /tmp/az.json)
  if echo "$BODY" | grep -q 'PGRST106' || [ "$CODE" = "406" ]; then
    ok "NEGATIVE/transport: '$schema' is not served by the Data API (HTTP $CODE, PGRST106)"
  else
    bad "NEGATIVE/transport: '$schema' answered HTTP $CODE — it appears to be published"
    say "      $BODY"
  fi
done

# The positive half of the transport control: the Data API is alive and does
# serve what it is supposed to. Otherwise the two refusals above could simply
# mean the API is down.
# The root path is restricted on a hosted project and answers 401 regardless,
# so it says nothing about liveness. Asking the EXPOSED schema for a table that
# does not exist does: a structured PGRST205 proves the Data API is up,
# authenticating the key, and serving `public` — which is exactly what the two
# refusals above need as their counterpart.
curl -s -o /tmp/azp.json -w '%{http_code}' \
  "$SUPABASE_URL/rest/v1/a_table_that_does_not_exist?select=id" \
  -H "apikey: $SUPABASE_ANON_KEY" \
  -H "authorization: Bearer $USER_JWT" \
  -H "Accept-Profile: public" > /tmp/azp.code
CODE=$(cat /tmp/azp.code)
BODY=$(head -c 200 /tmp/azp.json)
if echo "$BODY" | grep -q 'PGRST205' || [ "$CODE" = "404" ]; then
  ok "POSITIVE/transport: the Data API is live and serving 'public' (HTTP $CODE, PGRST205)"
else
  bad "POSITIVE/transport: the Data API answered HTTP $CODE to an exposed-schema"
  say "      request, so the refusals above may be an outage: $BODY"
fi

# ================================================================ B. authorization
say ""
say "=== B. grants and RLS refuse, with the schema in hand ==="
say "    (run as the authenticated role directly against the database, so"
say "     nothing here can pass because something was unreachable)"

# BOTH spellings, because PostgREST emits both when legacy GUCs are enabled and
# `app.current_user_id()` reads the legacy one:
#
#   request.jwt.claims        — the JSON object (current)
#   request.jwt.claim.sub     — the flattened claim (legacy)
#
# The first version of this probe set only the JSON object, so the own-row read
# returned nothing and looked like a blanket denial. The product was fine; the
# probe was addressing a setting nothing reads. See CR-033 — the dependency on
# the legacy spelling is itself worth a decision.
claims() {
  echo "set local role authenticated;"
  echo "set local request.jwt.claims = '{\"sub\":\"$USER_ID\",\"role\":\"authenticated\"}';"
  echo "set local request.jwt.claim.sub = '$USER_ID';"
}

# --- domain RPCs
for fn in "app.record_discovery_decision" "app.discovery_feed" "app.list_matches" \
          "app.set_age_eligibility_state" "app.mark_account_verified" \
          "app.evaluate_age_eligibility" "app.set_user_location"; do
  R=$(psql_q "select has_function_privilege('authenticated', p.oid, 'EXECUTE')
                from pg_proc p join pg_namespace n on n.oid = p.pronamespace
               where n.nspname || '.' || p.proname = '$fn' limit 1" | tr -d '[:space:]')
  if [ "$R" = "f" ]; then
    ok "NEGATIVE/authz: authenticated has no EXECUTE on $fn"
  else
    bad "NEGATIVE/authz: authenticated CAN execute $fn (has_function_privilege=$R)"
  fi
done

# --- a direct write to an authoritative table
R=$(psql_q "begin; $(claims)
  insert into app.matches (user_lo, user_hi, effective_ceiling)
  values ('00000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000002','icebreaker');
  rollback;")
if echo "$R" | grep -qiE 'permission denied|violates row-level security'; then
  ok "NEGATIVE/authz: a direct INSERT into app.matches is refused ($(echo "$R" | grep -oiE 'permission denied[^"]*|violates row-level security[^"]*' | head -1))"
else
  bad "NEGATIVE/authz: a direct INSERT into app.matches was NOT refused"
  say "      $R"
fi

# --- a direct write to verification state, the worst available defect
R=$(psql_q "begin; $(claims)
  update app.users set age_eligibility_state = 'eligible' where id = '$USER_ID';
  rollback;")
if echo "$R" | grep -qiE 'permission denied|violates row-level security'; then
  ok "NEGATIVE/authz: a direct UPDATE of app.users.age_eligibility_state is refused"
else
  bad "NEGATIVE/authz: a client role could write its own eligibility state"
  say "      $R"
fi

# --- policy internals
R=$(psql_q "begin; $(claims) select count(*) from policy.versions; rollback;")
if echo "$R" | grep -qiE 'permission denied'; then
  ok "NEGATIVE/authz: policy.versions is not readable by the authenticated role"
else
  bad "NEGATIVE/authz: policy internals are readable by a client role"
  say "      $R"
fi

# --- the positive half: the same role CAN do what the architecture allows.
# `M5-Final-Architecture.md` §3 permits a direct client READ of profile and
# settings under RLS, so that read must succeed. Without it, every negative
# above could be a blanket denial rather than a designed boundary.
#
# The probe needs an application row for this to mean anything: against an empty
# table the check only proves the absence of a permission error.
psql_q "insert into app.users (id, jurisdiction_code, locale)
        values ('$USER_ID', 'CA-ON', 'en-CA') on conflict (id) do nothing" >/dev/null

OWN=$(psql_q "begin; $(claims) select count(*) from app.users where id = '$USER_ID'; rollback;" \
      | grep -E '^[0-9]+$' | tail -1)
if [ "${OWN:-0}" = "1" ]; then
  ok "POSITIVE/authz: the authenticated role reads its own app.users row (1 row)"
else
  bad "POSITIVE/authz: the role could not read its own row (got '${OWN:-none}') —"
  say "      the negatives above may be a blanket denial, not a designed boundary"
fi

# And the other half of the same rule: it must NOT read anyone else's.
OTHER=$(psql_q "begin; $(claims) select count(*) from app.users where id <> '$USER_ID'; rollback;" \
        | grep -E '^[0-9]+$' | tail -1)
if [ "${OTHER:-1}" = "0" ]; then
  ok "NEGATIVE/authz: the same read returns no other user's row (RLS, not grants)"
else
  bad "NEGATIVE/authz: the authenticated role can read ${OTHER} other user row(s)"
fi

# ================================================================ C. service role
say ""
say "=== C. service-role capability is not reachable from the client ==="

CODE=$(curl -s -o /tmp/az2.json -w '%{http_code}' \
  "$SUPABASE_URL/auth/v1/admin/users" \
  -H "apikey: $SUPABASE_ANON_KEY" -H "authorization: Bearer $USER_JWT")
if [ "$CODE" = "401" ] || [ "$CODE" = "403" ]; then
  ok "NEGATIVE: an admin endpoint refuses the anon key and a user JWT (HTTP $CODE)"
else
  bad "NEGATIVE: an admin endpoint answered HTTP $CODE to a client credential"
fi

# The first version of this check matched `environment.dart`, which REFUSES a
# service-role key — the guard, not a credential. What matters is whether the
# client ever reads or carries one, so that is what is searched for.
HITS=$(grep -rnE "String\.fromEnvironment\([\"']?[A-Z_]*SERVICE[A-Z_]*|sb_secret_[A-Za-z0-9]|SUPABASE_SERVICE_ROLE_KEY" \
        app/lib/ 2>/dev/null | grep -v 'Refusing to start' || true)
if [ -n "$HITS" ]; then
  bad "the client source reads or carries a service-role credential:"
  say "      $HITS"
else
  ok "NEGATIVE: the client never reads or carries a service-role credential"
fi

# The guard that refuses one should exist, and its absence would itself be a gap.
if grep -rq "that is a service-role key" app/lib/config/environment.dart 2>/dev/null; then
  ok "POSITIVE: the client refuses to start if handed a service-role key"
else
  bad "POSITIVE: nothing stops the client starting with a service-role key"
fi

# ================================================================ teardown
# This script creates a probe user and gives it an application row so that the
# own-row positive control measures RLS rather than an empty table. Both are
# pure instrumentation, so both are removed here.
#
# What is NOT removed, deliberately:
#   * the two E2E users and their match — that is the evidence this run exists
#     to produce, and deleting it would destroy the thing being reported;
#   * audit rows — the ledger is append-only by design (rule 44), and a test
#     that could delete from it would be evidence the guarantee is not real.
say ""
say "=== teardown ==="
psql_q "delete from app.users where id = '$USER_ID'" >/dev/null
curl -s -o /dev/null -X DELETE "$SUPABASE_URL/auth/v1/admin/users/$USER_ID"   -H "apikey: $SUPABASE_SERVICE_ROLE_KEY"   -H "authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY"

LEFT=$(psql_q "select count(*) from auth.users where email = '$USER_EMAIL'" | tr -d '[:space:]')
if [ "$LEFT" = "0" ]; then
  ok "TEARDOWN: the probe user and its application row are removed"
else
  bad "TEARDOWN: the probe user survived; the next run would inherit it"
fi

say ""
say "================================================================"
say "$PASS pass, $FAIL fail"
say "Each negative above is paired with a positive, and the authorization"
say "negatives were run WITH the schema in hand, so none of them can have"
say "passed because something was unreachable."
[ "$FAIL" -eq 0 ] || exit 1
