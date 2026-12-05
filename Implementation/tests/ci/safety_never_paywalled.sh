#!/usr/bin/env bash
# safety_never_paywalled.sh — block and report are never behind a purchase.
#
# This is a STRUCTURAL control, not a reminder. "Never paywalled" is a product
# owner instruction that is easy to honour today and easy to lose later: a
# premium tier arrives in M10, someone adds a generic `requiresEntitlement`
# guard to the function wrapper, and the safety path quietly inherits it. Nobody
# would write "paywall the block button"; it would happen by generalisation.
#
# So the check is on the FILES THAT CARRY THE SAFETY PATH, and it looks for the
# vocabulary a paywall would have to arrive in. A match is not automatically
# wrong — it is a thing a human has to look at and approve.
#
# The paired positive control matters as much (rule 74): a check that passed
# because the files moved or were renamed would be worthless, so each file is
# asserted to EXIST and to contain its safety call before anything is searched.
set -uo pipefail
cd "$(dirname "$0")/../.."

FAILED=0

# path:must-contain — the positive control for each file.
PATHS=(
  "supabase/functions/safety-block/index.ts:app.block_user"
  "supabase/functions/safety-report/index.ts:app.report_user"
  "supabase/migrations/0044_safety_block_report.sql:create or replace function app.block_user"
  "app/lib/domain/connections.dart:abstract interface class ConnectionsClient"
  "app/lib/app/connections_controller.dart:Future<Result<BlockOutcome>> block"
  "app/lib/features/connections/report_screen.dart:ReportScreen"
  "app/lib/features/connections/connection_screen.dart:onBlock"
  # M10-D: Help & support is a protected capability (account.support; CR-047 row 14).
  "supabase/functions/support-cases/index.ts:app.support_open_case"
)

# The vocabulary a paywall would have to arrive in.
#
# These words appear in the safety files ALREADY — inside comments stating that
# there is no entitlement check and that the control is never paywalled. That
# documentation is the reason the rule survives a reader, so it stays, and the
# check strips prose before searching instead:
#
#   * line comments: `--` for SQL, `//` and `*` for Dart and TypeScript;
#   * SQL `comment on ... is '...'` literals, which are documentation the
#     database stores and which span several lines.
#
# What is left is code, which is where a paywall would actually have to be.
# M10-A adds the resolver's own name: a safety path that asked `capability_allowed` would be
# one generalisation away from a paywall, even though the protected capabilities say yes.
FORBIDDEN='entitlement|premium|subscription|subscribed|paywall|purchase|is_paid|upgrade_required|requires_plan|capability_allowed'

# Strips line comments AND multi-line SQL comment-on literals.
strip_prose() {
  grep -vE '^\s*(--|//|\*|/\*)' "$1" | awk '
    /^[[:space:]]*comment[[:space:]]+on[[:space:]]/ { in_doc = 1 }
    in_doc { if (/;[[:space:]]*$/) in_doc = 0; next }
    { print }
  '
}

for entry in "${PATHS[@]}"; do
  file="${entry%%:*}"
  needle="${entry#*:}"

  if [ ! -f "$file" ]; then
    echo "FAIL: $file is missing — the safety path moved and this check went blind"
    FAILED=1
    continue
  fi

  if ! grep -qF "$needle" "$file"; then
    echo "FAIL: $file no longer contains '$needle' — positive control broken"
    FAILED=1
    continue
  fi

  hits=$(strip_prose "$file" | grep -nEi "$FORBIDDEN" || true)
  if [ -n "$hits" ]; then
    echo "FAIL: a paywall vocabulary reached the safety path in $file:"
    printf '%s\n' "$hits"
    echo "      Block and report are NEVER paywalled (product owner, standing"
    echo "      instruction). If this is a false positive, rename the symbol —"
    echo "      do not widen the pattern."
    FAILED=1
  fi
done

if [ "$FAILED" -ne 0 ]; then
  exit 1
fi
echo "PASS: the safety path carries no paywall vocabulary"
