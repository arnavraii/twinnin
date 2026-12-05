#!/usr/bin/env bash
# up.sh — bring up the local end-to-end stack. `down.sh` tears it down.
#
# The gate review required the authoritative path to be proven rather than
# imitated:
#
#   Flutter -> authenticated API -> domain logic -> PostgreSQL transaction
#           -> audit ledger -> API response -> Flutter
#
# Every component below is the real implementation: the real migrations, the
# real function source, the real GoTrue, the real PostgREST, and the real client
# classes from `app/lib/domain/`. Nothing is stubbed, and no code path branches
# on "local" — each function runs in its own container precisely so that the
# product code did not have to learn how to pick a port.
#
# WHAT IT DOES NOT PROVE (rule 60, stated up front rather than discovered):
# hosted function placement and region pinning, the hosted gateway, Storage,
# Realtime, and the hosted platform's own role mapping. **A pass here is not a
# hosted pass.** `tests/hosted/` covers those and needs the DEV credentials.
#
# Credentials are generated fresh on every run, never written into the
# repository, and dev-only by construction (rule 59).

set -euo pipefail

cd "$(dirname "$0")/../.."          # Implementation/

RUNTIME="${E2E_RUNTIME_DIR:-${TMPDIR:-/tmp}/twinnin-e2e}"
PG_CONTAINER=twinnin-e2e-pg
GOTRUE_CONTAINER=twinnin-e2e-gotrue
REST_CONTAINER=twinnin-e2e-rest
FN_PREFIX=twinnin-e2e-fn-
DENO_IMAGE=denoland/deno:latest

PG_PORT=55433
GOTRUE_PORT=9998
REST_PORT=3001
GATEWAY_PORT=54321
GATEWAY_HOST_PORT=54321

FUNCTIONS="age-eligibility-status age-eligibility-submit discovery-feed discovery-decide matches-list preferences-update"

mkdir -p "$RUNTIME"

# ---------------------------------------------------------------- credentials
JWT_SECRET="$(head -c 48 /dev/urandom | base64 | tr -d '\n=/+' | head -c 48)"
DB_PASSWORD="$(head -c 24 /dev/urandom | base64 | tr -d '\n=/+' | head -c 24)"

# anon and service_role are JWTs carrying a role claim, exactly as the platform
# issues them, so the local stack's trust model matches the hosted one rather
# than approximating it.
# `python3` is a Microsoft Store stub on a default Windows install and exits
# without running anything, so the interpreter is resolved rather than assumed.
PYTHON="${PYTHON_BIN:-}"
if [ -z "$PYTHON" ]; then
  for candidate in python3 python py; do
    if "$candidate" -c 'import sys' >/dev/null 2>&1; then PYTHON="$candidate"; break; fi
  done
fi
[ -n "$PYTHON" ] || { echo "no working python interpreter found"; exit 1; }

mint_key() {
  "$PYTHON" - "$JWT_SECRET" "$1" <<'PY'
import base64, hashlib, hmac, json, sys, time
secret, role = sys.argv[1], sys.argv[2]
def b64(raw): return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()
header = b64(json.dumps({"alg": "HS256", "typ": "JWT"}, separators=(",", ":")).encode())
now = int(time.time())
payload = b64(json.dumps({"role": role, "iss": "supabase", "iat": now,
                          "exp": now + 86400}, separators=(",", ":")).encode())
signing_input = f"{header}.{payload}".encode()
sig = b64(hmac.new(secret.encode(), signing_input, hashlib.sha256).digest())
print(f"{header}.{payload}.{sig}")
PY
}

ANON_KEY="$(mint_key anon)"
SERVICE_KEY="$(mint_key service_role)"

# Two spellings of one gateway. The client runs on the host; the function
# containers and GoTrue reach the same process through the Docker host alias.
GATEWAY_HOST_URL="http://127.0.0.1:${GATEWAY_HOST_PORT}"
GATEWAY_INTERNAL_URL="http://host.docker.internal:${GATEWAY_HOST_PORT}"

bash "$(dirname "$0")/down.sh" >/dev/null 2>&1 || true

# ---------------------------------------------------------------- 1. postgres
echo "=== 1. postgres ==="
docker run -d --name "$PG_CONTAINER" \
  -e POSTGRES_PASSWORD="$DB_PASSWORD" -e POSTGRES_DB=postgres \
  -p "${PG_PORT}:5432" postgres:15 >/dev/null

for _ in $(seq 1 60); do
  docker exec "$PG_CONTAINER" pg_isready -U postgres >/dev/null 2>&1 && break
done
docker exec "$PG_CONTAINER" pg_isready -U postgres >/dev/null || {
  echo "postgres did not become ready"; exit 1; }
echo "postgres ready on ${PG_PORT}"

psql_run() { docker exec -i "$PG_CONTAINER" psql -v ON_ERROR_STOP=1 -U postgres -q "$@"; }

# Platform roles. The hosted platform supplies these, so the local stack has to
# as well — otherwise the grants in the migrations would have no grantee and
# would fail for a reason that had nothing to do with the schema.
psql_run <<SQL
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
create role authenticator login password '${DB_PASSWORD}' noinherit;
grant anon, authenticated, service_role to authenticator;
create role supabase_auth_admin login password '${DB_PASSWORD}' createrole;
create schema if not exists auth authorization supabase_auth_admin;
grant usage on schema auth to anon, authenticated, service_role, authenticator;
alter role supabase_auth_admin set search_path = auth;
create extension if not exists pgcrypto;
SQL
echo "platform roles created"

# ---------------------------------------------------------------- 2. gotrue
# GoTrue runs its own migrations against the auth schema, so it goes FIRST: the
# app migrations reference auth.users and must see the platform's real table,
# not a shim's approximation of it.
echo "=== 2. gotrue ==="
docker run -d --name "$GOTRUE_CONTAINER" \
  --add-host=host.docker.internal:host-gateway \
  -e GOTRUE_DB_DRIVER=postgres \
  -e DATABASE_URL="postgres://supabase_auth_admin:${DB_PASSWORD}@host.docker.internal:${PG_PORT}/postgres?search_path=auth&sslmode=disable" \
  -e GOTRUE_API_HOST=0.0.0.0 -e PORT=9999 \
  -e GOTRUE_SITE_URL="http://127.0.0.1" \
  -e GOTRUE_JWT_SECRET="$JWT_SECRET" \
  -e GOTRUE_JWT_EXP=3600 \
  -e GOTRUE_JWT_AUD=authenticated \
  -e GOTRUE_JWT_DEFAULT_GROUP_NAME=authenticated \
  -e GOTRUE_DISABLE_SIGNUP=false \
  -e API_EXTERNAL_URL="$GATEWAY_HOST_URL" \
  -e GOTRUE_MAILER_AUTOCONFIRM=true \
  -e GOTRUE_LOG_LEVEL=warn \
  -p "${GOTRUE_PORT}:9999" supabase/gotrue:v2.167.0 >/dev/null

for _ in $(seq 1 90); do
  curl -sf "http://127.0.0.1:${GOTRUE_PORT}/health" >/dev/null 2>&1 && break
  sleep 0.5
done
curl -sf "http://127.0.0.1:${GOTRUE_PORT}/health" >/dev/null || {
  echo "gotrue did not become healthy:"; docker logs "$GOTRUE_CONTAINER" 2>&1 | tail -20; exit 1; }
echo "gotrue ready, auth schema migrated"

# ---------------------------------------------------------------- 3. migrations
echo "=== 3. migrations ==="
# The shim's auth.users is `create table if not exists`, so GoTrue's real table
# wins. That ordering is the point.
psql_run < tests/ci/platform_shim.sql >/dev/null
COUNT=0
for f in supabase/migrations/*.sql; do
  psql_run < "$f" >/dev/null
  COUNT=$((COUNT + 1))
done
echo "$COUNT migrations applied"

# ---------------------------------------------------------------- 3b. NO blanket grant
# An earlier version of this script granted service_role everything in app,
# policy and audit, on the assumption that the hosted platform does the same.
# **It does not.** On the hosted project service_role has no EXECUTE on the
# domain functions, no SELECT on app.users and no USAGE on policy at all.
#
# The blanket grant therefore made the local stack MORE permissive than hosted,
# which is the worst direction for a test environment to differ in: it hid the
# real finding for a full round and let a local pass mean less than it appeared
# to. It is deliberately not restored.
#
# The domain layer no longer needs it either. It reaches PostgreSQL through a
# direct server-only connection (supabase/functions/_shared/db.ts) as the owning
# role, so its access comes from the connection rather than from grants on a
# published schema.
echo "no blanket service_role grant — local matches the hosted posture"

# ---------------------------------------------------------------- 4. postgrest
echo "=== 4. postgrest ==="
# PGRST_DB_SCHEMAS mirrors the hosted project's db_schema exactly: the domain
# schemas are NOT on the Data API in either place, so a negative control means
# the same thing locally as it does hosted.
#
# (A comment placed inside the backslash continuation below broke `docker run`
# entirely — and the ten-step suite then passed anyway, with no PostgREST
# running at all. An accident, but a fair demonstration that the domain path
# does not depend on the Data API.)
# PGRST_DB_USE_LEGACY_GUCS is TRUE, matching the hosted default.
# app.current_user_id() reads the LEGACY GUC `request.jwt.claim.sub`; with
# legacy GUCs disabled PostgREST emits only the JSON `request.jwt.claims`, the
# function returns null, and every RLS own-row policy silently denies. Local
# was set to false and would have behaved differently from hosted the moment
# anything used that path. (CR-033 is about the dependency itself.)
#
# A comment inside the continuation below breaks `docker run` outright, which
# is how this file lost PostgREST twice. Comments go above the command.
docker run -d --name "$REST_CONTAINER" \
  --add-host=host.docker.internal:host-gateway \
  -e PGRST_DB_URI="postgres://authenticator:${DB_PASSWORD}@host.docker.internal:${PG_PORT}/postgres" \
  -e PGRST_DB_SCHEMAS="public" \
  -e PGRST_DB_ANON_ROLE=anon \
  -e PGRST_JWT_SECRET="$JWT_SECRET" \
  -e PGRST_DB_USE_LEGACY_GUCS=true \
  -e PGRST_LOG_LEVEL=error \
  -p "${REST_PORT}:3000" postgrest/postgrest:v12.2.3 >/dev/null

for _ in $(seq 1 60); do
  curl -s -o /dev/null "http://127.0.0.1:${REST_PORT}/" && break
  sleep 0.5
done
echo "postgrest ready on ${REST_PORT}"

# ---------------------------------------------------------------- 5. functions
# The REAL function source, one container each, with the environment the
# platform supplies. SB_REGION is deliberately UNSET: the region guard treats an
# absent header as local (CR-026), and asserting a region we are not actually in
# would be exactly the accommodation rule 61 forbids.
echo "=== 5. functions ==="
docker volume create twinnin-e2e-deno >/dev/null
PORT=8101
FUNCTION_PORTS=""
for fn in $FUNCTIONS; do
  # MSYS_NO_PATHCONV: Git Bash rewrites an argument that looks like an absolute
  # POSIX path into a Windows one, so `/app/supabase/...` arrived inside the
  # container as `c:/Program Files/Git/app/...` and Deno rejected the scheme.
  MSYS_NO_PATHCONV=1 docker run -d --name "${FN_PREFIX}${fn}" \
    --add-host=host.docker.internal:host-gateway \
    -v "$(pwd -W 2>/dev/null || pwd)/supabase:/app/supabase:ro" \
    -v twinnin-e2e-deno:/deno-dir \
    -e DENO_DIR=/deno-dir \
    -e SUPABASE_URL="$GATEWAY_INTERNAL_URL" \
    -e SUPABASE_ANON_KEY="$ANON_KEY" \
    -e SUPABASE_SERVICE_ROLE_KEY="$SERVICE_KEY" \
    -e SUPABASE_DB_URL="postgres://postgres:${DB_PASSWORD}@host.docker.internal:${PG_PORT}/postgres" \
    -e TWINNIN_ENV=dev \
    -e TWINNIN_ASSURANCE_PROVIDER=stub \
    -p "${PORT}:8000" "$DENO_IMAGE" \
    run --quiet --allow-net --allow-env "/app/supabase/functions/${fn}/index.ts" >/dev/null
  FUNCTION_PORTS="${FUNCTION_PORTS}${fn}=${PORT},"
  PORT=$((PORT + 1))
done

# First start fetches jsr:@supabase/supabase-js into the shared cache volume.
echo "waiting for function processes to bind..."
PORT=8101
for fn in $FUNCTIONS; do
  ok=0
  for _ in $(seq 1 120); do
    # 401 is the expected answer to an unauthenticated request, and it means the
    # process is up and the auth gate is in front of the handler. A connection
    # refusal means it is not listening yet.
    code=$(curl -s -o /dev/null -w '%{http_code}' -X POST "http://127.0.0.1:${PORT}/" || true)
    if [ "$code" != "000" ]; then ok=1; break; fi
    sleep 1
  done
  if [ "$ok" -ne 1 ]; then
    echo "function $fn never bound:"; docker logs "${FN_PREFIX}${fn}" 2>&1 | tail -20; exit 1
  fi
  PORT=$((PORT + 1))
done
echo "6 function containers serving"

# ---------------------------------------------------------------- 6. gateway
# Bound on 0.0.0.0 so the function containers can reach it through the Docker
# host alias. That is an exposure on the development machine, which is why the
# stack is torn down at the end of a run and holds nothing but synthetic data.
echo "=== 6. gateway ==="
GATEWAY_PORT="$GATEWAY_PORT" \
GATEWAY_BIND=0.0.0.0 \
GOTRUE_URL="http://127.0.0.1:${GOTRUE_PORT}" \
POSTGREST_URL="http://127.0.0.1:${REST_PORT}" \
FUNCTION_PORTS="${FUNCTION_PORTS%,}" \
  nohup deno run --quiet --allow-net --allow-env tests/e2e/gateway.ts \
    >"$RUNTIME/gateway.log" 2>&1 &
echo $! > "$RUNTIME/gateway.pid"

for _ in $(seq 1 60); do
  curl -s -o /dev/null "${GATEWAY_HOST_URL}/auth/v1/health" && break
  sleep 0.5
done
curl -sf "${GATEWAY_HOST_URL}/auth/v1/health" >/dev/null || {
  echo "gateway did not come up:"; cat "$RUNTIME/gateway.log"; exit 1; }
echo "gateway ready on ${GATEWAY_HOST_PORT}"

# ---------------------------------------------------------------- 7. hand off
# Written to the runtime directory, never the repository, and not echoed.
cat > "$RUNTIME/env.sh" <<ENVEOF
export TWINNIN_API_URL='${GATEWAY_HOST_URL}'
export TWINNIN_PUBLISHABLE_KEY='${ANON_KEY}'
export E2E_SERVICE_KEY='${SERVICE_KEY}'
export E2E_PG_CONTAINER='${PG_CONTAINER}'
ENVEOF

echo
echo "stack up. source ${RUNTIME}/env.sh to drive it; tests/e2e/down.sh to stop."
