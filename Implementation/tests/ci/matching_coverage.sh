#!/usr/bin/env bash
# matching_coverage.sh — the M6 matching requirements stay covered after the legacy hosted runner was retired.
#
# Decision 3 of the M11-E verdict (2026-11-20) approved retiring tests/hosted/e2e_matching.sh PROVIDED its
# replacement covers the M6 requirements and stays part of CI. The replacement is a HOSTED suite (it needs DEV),
# so CI cannot run it; what CI can hold is that every requirement keeps its named check, and that the retired
# runner does not quietly come back. The coverage map is tests/retired/README.md.
set -uo pipefail
cd "$(dirname "$0")/../.."
F=tests/hosted/new_user_match_e2e.py
FAILED=0
[ -f "$F" ] || { echo "FAIL: $F is missing — the M6 matching requirements have no hosted coverage"; exit 1; }
for needle in \
  "the account provisions" \
  "the first like does NOT report a match" \
  "M6-3 after ONE like, no match row exists for the pair" \
  "THE SECOND LIKE IS A MUTUAL MATCH" \
  "M6-5 exactly ONE live match row for the pair" \
  "M6-6 both sessions reference ONE match id" \
  "describing the OTHER person by name" \
  "M6-8 a match is NOT a connection" \
  "M6-8b the pair ceiling is identical on both sides" \
  "M6-9 the match is audited ONCE" \
  "M6-9b the audit row shares the match's TRANSACTION" \
  "M6-9c the audit ledger REFUSES an update" \
  "M6-10 a REPEATED like still reports the match" \
  "M6-10b" \
  "M6-10c" \
  "M6-B the client cannot insert a match" \
  "M6-B positive" \
  "no coordinate, cell or jurisdiction leaves the feed"; do
  if ! grep -qF "$needle" "$F"; then
    echo "FAIL: $F no longer checks: $needle"; FAILED=1
  fi
done
if [ -e tests/hosted/e2e_matching.sh ]; then
  echo "FAIL: the retired hosted runner is back in tests/hosted/ — it counts the whole shared DEV database"
  FAILED=1
fi
[ "$FAILED" -eq 0 ] && { echo "PASS: every M6 matching requirement has its hosted check"; exit 0; }
exit 1
