#!/usr/bin/env bash
# logging_rule.sh — static enforcement of the logging rule (rule 50 / TDD E5).
#
# The runtime scrubber in _shared/log.ts is the primary control. This catches the two ways
# around it:
#   1. calling console.log / console.error directly, bypassing the scrubber
#   2. logging a whole object, where field names are not visible to review
#
# Why it matters more than it looks: platform logs are ingested and stored OUTSIDE the
# primary region, so a logged answer is also an international transfer of intimate data.

set -euo pipefail

FAILED=0
FN_DIR="supabase/functions"

if [ ! -d "$FN_DIR" ]; then
  echo "no functions directory yet — logging rule check is a no-op"
  exit 0
fi

# 1. Direct console use outside the logger itself.
offenders=$(grep -rn --include='*.ts' -E '\bconsole\.(log|error|warn|info|debug)\(' "$FN_DIR" \
            | grep -v '_shared/log.ts' || true)
if [ -n "$offenders" ]; then
  echo "FAIL: direct console use bypasses the log scrubber:"
  echo "$offenders"
  echo "      Use log.info / log.warn / log.error from _shared/log.ts."
  FAILED=1
fi

# 2. Spreading or stringifying an object into a log call.
spreads=$(grep -rn --include='*.ts' -E 'log\.(info|warn|error|debug)\([^)]*(\.\.\.|JSON\.stringify)' "$FN_DIR" || true)
if [ -n "$spreads" ]; then
  echo "FAIL: spreading or stringifying an object into a log call hides its field names:"
  echo "$spreads"
  echo "      Name each field explicitly so the scrubber and the reviewer can both see it."
  FAILED=1
fi

# 3. Logging an error object directly: a thrown message can contain a row value.
raw_err=$(grep -rn --include='*.ts' -E 'log\.(error|warn)\([^)]*\b(err|error|e)\b[^)]*\)' "$FN_DIR" \
          | grep -v 'logError' | grep -v '_shared/log.ts' || true)
if [ -n "$raw_err" ]; then
  echo "FAIL: log an error via logError(), which records its code and type, never its message:"
  echo "$raw_err"
  FAILED=1
fi

if [ "$FAILED" -ne 0 ]; then
  exit 1
fi

echo "PASS: logging rule holds"
