#!/usr/bin/env bash
# seed.sh — two synthetic DEV users for the matching end-to-end run.
#
# Step 1 of the sequence the gate review set: "create/use two synthetic DEV
# users". They are created the way the platform creates users — through the auth
# service's admin API — and then given the application rows the domain layer
# needs.
#
# WHY THE APPLICATION ROWS ARE SEEDED RATHER THAN CREATED THROUGH AN ENDPOINT.
# CR-035 (2026-11-10): there is NOW an endpoint that creates an `app.users` row —
# `account-provision`, with `app.mark_account_verified` called from it. This seeder still
# writes directly, because a fixture wants a known account without six round trips; the
# note below is kept as the record of why it had to. A test that needs to prove the real
# path uses tests/hosted/account_provisioning.sh, which never seeds.
# There was no endpoint that created an `app.users` row, and `app.mark_account_verified`
# exists with **no caller**: account verification completes at the auth service
# and the domain layer is never told. Both sit in M5's identity surface, which is
# closed, and neither is in M6's authoritative scope (Discovery + Matching), so
# they are recorded as findings rather than built here. The consequence is
# bounded and worth being explicit about: this run proves the **matching** path
# end to end, and does **not** prove onboarding end to end.
#
# Rule 59 throughout: synthetic names, `.invalid` addresses, no biometric or
# document method, and no production credential.

set -euo pipefail

cd "$(dirname "$0")/../.."          # Implementation/

RUNTIME="${E2E_RUNTIME_DIR:-${TMPDIR:-/tmp}/twinnin-e2e}"
# shellcheck disable=SC1091
source "$RUNTIME/env.sh"

API="$TWINNIN_API_URL"
PG="${E2E_PG_CONTAINER:-twinnin-e2e-pg}"

# Local stack or hosted DEV, decided by whether a connection string was given.
# The same seeder drives both, so the hosted run proves the same setup rather
# than a parallel one written for the occasion.
if [ -n "${E2E_DB_URL:-}" ]; then
  psql_run() {
    MSYS_NO_PATHCONV=1 docker run --rm -i postgres:15 \
      psql -v ON_ERROR_STOP=1 -q "$E2E_DB_URL" "$@"
  }
else
  psql_run() { docker exec -i "$PG" psql -v ON_ERROR_STOP=1 -U postgres -q "$@"; }
fi

A_EMAIL="alice.e2e@twinnin-dev.invalid"
B_EMAIL="bob.e2e@twinnin-dev.invalid"

# ---------------------------------------------------------------- auth users
# Create, or find the one a previous run created. A seeder that only works
# against an empty environment fails exactly when it is most needed — half way
# through a run that stopped for some other reason.
create_auth_user() {
  local id
  id=$(curl -s -X POST "${API}/auth/v1/admin/users" \
    -H "apikey: ${E2E_SERVICE_KEY}" \
    -H "authorization: Bearer ${E2E_SERVICE_KEY}" \
    -H 'content-type: application/json' \
    -d "{\"email\":\"$1\",\"email_confirm\":true}" \
  | "${PYTHON_BIN:-python}" -c 'import json,sys; print(json.load(sys.stdin).get("id",""))')

  if [ -z "$id" ]; then
    # The account already exists. The admin listing is PAGED; once DEV held more synthetic accounts than one
    # page (1,051 on 2026-11-20, above the 1,000-per-page cap), the fixture fell off page one and the lookup
    # returned nothing — found while running the CR-055 regressions. The lookup now walks every page until
    # the address is found or a page comes back empty. A harness defect, fixed without changing what the
    # harness asserts (rule 58).
    local page=1 found=""
    while [ -z "$found" ]; do
      found=$(curl -s -G "${API}/auth/v1/admin/users" --data-urlencode "per_page=1000"           --data-urlencode "page=${page}"         -H "apikey: ${E2E_SERVICE_KEY}"         -H "authorization: Bearer ${E2E_SERVICE_KEY}"       | "${PYTHON_BIN:-python}" -c '
import json, sys
d = json.load(sys.stdin)
users = d.get("users", d if isinstance(d, list) else [])
if not users:
    print("END")
else:
    print(next((u["id"] for u in users if u.get("email") == sys.argv[1]), ""))
' "$1")
      [ "$found" = "END" ] && { found=""; break; }
      page=$((page+1))
    done
    id="$found"
  fi
  echo "$id"
}

A_ID="$(create_auth_user "$A_EMAIL")"
B_ID="$(create_auth_user "$B_EMAIL")"

[ -n "$A_ID" ] && [ -n "$B_ID" ] || { echo "failed to create auth users"; exit 1; }
echo "auth users created"

# ---------------------------------------------------------------- policy + rows
# CA-ON permits `flirty`; US-TX permits `romantic`. Both are seeded even though
# both users are Canadian, so the stricter-of-two rule has a second jurisdiction
# to be stricter about if a later step needs one (rule 11).
psql_run <<SQL
do \$\$
declare v uuid; v_pol policy.resolved;
begin
  if not exists (select 1 from policy.versions where jurisdiction_code = 'CA-ON') then
    insert into policy.versions (jurisdiction_code, version, effective_from,
                                 published_at, published_by)
    values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'e2e')
    returning id into v;
    insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
    values (v, 18, 19, 'flirty');
    insert into policy.av_methods (version_id, method_class, requirement)
    values (v, 'declared_dob', 'required'), (v, 'platform_age_signal', 'permitted');
    insert into policy.age_assurance_requirements
      (version_id, require_declared_dob, require_account_verification,
       platform_signal_required_when_available, platform_signal_storage_permitted)
    values (v, true, true, true, false);
  end if;

  if not exists (select 1 from policy.versions where jurisdiction_code = 'US-TX') then
    insert into policy.versions (jurisdiction_code, version, effective_from,
                                 published_at, published_by)
    values ('US-TX', 1, now() - interval '1 day', now() - interval '1 day', 'e2e')
    returning id into v;
    insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
    values (v, 18, 21, 'romantic');
    insert into policy.av_methods (version_id, method_class, requirement)
    values (v, 'declared_dob', 'required'), (v, 'platform_age_signal', 'permitted');
    insert into policy.age_assurance_requirements
      (version_id, require_declared_dob, require_account_verification,
       platform_signal_required_when_available, platform_signal_storage_permitted)
    values (v, true, true, true, false);
  end if;

  -- The application rows. See the header for why these are seeded.
  insert into app.users (id, jurisdiction_code, locale)
       values ('${A_ID}', 'CA-ON', 'en-CA'), ('${B_ID}', 'CA-ON', 'en-CA')
  on conflict (id) do nothing;

  -- Concept 2. app.mark_account_verified is the authoritative writer and has no
  -- endpoint calling it; invoked here as test setup, not as a shortcut past a rule.
  -- (No backticks in this heredoc: bash expands them as command substitution even
  --  inside SQL, which it duly did the first time this was written.)
  perform app.mark_account_verified('${A_ID}');
  perform app.mark_account_verified('${B_ID}');

  -- Concept 1, through the state machine with a resolved policy id and version,
  -- because the constraint that enforces rule 45 refuses anything else.
  v_pol := policy.resolve('CA-ON');
  perform app.set_age_eligibility_state(
    p_user_id => '${A_ID}', p_new_state => 'eligible',
    p_actor_type => 'service'::audit.actor_type,
    p_policy_id => v_pol.policy_id, p_policy_version => v_pol.policy_version,
    p_reason => 'synthetic e2e fixture (rule 59)');
  perform app.set_age_eligibility_state(
    p_user_id => '${B_ID}', p_new_state => 'eligible',
    p_actor_type => 'service'::audit.actor_type,
    p_policy_id => v_pol.policy_id, p_policy_version => v_pol.policy_version,
    p_reason => 'synthetic e2e fixture (rule 59)');

  insert into app.profiles (user_id, display_name, birth_date, gender_identity,
                            matching_category, bio)
       values ('${A_ID}', 'Alice', date '1995-03-04', 'unspecified', 'cat_a',
               'Synthetic fixture.'),
              ('${B_ID}', 'Bob',   date '1994-07-19', 'unspecified', 'cat_a',
               'Synthetic fixture.')
  on conflict (user_id) do nothing;

  insert into app.profile_preferences (user_id, seeking_genders, age_min, age_max,
                                       max_distance_km)
       values ('${A_ID}', array['cat_a'], 18, 99, 50),
              ('${B_ID}', array['cat_a'], 18, 99, 50)
  on conflict (user_id) do nothing;
end \$\$;

-- Placed one cell apart, through the real quantiser, so the band served is a
-- real band rather than a fixture constant.
select app.set_user_location('${A_ID}', 43.6532, -79.3832);
select app.set_user_location('${B_ID}', 43.6600, -79.3900);
SQL
echo "policy, accounts, profiles, preferences and cells seeded"

# ---------------------------------------------------------------- one-time codes
# A real one-time code from the auth service, so the client's own verification
# path runs rather than being skipped with a hand-minted token.
otp_for() {
  curl -s -X POST "${API}/auth/v1/admin/generate_link" \
    -H "apikey: ${E2E_SERVICE_KEY}" \
    -H "authorization: Bearer ${E2E_SERVICE_KEY}" \
    -H 'content-type: application/json' \
    -d "{\"type\":\"magiclink\",\"email\":\"$1\"}" \
  | "${PYTHON_BIN:-python}" -c 'import json,sys; print(json.load(sys.stdin).get("email_otp",""))'
}

A_OTP="$(otp_for "$A_EMAIL")"
B_OTP="$(otp_for "$B_EMAIL")"

[ -n "$A_OTP" ] && [ -n "$B_OTP" ] || { echo "failed to generate one-time codes"; exit 1; }

cat > "$RUNTIME/seed.sh.out" <<OUT
export E2E_A_EMAIL='${A_EMAIL}'
export E2E_B_EMAIL='${B_EMAIL}'
export E2E_A_OTP='${A_OTP}'
export E2E_B_OTP='${B_OTP}'
export E2E_A_ID='${A_ID}'
export E2E_B_ID='${B_ID}'
OUT

echo "one-time codes issued; ids and codes written to ${RUNTIME}/seed.sh.out"
