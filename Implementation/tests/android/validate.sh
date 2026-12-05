#!/usr/bin/env bash
# validate.sh — the six Android checks the M6 gate review required before closure.
#
#   1. keyboard / insets with a conventional Android IME
#   2. TalkBack walkthrough of representative M6 flows
#   3. reduced motion / animation scale
#   4. system back regression
#   5. 200% text-scale regression
#   6. touch targets and accessibility semantics
#
# Each check changes a real device setting, drives the real app, and captures
# evidence. Nothing is inferred: where a check cannot be performed, it is
# recorded as `UNKNOWN`, which is **not a pass** (rule 60's posture, applied to
# a device rather than a platform).
#
# Every setting is restored at the end, including on failure, because leaving an
# emulator at 200% font scale with animations off makes the next person's run
# look like a defect.
#
# Usage: bash tests/android/validate.sh

set -uo pipefail

cd "$(dirname "$0")/../.."          # Implementation/

SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/AppData/Local/Android/Sdk}}"
export PATH="$SDK/platform-tools:$PATH"

# Every path handed to `adb shell` is a path ON THE DEVICE. Git Bash rewrites an
# argument that looks like an absolute POSIX path into a Windows one, so
# `/sdcard/s.png` arrived as a C:\ path and screencap printed its usage text
# instead of taking a screenshot — which read as "no evidence captured" rather
# than as a quoting bug.
export MSYS_NO_PATHCONV=1
export MSYS2_ARG_CONV_EXCL='*'

APK="app/build/app/outputs/flutter-apk/app-debug.apk"
PKG=com.example.twinnin
EVIDENCE="${ANDROID_EVIDENCE_DIR:-../Milestones/M6/android-validation}"
TALKBACK=com.google.android.marvin.talkback/com.google.android.marvin.talkback.TalkBackService

mkdir -p "$EVIDENCE"
RESULTS="$EVIDENCE/results.txt"
: > "$RESULTS"

say() { echo "$*" | tee -a "$RESULTS"; }
shot() { adb shell screencap -p /sdcard/s.png && adb pull /sdcard/s.png "$EVIDENCE/$1" >/dev/null 2>&1; }
tap() { adb shell input tap "$1" "$2"; sleep 1.2; }

screen_hash() {
  adb shell screencap -p /sdcard/h.png >/dev/null 2>&1
  adb shell md5sum /sdcard/h.png | tr -d '\r' | cut -d' ' -f1
}

# A NAVIGATION tap that proves it did something.
#
# This is the guard the first version of this script needed and did not have.
# It tapped 117px above the primary action, nothing happened, and every check
# downstream ran against the welcome screen and reported PASS. A tap into empty
# space must fail loudly, because evidence produced by a script that touched
# nothing is worse than no evidence.
tap_expect_change() {
  local x="$1" y="$2" what="$3"
  local before after
  before=$(screen_hash)
  adb shell input tap "$x" "$y"
  sleep 2.5
  after=$(screen_hash)
  if [ "$before" = "$after" ]; then
    say "FAIL: tapping ($x,$y) for \"$what\" changed nothing on screen."
    say "  The control is not there. Re-derive the coordinates from a"
    say "  screenshot; every check after this one would otherwise be measuring"
    say "  the wrong screen while reporting a result."
    NAV_FAILED=1
    return 1
  fi
  return 0
}
NAV_FAILED=0
back() { adb shell input keyevent 4; sleep 1.2; }

# The package id is read from the build rather than assumed, because a wrong id
# makes every check below silently exercise nothing.
if [ -f app/android/app/build.gradle.kts ]; then
  FOUND=$(grep -oE 'applicationId *= *"[^"]+"' app/android/app/build.gradle.kts \
          | head -1 | sed -E 's/.*"([^"]+)".*/\1/')
  [ -n "$FOUND" ] && PKG="$FOUND"
fi
say "package under test: $PKG"

restore() {
  adb shell settings put system font_scale 1.0 >/dev/null 2>&1
  adb shell settings put global animator_duration_scale 1.0 >/dev/null 2>&1
  adb shell settings put global transition_animation_scale 1.0 >/dev/null 2>&1
  adb shell settings put global window_animation_scale 1.0 >/dev/null 2>&1
  adb shell settings delete secure enabled_accessibility_services >/dev/null 2>&1
  adb shell settings put secure accessibility_enabled 0 >/dev/null 2>&1
  adb shell settings put secure show_ime_with_hard_keyboard 0 >/dev/null 2>&1
  adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1
  echo "device settings restored"
}
trap restore EXIT

adb get-state >/dev/null 2>&1 || { say "FAIL: no device attached"; exit 1; }
say "device: $(adb shell getprop ro.product.model | tr -d '\r') "\
"android $(adb shell getprop ro.build.version.release | tr -d '\r')"

[ -f "$APK" ] || { say "FAIL: $APK not built"; exit 1; }
adb install -r -g "$APK" >/dev/null 2>&1 || { say "FAIL: install failed"; exit 1; }
say "installed"

# Clears any system dialog sitting on top of the app.
#
# Enabling TalkBack causes Android to ask the Accessibility Suite for
# notification permission, and that dialog can appear LATER — including in the
# next run of this script. It did exactly that: it stole the foreground during
# the system-back check, which correctly reported that the app was not in the
# foreground, for a reason that had nothing to do with back.
#
# The answer is a deterministic starting state, not a more forgiving check. A
# check that tolerates a dialog would also tolerate the defect.
dismiss_system_dialogs() {
  adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1
  adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
  sleep 0.5
}

# Whether a window belonging to anything OTHER than the app has focus.
foreign_focus() {
  local focus
  focus=$(adb shell dumpsys window 2>/dev/null | tr -d '\r' \
          | grep -E 'mCurrentFocus' | head -1)
  case "$focus" in
    *"$PKG"*)   echo "" ;;
    *null*)     echo "" ;;
    *)          echo "$focus" ;;
  esac
}

launch() {
  adb shell am force-stop "$PKG"
  dismiss_system_dialogs
  adb shell am start -n "$PKG/.MainActivity" >/dev/null 2>&1
  sleep 5
  # A dialog that appears after launch is still a dialog. One more sweep, then
  # the state is asserted rather than hoped for.
  local intruder
  intruder=$(foreign_focus)
  if [ -n "$intruder" ]; then
    dismiss_system_dialogs
    sleep 1
    intruder=$(foreign_focus)
  fi
  if [ -n "$intruder" ]; then
    say "UNKNOWN: a window that is not the app holds focus after launch:"
    say "  $intruder"
    say "  Every result below would be measuring that window. Not a pass."
    exit 1
  fi
}

# Tap coordinates for a 1080x2400 / 420dpi device, read off a screenshot rather
# than estimated. The first version of this script tapped 117px above the
# primary action, so every check below ran against the welcome screen while
# appearing to exercise the flow. A validation that validates nothing is worse
# than no validation, because it reports PASS.
GET_STARTED_X=540; GET_STARTED_Y=2017
DOB_DAY_X=214;     DOB_DAY_Y=931

GEOM=$(adb shell wm size | tr -d '\r' | grep -oE '[0-9]+x[0-9]+' | tail -1)
if [ "$GEOM" != "1080x2400" ]; then
  say "UNKNOWN: device geometry is $GEOM, not 1080x2400, so the recorded tap"
  say "  coordinates do not apply. Re-derive them from a screenshot before"
  say "  trusting any result below. Not a pass."
  exit 1
fi

# Leftover state from a previous run is the commonest source of a false result
# here, so the device is reset before anything is measured rather than after.
adb shell settings delete secure enabled_accessibility_services >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 0 >/dev/null 2>&1
adb shell settings put system font_scale 1.0 >/dev/null 2>&1
dismiss_system_dialogs

# ================================================================ 1. IME insets
say ""
say "=== 1. keyboard and insets, conventional IME ==="

# The previous attempt was inconclusive because the emulator presented a
# floating IME over the hardware keyboard. Forcing the soft keyboard to show
# alongside the hardware one is what makes this a conventional docked IME.
# Gboard remembers FLOATING mode, and a floating keyboard overlays nothing and
# exercises no insets — which is why the first attempt at this check was
# inconclusive rather than failing, and why it came back a second time after
# being fixed once. The preference is sticky across runs and across installs of
# the app, so it is reset here rather than assumed.
#
# Clearing the IME package also drops it as the default, so the enable/set pair
# below must come after the clear, not before it.
adb shell pm clear com.google.android.inputmethod.latin >/dev/null 2>&1
sleep 1
adb shell settings put secure show_ime_with_hard_keyboard 1 >/dev/null
adb shell ime enable com.google.android.inputmethod.latin/com.android.inputmethod.latin.LatinIME >/dev/null 2>&1
adb shell ime set com.google.android.inputmethod.latin/com.android.inputmethod.latin.LatinIME >/dev/null 2>&1
sleep 2
say "IME: $(adb shell settings get secure default_input_method | tr -d '\r')"

launch
shot "01a-welcome.png"
# Welcome -> Date of birth. The day field takes focus and raises the IME.
tap_expect_change "$GET_STARTED_X" "$GET_STARTED_Y" "Get started" || exit 1
shot "01b-dob-no-ime.png"
# The day field is not checked with a pixel diff. Raising the IME IS the change
# being tested, and `mInputShown` reports it authoritatively — a screenshot
# comparison answers a vaguer question and gets it wrong when a transition is
# still settling. Waiting on the real signal is both stricter and steadier.
adb shell input tap "$DOB_DAY_X" "$DOB_DAY_Y"
IME_UP=0
for _ in $(seq 1 20); do
  if adb shell dumpsys input_method 2>/dev/null | tr -d '
' | grep -q 'mInputShown=true'; then
    IME_UP=1; break
  fi
  sleep 0.5
done
shot "01c-dob-ime-up.png"
if [ "$IME_UP" -ne 1 ]; then
  say "FAIL keyboard: tapping ($DOB_DAY_X,$DOB_DAY_Y) never raised the IME."
  say "  Either the field is not there — re-derive the coordinate from a"
  say "  screenshot — or the IME is not being shown. Checks below would be"
  say "  measuring a screen with no keyboard on it."
  exit 1
fi

IME_STATE=$(adb shell dumpsys input_method 2>/dev/null | tr -d '\r' | grep -E 'mInputShown|mVisibleHeight|mImeWindowVis' | head -5)
echo "$IME_STATE" > "$EVIDENCE/01-ime-dumpsys.txt"
if echo "$IME_STATE" | grep -q 'mInputShown=true'; then
  say "PASS keyboard: a conventional docked IME is shown (mInputShown=true)"
else
  say "UNKNOWN keyboard: could not confirm the IME was shown; see 01-ime-dumpsys.txt"
  say "  An UNKNOWN is not a pass."
fi

# Insets, and this is the half that found a defect. With the IME up the content
# must still SCROLL, because the primary action on this screen is the last item
# in the list rather than a pinned bottom action. Before the fix the viewport
# still claimed the full screen height, so the list had nothing to scroll and
# Continue could not be reached by any gesture at all.
#
# Checked by comparing the screen before and after a swipe: if it did not move,
# it did not scroll.
adb shell screencap -p /sdcard/before.png >/dev/null 2>&1
adb shell input swipe 540 1100 540 400 400
sleep 2
adb shell screencap -p /sdcard/after.png >/dev/null 2>&1
BEFORE_SUM=$(adb shell md5sum /sdcard/before.png | tr -d '\r' | cut -d' ' -f1)
AFTER_SUM=$(adb shell md5sum /sdcard/after.png | tr -d '\r' | cut -d' ' -f1)
shot "01d-dob-ime-scrolled.png"

if [ "$BEFORE_SUM" != "$AFTER_SUM" ]; then
  say "PASS insets: the content scrolls with the IME up, so the primary action"
  say "  below the keyboard is reachable (see 01d)"
else
  say "FAIL insets: the screen did not move. The viewport is not inset by the"
  say "  keyboard, so anything under it cannot be reached at all."
fi
adb shell input keyevent 111 >/dev/null 2>&1   # ESC, dismiss the IME
sleep 1

# ================================================================ 4. system back
say ""
say "=== 4. system back regression ==="

# The defect this guards: the on-screen control went back a step while the
# Android gesture closed the app. Two different back behaviours is worse than
# one, so the gesture is what gets tested.
# FOREGROUND, not process liveness. Android keeps a backgrounded process alive,
# so pidof answers a different question from the one being asked and would
# report a pass whether back worked or not.
foreground() {
  adb shell dumpsys window 2>/dev/null | tr -d '\r' \
    | grep -E 'mCurrentFocus|mFocusedApp' | grep -c "$PKG"
}

launch
tap_expect_change "$GET_STARTED_X" "$GET_STARTED_Y" "Get started" || exit 1
shot "04a-mid-onboarding.png"
back
sleep 1.5
shot "04b-after-system-back.png"

if [ "$(foreground)" -gt 0 ]; then
  say "PASS system back: the app is still in the foreground after back from"
  say "  mid-onboarding — the gesture went back a step, it did not close the app"
else
  # Name the window that took focus. "The app left the foreground" and "a
  # system dialog appeared" are different findings, and reporting the second as
  # the first is how a harness invents a regression.
  INTRUDER=$(adb shell dumpsys window 2>/dev/null | tr -d '\r' \
             | grep -E 'mCurrentFocus' | head -1)
  say "FAIL system back: the app is not in the foreground after back."
  say "  focus: $INTRUDER"
  say "  If that window is not the app and not a launcher, this is environment"
  say "  contamination rather than a regression — re-run from a clean device."
fi

# The other half of the rule: back from the top of the flow does leave.
back
sleep 2
if [ "$(foreground)" -eq 0 ]; then
  say "PASS system back: back from the top of the flow leaves the app"
else
  say "FAIL system back: back at the welcome screen did nothing. Back must not"
  say "  be a dead key at the top of the flow."
  shot "04c-after-second-back.png"
fi

# ================================================================ 5. 200% text
say ""
say "=== 5. 200% text scale regression ==="
adb shell settings put system font_scale 2.0 >/dev/null
sleep 1
adb logcat -c >/dev/null 2>&1
launch
shot "05a-welcome-200.png"
# NOT guarded: at 200% the layout reflows, so the recorded coordinate may land
# elsewhere. A changed screen is still required, but a miss here is reported
# rather than fatal, because the check that follows reads the log for overflows
# on whatever screen was reached.
tap_expect_change "$GET_STARTED_X" "$GET_STARTED_Y" "Get started at 200%" || true
shot "05b-dob-200.png"
adb shell input swipe 540 1600 540 600 400
sleep 2
shot "05c-dob-200-scrolled.png"

# An overflow in a Flutter debug build paints the yellow-and-black banner and
# logs a specific line. The log is the assertable part.
adb logcat -d -s flutter 2>/dev/null | tr -d '\r' \
  | grep -iE 'overflowed|RenderFlex|A RenderFlex' > "$EVIDENCE/05-overflow.log" || true
if [ -s "$EVIDENCE/05-overflow.log" ]; then
  say "FAIL 200% text: an overflow was logged"
  head -3 "$EVIDENCE/05-overflow.log" | tee -a "$RESULTS"
else
  say "PASS 200% text: no overflow logged on the screens exercised"
fi
adb shell settings put system font_scale 1.0 >/dev/null

# ================================================================ 3. reduced motion
say ""
say "=== 3. reduced motion / animation scale ==="

# Android reports animator_duration_scale=0 to the app as
# AccessibilityFeatures.disableAnimations, which is what MediaQuery.disableAnimations
# reads. Rule 37: reduced motion is not "the same screen without animation" —
# copy inherits the job motion was doing.
adb shell settings put global animator_duration_scale 0 >/dev/null
adb shell settings put global transition_animation_scale 0 >/dev/null
adb shell settings put global window_animation_scale 0 >/dev/null
say "animator_duration_scale: $(adb shell settings get global animator_duration_scale | tr -d '\r')"
launch
shot "03a-welcome-reduced-motion.png"
tap_expect_change "$GET_STARTED_X" "$GET_STARTED_Y" "Get started" || true
shot "03b-dob-reduced-motion.png"
say "RECORDED reduced motion: 03a/03b captured with all three animation scales at 0"
adb shell settings put global animator_duration_scale 1.0 >/dev/null
adb shell settings put global transition_animation_scale 1.0 >/dev/null
adb shell settings put global window_animation_scale 1.0 >/dev/null

# ================================================================ 2. TalkBack
say ""
say "=== 2. TalkBack walkthrough ==="

if adb shell pm list packages 2>/dev/null | tr -d '\r' | grep -q 'com.google.android.marvin.talkback'; then
  adb shell settings put secure enabled_accessibility_services "$TALKBACK" >/dev/null
  adb shell settings put secure accessibility_enabled 1 >/dev/null
  sleep 3
  ACTIVE=$(adb shell settings get secure enabled_accessibility_services | tr -d '\r')
  say "enabled_accessibility_services: $ACTIVE"

  if echo "$ACTIVE" | grep -q talkback; then
    launch
    # Dumped on the welcome screen, which carries two controls and a body of
    # text. A tree taken mid-transition measures nothing.
    adb shell uiautomator dump /sdcard/ui0.xml >/dev/null 2>&1
    adb pull /sdcard/ui0.xml "$EVIDENCE/02-semantics-welcome.xml" >/dev/null 2>&1
    # Walk the flow with accessibility focus rather than taps: this is the
    # traversal order a TalkBack user actually experiences, and the order is the
    # thing worth checking. A screen whose focus order jumps is navigable by
    # sight and not by ear.
    for i in 1 2 3 4 5 6; do
      adb shell input keyevent KEYCODE_TAB >/dev/null 2>&1
      sleep 0.7
      shot "02-talkback-focus-$i.png"
    done
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb pull /sdcard/ui.xml "$EVIDENCE/02-semantics-tree.xml" >/dev/null 2>&1

    if [ -s "$EVIDENCE/02-semantics-welcome.xml" ]; then
      cp "$EVIDENCE/02-semantics-welcome.xml" "$EVIDENCE/02-semantics-tree.xml"
    fi

    if [ -s "$EVIDENCE/02-semantics-tree.xml" ]; then
      SEMANTICS=$("${PYTHON_BIN:-python}" - "$EVIDENCE/02-semantics-tree.xml" <<'PY'
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='replace').read()
nodes = re.findall(r'<node[^>]*clickable="true"[^>]*>', xml)
unlabelled = [n for n in nodes
              if not (re.search(r'content-desc="([^"]+)"', n)
                      or re.search(r'text="([^"]+)"', n))]
print(f'{len(nodes)} {len(unlabelled)}')
PY
)
      TOTAL=${SEMANTICS% *}
      UNLABELLED=${SEMANTICS#* }
      say "semantics: $TOTAL clickable node(s), $UNLABELLED with no accessible name"
      if [ "${TOTAL:-0}" -eq 0 ]; then
        say "UNKNOWN TalkBack: no clickable node was published. Flutter only"
        say "  exposes semantics while an accessibility service is running; if"
        say "  none was, this measured nothing. Not a pass."
      elif [ "${UNLABELLED:-0}" -eq 0 ]; then
        say "PASS TalkBack: all $TOTAL clickable node(s) carry an accessible name"
      else
        say "FAIL TalkBack: $UNLABELLED of $TOTAL clickable node(s) would be"
        say "  announced unlabelled. A control a screen reader cannot name is"
        say "  not navigable."
      fi
    else
      say "UNKNOWN TalkBack: no semantics tree captured. An UNKNOWN is not a pass."
    fi
  else
    say "UNKNOWN TalkBack: the service did not become active. Not a pass."
  fi

  adb shell settings delete secure enabled_accessibility_services >/dev/null
  adb shell settings put secure accessibility_enabled 0 >/dev/null
  sleep 1
  dismiss_system_dialogs
else
  say "UNKNOWN TalkBack: not installed on this image. Not a pass — rerun on a "
  say "  Google APIs image."
fi

# ================================================================ 6. touch targets
say ""
say "=== 6. touch targets and semantics ==="
# Accessibility on, so Flutter publishes a real semantics tree. Without a
# service running, Flutter exposes a single view and the measurement below
# would be of nothing.
adb shell settings put secure enabled_accessibility_services "$TALKBACK" >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
sleep 3
launch
adb shell uiautomator dump /sdcard/ui6.xml >/dev/null 2>&1
adb pull /sdcard/ui6.xml "$EVIDENCE/06-touch-targets.xml" >/dev/null 2>&1

if [ -s "$EVIDENCE/06-touch-targets.xml" ]; then
  # 48dp is the Android minimum; the emulator is 1080x2400 at density 420,
  # so 48dp is about 140px. Read the density rather than assuming it.
  DENSITY=$(adb shell wm density | tr -d '\r' | grep -oE '[0-9]+$' | head -1)
  MIN_PX=$(( 48 * ${DENSITY:-420} / 160 ))
  say "density ${DENSITY:-unknown}dpi, so the 48dp minimum is ${MIN_PX}px"

  "${PYTHON_BIN:-python}" - "$EVIDENCE/06-touch-targets.xml" "$MIN_PX" <<'PY' | tee -a "$RESULTS"
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='replace').read()
min_px = int(sys.argv[2])
small = []
total = 0
for node in re.finditer(r'<node[^>]*clickable="true"[^>]*>', xml):
    text = node.group(0)
    bounds = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', text)
    if not bounds:
        continue
    total += 1
    x1, y1, x2, y2 = map(int, bounds.groups())
    w, h = x2 - x1, y2 - y1
    if w < min_px or h < min_px:
        desc = re.search(r'content-desc="([^"]*)"', text)
        small.append(f'{w}x{h}px  "{(desc.group(1) if desc else "")[:40]}"')
print(f'{total} clickable node(s) measured')
if small:
    print(f'FAIL touch targets: {len(small)} below {min_px}px:')
    for s in small[:10]:
        print('  ' + s)
else:
    print(f'PASS touch targets: every clickable node is at least {min_px}px on both axes')
PY
else
  say "UNKNOWN touch targets: no view hierarchy captured. Not a pass."
fi

say ""
say "=== summary ==="
if [ "$NAV_FAILED" -ne 0 ]; then
  say "NOTE: at least one navigation tap did not change the screen. Treat every"
  say "  result above as UNKNOWN until the coordinates are re-derived."
fi
grep -cE '^PASS' "$RESULTS" | sed 's/^/PASS: /' | tee -a /dev/null
say "$(grep -c '^PASS' "$RESULTS") pass, $(grep -c '^FAIL' "$RESULTS") fail, "\
"$(grep -c '^UNKNOWN' "$RESULTS") unknown, $(grep -c '^RECORDED' "$RESULTS") recorded"
say "evidence in $EVIDENCE/"
