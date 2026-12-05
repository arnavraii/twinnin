#!/usr/bin/env bash
# harness_integrity.sh — the verification harness checks itself, once.
#
# Nine defects were found in the verification code during M6, against six in the
# product. That ratio is the reason this exists: a harness that reports PASS is
# evidence, and evidence from a broken harness is worse than none, because it is
# believed.
#
# It is deliberately a BOUNDED, mechanical pass over the properties that failed,
# not an open invitation to keep auditing. Each check below corresponds to a
# defect that actually happened. After it passes, the harness is frozen — see
# `Milestones/M6/M6-Harness-Integrity.md` — and is revisited only on a concrete
# failure signal.
#
# Usage: bash tests/ci/harness_integrity.sh

set -uo pipefail

cd "$(dirname "$0")/../.."          # Implementation/

FAILED=0
CHECKS=0

ok()   { CHECKS=$((CHECKS+1)); printf 'PASS  %s\n' "$1"; }
bad()  { CHECKS=$((CHECKS+1)); FAILED=$((FAILED+1)); printf 'FAIL  %s\n' "$1"; }
note() { printf '      %s\n' "$1"; }

WORKFLOW=.github/workflows/verify.yml

echo "=== 1. required CI scripts are actually invoked ==="
# The defect: schema_qualification.sh and rollback_recovery.sh existed, passed,
# and were run by nobody. A gate that no pipeline calls is a file.
MISSING=""
for f in tests/ci/*.sh; do
  base=$(basename "$f")
  grep -q "$base" "$WORKFLOW" || MISSING="$MISSING $base"
done
if [ -z "$MISSING" ]; then
  ok "every tests/ci script is referenced by $WORKFLOW"
else
  bad "CI scripts never invoked:$MISSING"
fi

# The client suite is the other thing that was never run anywhere.
if grep -q "flutter test" "$WORKFLOW"; then
  ok "the Flutter client suite runs in CI"
else
  bad "no job runs 'flutter test' — the client suite is not enforced anywhere"
fi

echo
echo "=== 2. command failures propagate ==="
for f in tests/ci/*.sh tests/e2e/*.sh tests/hosted/*.sh tests/android/*.sh; do
  base=$(basename "$f")
  if grep -qE '^set -[a-z]*e[a-z]*o? ?(pipefail)?' "$f"; then
    continue
  fi
  # A script may deliberately run without -e when it reports many checks and
  # must not stop at the first failure, or when it is a teardown that must
  # tolerate an already-absent resource. It then has to account for failure
  # itself — by counting, or by verifying its end state and exiting non-zero.
  # Tested as a PROPERTY, not against a list of variable names. The first
  # version listed the counters it knew about and flagged `authorization.sh`,
  # which counts failures perfectly well in a variable called FAIL. A check
  # that hard-codes the spellings it has already seen only ever catches the
  # scripts that were written before it.
  if grep -qE '^set -[a-z]*u' "$f"      && grep -qE '^[A-Z_]*(FAIL|STATUS|SURVIVOR|NAV)[A-Z_]*=' "$f"      && grep -qE 'exit 1' "$f"; then
    continue
  fi
  bad "$base neither exits on error nor counts failures"
done
[ "$FAILED" -eq 0 ] && ok "every harness script exits on error or counts its own failures"

echo
echo "=== 3. PASS / FAIL / UNKNOWN cannot collapse ==="
# The defect this guards: summaries counted with grep -c on prefixes. If a FAIL
# message could also start with PASS, or an UNKNOWN were counted as a pass, the
# summary would be wrong in the most dangerous direction.
V=tests/android/validate.sh
if grep -qE "grep -c '\^PASS'" "$V" && grep -qE "grep -c '\^FAIL'" "$V" \
   && grep -qE "grep -c '\^UNKNOWN'" "$V"; then
  ok "validate.sh counts PASS, FAIL and UNKNOWN as three separate anchored classes"
else
  bad "validate.sh does not count all three verdict classes separately"
fi

# A verdict line must not assert a DIFFERENT verdict. The first version of this
# check flagged `say "UNKNOWN TalkBack: ... An UNKNOWN is not a pass."` for
# repeating its own word, which is prose, not a second verdict.
CROSSED=0
for a in PASS FAIL UNKNOWN; do
  for b in PASS FAIL UNKNOWN; do
    [ "$a" = "$b" ] && continue
    if grep -qE "^\s*say \"$a[^\"]*\b$b\b" "$V"; then
      bad "a $a line in validate.sh also asserts $b"
      CROSSED=1
    fi
  done
done
[ "$CROSSED" -eq 0 ] && ok "no verdict line asserts a different verdict"

# An UNKNOWN must never be reported as success anywhere. `--exclude` keeps this
# script out of its own search: the first version matched the very line that
# performs the search, which is the oldest mistake in grep-based checking.
if grep -rnE 'UNKNOWN[^\n]*(is a pass|counts as a pass|treated as pass)' tests/ \
     --exclude=harness_integrity.sh >/dev/null 2>&1; then
  bad "something describes UNKNOWN as a pass"
else
  ok "UNKNOWN is never treated as a pass"
fi

echo
echo "=== 4. assertion totals, counted a second way ==="
# The defect: `grep -c` counts matching LINES, and `GROUPS` is a bash builtin
# array. Both produced plausible, wrong totals. This counts statically, by a
# different method, so the runtime figure has something to disagree with.
STATIC=$(grep -rhoE "raise notice 'PASS" tests/sql/*.sql | wc -l | tr -d ' ')
SUITES=$(ls tests/sql/*.sql | wc -l | tr -d ' ')
note "static count: $STATIC 'raise notice PASS' statements across $SUITES suites"
if [ "$STATIC" -gt 0 ]; then
  ok "assertion groups are independently countable from source ($STATIC)"
else
  bad "could not count assertion groups statically"
fi

echo
echo "=== 5. deterministic Android starting state ==="
NEEDED=(
  "settings delete secure enabled_accessibility_services"
  "settings put system font_scale 1.0"
  "animator_duration_scale"
  "pm clear com.google.android.inputmethod.latin"
  "dismiss_system_dialogs"
)
MISS=""
for n in "${NEEDED[@]}"; do
  grep -q "$n" "$V" || MISS="$MISS; $n"
done
if [ -z "$MISS" ]; then
  ok "validate.sh resets accessibility, text scale, animation, IME and dialogs"
else
  bad "deterministic start is incomplete:$MISS"
fi

echo
echo "=== 6. screen identity is verified before measurement ==="
if grep -q "foreign_focus" "$V" && grep -q "UNKNOWN: a window that is not the app" "$V"; then
  ok "a launch that finds a foreign window aborts as UNKNOWN rather than measuring it"
else
  bad "nothing checks which window is in front before measuring"
fi
if grep -q "mInputShown=true" "$V"; then
  ok "the keyboard check waits on the IME state rather than on a pixel diff"
else
  bad "the keyboard check does not verify the IME actually came up"
fi

echo
echo "=== 7. the navigation-change guard is retained ==="
if grep -q "tap_expect_change" "$V"; then
  USES=$(grep -c "tap_expect_change " "$V")
  ok "tap_expect_change present and used ($((USES - 1)) navigation taps guarded)"
else
  bad "the navigation-change guard has been removed"
fi

echo
echo "=== 8. accessibility state is cleaned up ==="
# `settings put secure <key> ''` prints Bad arguments and leaves the value.
if grep -q "settings put secure enabled_accessibility_services ''" "$V"; then
  bad "clearing with 'settings put ... \\'\\'' does not work; use settings delete"
else
  ok "accessibility services are cleared with 'settings delete'"
fi
if grep -q "trap restore EXIT" "$V"; then
  ok "device settings are restored on exit, including on failure"
else
  bad "no EXIT trap restores device settings"
fi

echo
echo "=== 9. fixture setup and teardown ==="
UP=tests/e2e/up.sh
DOWN=tests/e2e/down.sh
LEAKED=""
# Volumes are excluded deliberately: `twinnin-e2e-deno` is a shared Deno module
# cache, and removing it with the stack would re-download supabase-js on every
# run. It holds no data from the run, so it is a cache, not a fixture. The
# distinction is checked rather than assumed — anything created with
# `docker run` must be torn down.
VOLUMES=$(grep -oE 'docker volume create [a-z0-9-]+' "$UP" | awk '{print $NF}')
for c in $(grep -oE 'twinnin-e2e-[a-z-]+' "$UP" | sort -u); do
  echo "$VOLUMES" | grep -qx "$c" && continue
  grep -q "$c" "$DOWN" || LEAKED="$LEAKED $c"
done
# The function containers are named by prefix + slug, so check the prefix too.
grep -q "twinnin-e2e-fn-" "$DOWN" || LEAKED="$LEAKED twinnin-e2e-fn-*"
if [ -z "$LEAKED" ]; then
  ok "every container up.sh creates is removed by down.sh"
else
  bad "containers created but never torn down:$LEAKED"
fi
if grep -q 'rm -f "$RUNTIME/env.sh"' "$DOWN"; then
  ok "generated credentials are removed with the stack"
else
  bad "down.sh leaves the generated credential file behind"
fi

# EXTENDED 2026-10-31 on concrete evidence, not suspicion: `authorization.sh`
# created a probe user and an application row on the hosted project and removed
# neither. This check covered the local stack's containers only, so it had
# nothing to say about a hosted script's fixtures.
#
# A hosted script that creates a user must also remove it. Evidence the run
# produced — the E2E users, their match, the append-only audit rows — is not a
# fixture and is deliberately out of scope here.
for f in tests/hosted/*.sh; do
  base=$(basename "$f")
  grep -q 'admin/users' "$f" || continue          # does not create a user
  grep -q 'seed.sh' "$f" && continue              # delegates to the seeder
  if grep -qE 'DELETE "\$SUPABASE_URL/auth/v1/admin/users|TEARDOWN' "$f"; then
    ok "$base removes the user it creates"
  else
    bad "$base creates a hosted user and never removes it"
  fi
done

echo
echo "=== 10. no shell reserved / builtin variable collisions ==="
# The defect: `GROUPS=...` silently did nothing, because GROUPS is a bash
# builtin array. The total it produced looked plausible and was wrong.
BUILTINS="BASH BASHOPTS BASHPID BASH_ARGC BASH_ARGV BASH_COMMAND BASH_LINENO
BASH_SOURCE BASH_SUBSHELL BASH_VERSION COMP_WORDS DIRSTACK EUID FUNCNAME GROUPS
HISTCMD HOSTNAME HOSTTYPE LINENO MACHTYPE OLDPWD OPTARG OPTIND OSTYPE PIPESTATUS
PPID PWD RANDOM SECONDS SHELLOPTS SHLVL UID"
COLLIDE=""
for f in $(find tests -name '*.sh'); do
  for b in $BUILTINS; do
    if grep -qE "^\s*(export\s+)?${b}=" "$f"; then
      COLLIDE="$COLLIDE $(basename "$f"):$b"
    fi
  done
done
if [ -z "$COLLIDE" ]; then
  ok "no script assigns to a bash builtin or reserved variable"
else
  bad "assignments to builtin variables:$COLLIDE"
fi

echo
echo "================================================================"
if [ "$FAILED" -eq 0 ]; then
  echo "HARNESS INTEGRITY PASSED — $CHECKS checks, 0 failures"
  echo
  echo "The harness is frozen at this point. Revisit it on a concrete failure"
  echo "signal, not on suspicion: repeatedly auditing a passing harness costs"
  echo "the attention the product needs."
  exit 0
fi
echo "HARNESS INTEGRITY FAILED — $FAILED of $CHECKS checks"
exit 1
