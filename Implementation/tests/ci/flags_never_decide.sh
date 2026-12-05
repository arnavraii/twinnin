#!/usr/bin/env bash
# flags_never_decide.sh — M10-C. An experiment flag never decides a protected outcome.
#
# 0078 refuses a flag KEY in a protected namespace. That stops someone NAMING a flag
# `eligibility.relax`; it does not stop someone calling `flag_variant('discover.x')` from
# inside `is_interactive`. This gate covers the second route: the CURRENT definition of every
# protected server function, and every safety endpoint, must not consult a flag at all.
#
# Positive control (rule 74): each protected function's definition must be FOUND, or the
# check went blind because something was renamed.
set -uo pipefail
cd "$(dirname "$0")/../.."

FAILED=0
FLAG_VOCAB='flag_variant|my_flags|flag_bucket|policy\.flags'

# Eligibility, enforcement, entitlement, consent, safety, policy resolution.
PROTECTED_FNS=(
  is_interactive capability_allowed active_entitlements
  block_user report_user
  safety_resources_for safety_resources_in
  schedule_checkin claim_checkin_work decide_contact_confirmation
  operator_context require_operator_permission
  review_report reopen_report
  classify_alcohol
  support_open_case support_my_cases support_my_case support_user_reply
  restricted_for active_restriction apply_restriction lift_restriction my_restriction
  restriction_appeal decide_appeal conversation_send_eligibility date_plan_eligibility
)

for fn in "${PROTECTED_FNS[@]}"; do
  # CORRECTED 2026-11-20 (rule 58): only a CREATE counts as a definition. The first version matched any
  # `function app.X(` text, so 0100's `revoke all on function app.is_interactive(uuid)` was taken for the latest
  # definition and the gate went blind ("could not read the body"). The check itself is unchanged.
  file=$(grep -lE "create (or replace )?function app\.${fn}\(" supabase/migrations/*.sql | sort | tail -1)
  if [ -z "$file" ]; then
    echo "FAIL: no definition of app.${fn} found — the check went blind"
    FAILED=1
    continue
  fi
  # The LAST definition in the LAST file that defines it: from its header to the closing
  # dollar-quote line.
  body=$(awk -v fn="function app.${fn}(" '
    index($0, fn) && $0 ~ /create (or replace )?function/ { buf = ""; on = 1 }
    on { buf = buf $0 "\n"; if ($0 ~ /^\$[a-z]*\$;/) { last = buf; on = 0 } }
    END { printf "%s", last }' "$file")
  if [ -z "$body" ]; then
    echo "FAIL: could not read the body of app.${fn} in $file"
    FAILED=1
    continue
  fi
  if printf '%s' "$body" | grep -qE "$FLAG_VOCAB"; then
    echo "FAIL: app.${fn} ($file) consults an experiment flag — protected outcomes are policy, never a variant"
    FAILED=1
  fi
done

for f in supabase/functions/safety-block/index.ts supabase/functions/safety-report/index.ts \
         supabase/functions/safety-resources/index.ts supabase/functions/dates-checkin/index.ts \
         supabase/functions/contact-confirm/index.ts supabase/functions/age-eligibility-submit/index.ts \
         supabase/functions/consent-withdraw/index.ts supabase/functions/admin-moderation/index.ts \
         supabase/functions/support-cases/index.ts supabase/functions/admin-support/index.ts \
         supabase/functions/restriction-status/index.ts; do
  # (_shared/restriction.ts is NOT scanned: it classifies every endpoint by name, flags-view
  # included, and consults nothing — the decision it feeds is app.restricted_for, scanned above.)
  if [ ! -f "$f" ]; then
    echo "FAIL: $f is missing — the check went blind"
    FAILED=1
    continue
  fi
  if grep -vE '^\s*(//|\*|/\*)' "$f" | grep -qE "$FLAG_VOCAB|flags-view"; then
    echo "FAIL: $f consults an experiment flag"
    FAILED=1
  fi
done

if [ "$FAILED" -eq 0 ]; then
  echo "PASS: ${#PROTECTED_FNS[@]} protected functions and the safety endpoints consult no flag"
fi
[ "$FAILED" -eq 0 ] || exit 1
