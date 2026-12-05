#!/usr/bin/env bash
# migration_lint.sh — forward-only migrations (TDD migration strategy, rule 2 discipline).
#
# Four rules, each painful to introduce later:
#   1. Forward-only: an applied migration is never edited. A mistake gets a new migration.
#   2. Sequential, zero-padded, unique numbering.
#   3. Destructive DDL is flagged for review rather than silently merged.
#   4. Every migration is a transaction, so a partial apply cannot leave a split schema.

set -euo pipefail

DIR="supabase/migrations"
FAILED=0

[ -d "$DIR" ] || { echo "no migrations directory"; exit 0; }

# ---------------------------------------------------------------- naming
for f in "$DIR"/*.sql; do
  base=$(basename "$f")
  if ! echo "$base" | grep -qE '^[0-9]{4}_[a-z0-9_]+\.sql$'; then
    echo "FAIL: $base does not match NNNN_lower_snake.sql"
    FAILED=1
  fi
done

dupes=$(ls "$DIR" | grep -oE '^[0-9]{4}' | sort | uniq -d || true)
if [ -n "$dupes" ]; then
  echo "FAIL: duplicate migration numbers: $dupes"
  FAILED=1
fi

# ---------------------------------------------------------------- transactional
for f in "$DIR"/*.sql; do
  if ! grep -qiE '^\s*begin\s*;' "$f"; then
    echo "FAIL: $(basename "$f") does not open a transaction"
    FAILED=1
  fi
  if ! grep -qiE '^\s*commit\s*;' "$f"; then
    echo "FAIL: $(basename "$f") does not commit"
    FAILED=1
  fi
done

# ---------------------------------------------------------------- forward-only
# An already-merged migration must not be modified. Compare against the base branch.
if [ -n "${GITHUB_BASE_REF:-}" ]; then
  git fetch --quiet origin "$GITHUB_BASE_REF" || true
  changed=$(git diff --name-only --diff-filter=M "origin/$GITHUB_BASE_REF"...HEAD -- "$DIR" || true)
  if [ -n "$changed" ]; then
    echo "FAIL: these migrations were MODIFIED. Migrations are forward-only — correct a"
    echo "      mistake with a new migration, because an edited one makes environments"
    echo "      diverge silently:"
    echo "$changed"
    FAILED=1
  fi
fi

# ---------------------------------------------------------------- destructive DDL
# Expand/contract: add, backfill, switch, then drop in a LATER migration. A drop in the
# same deploy as the code change has no rollback that preserves data.
# SESSION TEMP TABLES ARE NOT DESTRUCTIVE DDL, and the first version of this
# check could not tell the difference.
#
# 0022 computes its measurements in temp tables named with a leading underscore
# and drops them at the end of the function body. The check read those as drops
# of persistent tables and demanded MIGRATION_DESTRUCTIVE_APPROVED=yes — which
# would have been the worst possible outcome: the flag would then be set on
# every run as a matter of routine, and a real `drop table users` would sail
# through behind it. A gate that always fails is a gate nobody reads.
#
# So the exemption is narrow and self-verifying rather than a blanket one. A
# `drop table if exists _x` is exempt ONLY in a file that also creates `_x` as a
# TEMP table. A persistent table called `_x`, or a temp-looking drop with no
# matching create, is still reported.
exempt_temp_drop() {
  local file="$1" line="$2"
  local name
  name=$(echo "$line" | grep -oiE 'drop\s+table\s+(if\s+exists\s+)?_[a-z0-9_]+' \
         | grep -oE '_[a-z0-9_]+$') || return 1
  [ -n "$name" ] || return 1
  grep -qiE "create\s+temp\s+table\s+(if\s+not\s+exists\s+)?${name}\b" "$file"
}

destructive=""
while IFS= read -r hit; do
  [ -n "$hit" ] || continue
  file=${hit%%:*}
  rest=${hit#*:}
  text=${rest#*:}
  if exempt_temp_drop "$file" "$text"; then continue; fi
  destructive="${destructive}${hit}"$'\n'
done < <(grep -rniE '^\s*(drop\s+(table|column)|alter\s+table\s+\S+\s+drop\s+column)' "$DIR" || true)
destructive=$(echo "$destructive" | sed '/^$/d')
REGISTER="$DIR/DESTRUCTIVE-APPROVALS.md"
if [ -n "$destructive" ]; then
  echo "NOTE: destructive DDL found. It is permitted only as the final step of an"
  echo "      expand/contract sequence, in a migration separate from the code change:"
  echo "$destructive"
  # AUTHORIZATION IS PER MIGRATION, not per job. A job-wide flag authorizes every
  # destructive change that lands after it, including one nobody looked at, so each
  # destructive migration is named in the register with who authorized it and why.
  unregistered=""
  while read -r hit; do
    [ -n "$hit" ] || continue
    base=$(basename "${hit%%:*}")
    grep -q "$base" "$REGISTER" 2>/dev/null || unregistered="$unregistered $base"
  done < <(printf '%s
' "$destructive")
  unregistered=$(printf '%s' "$unregistered" | tr ' ' '
' | sort -u | tr '
' ' ')

  if [ -n "$(printf '%s' "$unregistered" | tr -d ' ')" ]; then
    if [ "${MIGRATION_DESTRUCTIVE_APPROVED:-}" = "yes" ]; then
      echo "NOTE: proceeding on MIGRATION_DESTRUCTIVE_APPROVED for:$unregistered"
      echo "      That flag is an escape hatch, not the authorization. Record the"
      echo "      migration in $REGISTER."
    else
      echo "FAIL: destructive migration(s) not in $REGISTER:$unregistered"
      echo "      Record the authorization — who approved it, when, and against what"
      echo "      decision — or set MIGRATION_DESTRUCTIVE_APPROVED=yes to proceed"
      echo "      without it and say so in the run."
      FAILED=1
    fi
  else
    echo "      Each one is authorized in $REGISTER."
  fi
fi

# ---------------------------------------------------------------- retention metadata
# REPLACED (M11-B, 2026-11-19). This used to pass if ANY migration contained the word "retention" —
# it could never catch an unclassified personal table. Coverage is now tested against the migrated
# SCHEMA by tests/sql/420_privacy_inventory.sql (every table classified; person-referencing tables
# personal; account-deletion behaviour pinned). This lint only refuses to run without that suite.
if [ ! -f "$(dirname "$0")/../sql/420_privacy_inventory.sql" ]; then
  echo "FAIL: tests/sql/420_privacy_inventory.sql is missing — personal-data coverage would go untested."
  FAILED=1
fi

[ "$FAILED" -ne 0 ] && exit 1
echo "PASS: migration lint"
