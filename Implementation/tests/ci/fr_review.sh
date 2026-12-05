#!/usr/bin/env bash
# fr_review.sh — M11-D. The fr-CA review ledger is honest: every "reviewed" names a registered human
# reviewer and matches the exact English + French that ship (a changed string is STALE and fails).
# The unreviewed backlog does NOT fail this gate — it is the work. M11-D's exit uses `exit-gate`.
set -eu
cd "$(dirname "$0")/../.."
python -I tests/l10n/fr_review.py check
python -I tests/l10n/fr_review_test.py
