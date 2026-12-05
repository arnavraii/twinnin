#!/usr/bin/env bash
# firebase_allowlist.sh — converts a documented boundary into a mechanical one.
#
# TDD Firebase boundary: FCM, Crashlytics and Analytics ONLY. Firestore is explicitly not
# the datastore; Firebase Auth would split identity; Remote Config has no audit trail and
# would undo jurisdiction-as-data (rule 7).
#
# The predictable first breach is Remote Config "for a quick toggle", which is exactly why
# this runs in CI rather than living in a review checklist.

set -euo pipefail

PERMITTED='^firebase_(core|messaging|crashlytics|analytics)$'
FAILED=0

pubspecs=$(find . -name pubspec.yaml -not -path '*/build/*' 2>/dev/null || true)

if [ -z "$pubspecs" ]; then
  echo "no pubspec.yaml yet (Flutter app not scaffolded) — allowlist check is a no-op"
  exit 0
fi

for pubspec in $pubspecs; do
  # dependency names at two-space indentation, i.e. direct dependencies
  deps=$(grep -oE '^  (firebase|cloud_firestore)[a-z_]*:' "$pubspec" | tr -d ' :' || true)
  for dep in $deps; do
    if ! echo "$dep" | grep -qE "$PERMITTED"; then
      echo "FAIL: $pubspec declares '$dep'"
      echo "      Permitted: firebase_core, firebase_messaging, firebase_crashlytics,"
      echo "      firebase_analytics. Firestore, Firebase Auth, Remote Config, Storage,"
      echo "      Functions and Hosting are prohibited by the TDD."
      FAILED=1
    fi
  done
done

# Belt and braces: catch the packages by name anywhere in the tree.
if grep -rIl --exclude-dir=.git --exclude-dir=build --exclude-dir=tests \
     -E '(cloud_firestore|firebase_remote_config|firebase_auth|firebase_storage|firebase_functions)' . 2>/dev/null; then
  echo "FAIL: a prohibited Firebase package is referenced above."
  FAILED=1
fi

if [ "$FAILED" -ne 0 ]; then
  exit 1
fi

echo "PASS: Firebase boundary holds"
