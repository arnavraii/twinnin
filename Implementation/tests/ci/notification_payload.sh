#!/usr/bin/env bash
# notification_payload.sh — intimate content can never reach a push payload.
#
# A STRUCTURAL control, not a reminder. The product owner's instruction is that
# notification payloads carry no game answers, no chemistry information, no
# report or block information and no message body. The way that gets broken is
# not by anybody deciding to break it: it is by somebody adding a preview
# "because every other messaging app has one", a year from now, in a file nobody
# re-reads.
#
# Two halves, and the second matters as much as the first (rule 74):
#
#   1. The dispatcher and the push transport must not reach message, answer,
#      chemistry or report content AT ALL — not by query, not by import.
#   2. The PAIRED POSITIVE CONTROL: each file must exist and must still contain
#      the call that makes it the dispatcher, so a check that went blind because
#      the code moved FAILS rather than passes.
#
# The schema half of this control is in the migration — `app.notifications` has
# no column that could hold content, and the template constraint refuses a
# content placeholder — and in tests/sql/280 §H. This is the code half.
set -uo pipefail
cd "$(dirname "$0")/../.."

FAILED=0

# path:must-contain — the positive control for each file.
PATHS=(
  "supabase/functions/notifications-dispatch/index.ts:app.claim_notifications"
  "supabase/functions/_shared/push.ts:interface PushProvider"
  "supabase/migrations/0049_notifications.sql:create table app.notifications"
  "supabase/migrations/0051_notification_templates.sql:notification_templates"
)

# What a payload must never be able to reach. Tables and columns, by name.
# NOT `\.body`. The notification TEMPLATE has a body — reviewed copy with one
# {name} placeholder — and the dispatcher reads it, which is the feature. The
# forbidden thing is reaching a MESSAGE body, an answer, a chemistry value or a
# report narrative, so the pattern names those rather than the word "body".
FORBIDDEN='app\.messages|app\.round_answers|app\.user_reports|app\.chemistry_|from app\.prompt_|message_body|message_text|preview|snippet|option_key|narrative'

# Comments explain these rules, so prose has to come out before the search — or
# the only way to pass would be to delete the explanation. Same reasoning as
# strip_prose in safety_never_paywalled.sh.
strip_prose() {
  # Line comments, SQL comments, AND block/doc comments. The first version
  # stripped only `//` and `--`, so every `/** ... */` header — which is where
  # these files EXPLAIN that they must not reach a message — tripped the check.
  # The only way to pass would have been to delete the explanation.
  sed -e 's@//.*@@' -e 's@--.*@@' "$1" |
    sed -e 's@^[[:space:]]*\*.*@@' -e 's@/\*.*@@' -e 's@.*\*/@@'
}

for entry in "${PATHS[@]}"; do
  file="${entry%%:*}"
  needle="${entry#*:}"

  if [ ! -f "$file" ]; then
    echo "FAIL: $file does not exist."
    echo "      The check cannot pass by looking at nothing (rule 74)."
    FAILED=1
    continue
  fi
  if ! grep -qF "$needle" "$file"; then
    echo "FAIL: $file no longer contains '$needle'."
    echo "      Either the notification path moved, or this check went blind."
    FAILED=1
    continue
  fi
done

# Only the two CODE files are searched for content access. The migrations
# legitimately name the tables they constrain.
for file in supabase/functions/notifications-dispatch/index.ts \
            supabase/functions/_shared/push.ts \
            supabase/functions/notifications-register/index.ts \
            supabase/functions/notifications-preferences/index.ts; do
  [ -f "$file" ] || continue
  hits=$(strip_prose "$file" | grep -nE "$FORBIDDEN" || true)
  if [ -n "$hits" ]; then
    echo "FAIL: the notification path can reach content in $file:"
    printf '%s\n' "$hits"
    echo "      A push payload carries a class, a display name and opaque ids."
    echo "      Intimate content never reaches one (rule 50, product owner"
    echo "      standing instruction). If this is a false positive, rename the"
    echo "      symbol — do not widen the pattern."
    FAILED=1
  fi
done

# And the template table must still refuse a content placeholder. Asserted
# against the migration rather than against a running database, so the check
# works in CI with no container.
if ! grep -q 'notification_templates_no_content_placeholder' \
     supabase/migrations/0049_notifications.sql; then
  echo "FAIL: the template content-placeholder constraint is gone."
  echo "      It is what stops a template interpolating a message into a push."
  FAILED=1
fi

if [ "$FAILED" -ne 0 ]; then
  exit 1
fi
echo "PASS: no notification path can reach intimate content"
