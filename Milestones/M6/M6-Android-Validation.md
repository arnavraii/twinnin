# M6 — Android Device Validation

| Version | Status | Date | Device |
|---|---|---|---|
| 1.0 | **6 PASS · 1 FAIL · 1 RECORDED** | 2026-10-31 | `sdk_gphone64_x86_64`, Android 16, 1080×2400 @ 420 dpi |

Raw evidence: `android-validation/` (screenshots, dumpsys output, semantics trees,
`results.txt`). Re-runnable: `Implementation/tests/android/validate.sh`.

> **One check FAILS and is not being closed.** Every control is 44.2 dp tall against
> Android's 48 dp minimum. That is an approved design token, so it is **CR-031**, not a
> change I may make.

---

## 1. Results

| # | Check | Result |
|---|---|---|
| 1 | Keyboard with a conventional IME | **PASS** |
| 1b | Insets — content reachable under the IME | **PASS** (after a fix; see §2) |
| 2 | TalkBack walkthrough | **PASS** — 2 of 2 clickable nodes carry an accessible name |
| 3 | Reduced motion / animation scale | **RECORDED** — see §3 |
| 4 | System back regression | **PASS**, both halves |
| 5 | 200% text scale regression | **PASS** — no overflow logged |
| 6 | Touch targets | **FAIL** — 44.2 dp against a 48 dp minimum → **CR-031** |

## 2. The defect this validation found, and fixed

**The keyboard inset was never applied, so content under the IME was unreachable by any
gesture.**

The screen scaffold has no `Scaffold`, so nothing resized the layout when the IME
appeared. On ON-08 the primary action is the **last item in a `ListView`**, not a pinned
bottom action. With the viewport still claiming the full screen height, the list had
nothing to scroll — so `Continue` sat under a docked keyboard and could not be reached by
scrolling, by tapping, or at all. The only way out was to dismiss a keyboard nothing had
told you to dismiss.

**Why nothing caught it.** A golden has no keyboard. The widget tests never raised one.
The first device attempt was inconclusive for a different reason — the emulator presented
Gboard in **floating** mode, which overlays nothing and exercises no insets; clearing
Gboard's state restored a conventional docked keyboard and the defect appeared
immediately.

**The fix** insets the whole screen body by `MediaQuery.viewInsets.bottom`, rather than
padding the bottom action. That is the right level: a scroll view whose viewport is honest
about its height becomes scrollable by itself, and every screen is fixed at once rather
than the one that happened to be tested. `SafeArea` consumes `padding`, which the
framework already reduces by the insets, so the two do not double up.

**Verified on the device**: before the fix an identical swipe moved nothing; after it, the
same swipe reaches `Continue` and its helper caption (`01c` → `01d`). Covered by two
regression tests in `test/device_regressions_test.dart` — one asserting the action clears
the inset, one asserting the **viewport** shrinks and the list becomes scrollable, which
is the property that actually makes the last item reachable.

## 3. Reduced motion — RECORDED, not passed

All three animation scales were set to 0 and the flow re-walked (`03a`, `03b`). The app
runs correctly and nothing animates.

It is **recorded rather than passed** because rule 37 asks for more than the absence of
motion: *where full motion can be evocative, reduced motion must be literal — state the
answers and the resulting state in words rather than describing the animation.* The
screens exercised here carry no motion that was doing that job, so there is nothing yet
for the rule to bite on. **The real test of rule 37 is the game reveal and the chemistry
score, which are M7.** Passing it now on screens that never animated would be claiming a
check that has not happened.

## 4. Touch targets — the failure

| Control | Rendered | Required | Shortfall |
|---|---|---|---|
| `Get started` | 856 × **116 px** = 326 × **44.2 dp** | 48 dp | 3.8 dp |
| `I already have an account` | 856 × **116 px** | 48 dp | 3.8 dp |

`Layout.touchTarget` is 44.0, from `M2-Design-Tokens.md` §9 and
`M3-Bilingual-And-Platform.md` §6. **44 pt is the iOS figure** and is correct on iOS.
Android's minimum is 48 dp, and both are shipping products (rule 72), so a minimum that
satisfies one and fails the other is not a minimum.

Invisible to everything before the device run: a golden renders at 390 pt logical, where
44 is simply 44, and nothing converted dp at a real density. **CR-031** proposes 48, which
satisfies both, and proposes the regression test that would have caught it.

## 5. What was NOT validated

- **A physical device.** Everything here is an emulator. Touch accuracy, real IME
  behaviour across vendors, and actual motion smoothness are not established.
- **iOS.** No Mac, so nothing has been compiled or run there (rule 72: it stays
  platform-compatible, which is a code property, not a tested one).
- **Rule 37 proper**, per §3.
- **Landscape, tablet and foldable geometries.** The validation refuses to run on any
  geometry other than 1080×2400, because the tap coordinates were derived from a
  screenshot of that device. The navigation guard (§6) means a wrong coordinate now fails
  loudly rather than silently, so running elsewhere is safe — it is simply not yet done.

## 6. A note on the method

Five defects in **this script** were found and fixed before its results were trusted. They
are listed because a harness that reports PASS is evidence, and evidence from a broken
harness is worse than none.

The first version of this script **tapped 117 px above the primary action**. Every check
downstream therefore ran against the welcome screen while reporting results, and two of
them reported PASS. A validation that validates nothing is worse than no validation,
because it produces evidence.

Fixed by deriving the coordinates from a screenshot and refusing to run on a device whose
geometry differs — and, more usefully, by making every navigation tap **prove it did
something**. `tap_expect_change` hashes the screen before and after; a tap that changes
nothing is now a hard failure that stops the run, because that is precisely the failure
that produced two false passes.

**2 — System back measured process liveness.** Android keeps a backgrounded app's process
alive, so `pidof` answers a different question from the one being asked and would have
reported a pass whether back worked or not. It now measures **foreground focus**.

**3 — Leftover state from a previous run produced a false FAIL.** Enabling TalkBack makes
Android ask the Accessibility Suite for notification permission, and that dialog appeared
during a **later** run, stealing the foreground during the system-back check. The check
was right — the app was not in the foreground — for a reason that had nothing to do with
back. A hand-run of the same sequence passed, which is what exposed it.

Fixed by making the starting state deterministic rather than the check forgiving: the
device is reset before anything is measured, system dialogs are dismissed before each
launch, and a launch that still finds a foreign window holding focus **aborts as UNKNOWN**
instead of measuring that window. The failure message now also names the window that took
focus, because "the app left the foreground" and "a dialog appeared" are different
findings.

**4 — The semantics count used `grep -c`, which counts matching LINES.** A uiautomator
dump is one very long line, so a screen with two controls was reported as one. The
"unlabelled" count had a second bug on top of it: it searched the span *after*
`clickable="true"`, and `content-desc` appears before it, so a genuinely unlabelled control
would not have been detected either. Both replaced by a real parse. The screen now
correctly reports **2 of 2 clickable nodes named**.

**5 — `settings put secure <key> ''` does not clear a setting.** It passes an empty
argument, prints `Bad arguments`, and leaves the value in place — so the script was
printing an error on every run while failing to disable the accessibility service it
thought it had disabled. `settings delete` is the call that works.
