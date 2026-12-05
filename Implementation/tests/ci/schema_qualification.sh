#!/usr/bin/env bash
# schema_qualification.sh — every REST call from a function names its schema.
#
# This exists because of a defect that three layers of passing tests could not
# see. `supabase-js` defaults to the `public` schema, and every object we own
# lives in `app`, `policy` or `audit`. An unqualified `db.rpc("discovery_feed")`
# therefore asks PostgREST for `public.discovery_feed`, which does not exist —
# and the endpoint returns 500.
#
# Why nothing caught it:
#
#   * the SQL suites call `app.discovery_feed()` directly, so they never cross
#     PostgREST;
#   * the Deno unit tests exercise validation and shaping, not the round trip;
#   * the client's fixtures returned the right shape without a server at all.
#
# It took an end-to-end run through a real PostgREST to surface, and it would
# have failed identically on hosted DEV. A grep is a poor substitute for a type,
# but it is the control that would have caught this one, so it is the control.

set -euo pipefail

DIR="supabase/functions"
FAILED=0

[ -d "$DIR" ] || { echo "no functions directory"; exit 0; }

# Join continuation lines first, so a call split across lines is seen as one.
# `db\n  .from("x")` is the same defect as `db.from("x")` and must not hide
# behind a line break — which is exactly how the one in preferences-update
# escaped the first search for it.
while IFS= read -r file; do
  flat=$(tr '\n' ' ' < "$file" | sed -E 's/[[:space:]]+/ /g')

  # Any .from( or .rpc( that is NOT immediately preceded by .schema("…")
  offenders=$(echo "$flat" \
    | grep -oE '[A-Za-z_]+(\.schema\("[a-z]+"\))? ?\. ?(from|rpc)\( ?"[a-z_]+"' \
    | grep -v '\.schema(' || true)

  if [ -n "$offenders" ]; then
    echo "FAIL: $file makes a REST call without naming its schema:"
    echo "$offenders" | sed 's/^/        /'
    FAILED=1
  fi
done < <(find "$DIR" -name '*.ts' -not -name '*_test.ts')

if [ "$FAILED" -ne 0 ]; then
  echo
  echo "supabase-js defaults to the public schema. Add .schema(\"app\"),"
  echo ".schema(\"policy\") or .schema(\"audit\") — an unqualified call reaches"
  echo "a schema that holds none of our objects and fails at runtime only."
  exit 1
fi

echo "PASS: every function REST call names its schema"
