# M6 — Exit Report

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | **AWAITING THE M6 APPROVAL GATE** | 2026-10-31 | Product owner |

M6 is **Discovery + Matching**, confirmed against the authoritative tracker before any
work began, as directed. Exit gate: **two-user match E2E passes.**

Work is stopped at the M6 approval gate. **M7 has not begun.**

---

## 1. Implemented screens and features

### 1.1 Backend — migrations 0019–0021

| Migration | What it adds |
|---|---|
| `0019_discovery` | `policy.release_state_capabilities` · `app.discovery_decisions` · `app.pair_discoverable()` (M0 9.2) · `app.discovery_feed()` · `app.within_distance()` · **`hide_distance` (D-M5-10)** |
| `0020_matching` | `app.matches` · `app.record_discovery_decision()` · `app.list_matches()` |
| `0021_discovery_observability` | `app.metric_daily` + `app.record_metric()` (M0 6.1) · `app.location_resolution_validations` + `app.validate_location_resolution()` (**D-M5-07 / rule 51**) |

**Four endpoints:** `discovery-feed` · `discovery-decide` · `matches-list` ·
`preferences-update`. All four registered in `config.toml` and pinned to `ca-central-1`.

### 1.2 Client — six new surfaces

| Screen | M1 id | Class |
|---|---|---|
| Discover — the full-bleed window | DS-01 | B Gallery |
| Discover empty | DS-06 | B |
| The match moment | — | B |
| Connections, **matched-not-connected** | CN-01 / CN-03 | B |
| Preferences, **with the hide-distance control** | PB-09 | C Workshop |
| Back navigation on every screen that has a route back | — | — |

### 1.3 The four M6 obligations from the tracker

| Obligation | Status |
|---|---|
| Discovery + Matching, **two-user match E2E** | **MET** — suite `130` §6 |
| **D-M5-10** "hide my distance entirely" | **MET** — decided and implemented, §4 |
| **M0 9.2** cross-border eligibility + per-pair ceiling intersection | **MET** — `pair_discoverable()`; stricter-of-two asserted both ways |
| **M0 6.1** jurisdiction- and locale-segmented analytics | **MET** — `app.metric_daily` |
| **D-M5-07** location privacy/utility **validated before M6 exit** (rule 51) | **MET as a mechanism; the measurement itself FAILS on the current data — see §8** |

---

## 2. Android evidence

`Milestones/M6/android-evidence/` — captured on **Android 16 (API 36), 1080×2400 @ 420dpi**.

| Check | Result |
|---|---|
| Android SDK licences | Accepted |
| Debug APK builds | **Yes** — after a wrapper fix, §9.1 |
| Installs and runs on device | **Yes** |
| **System back behaviour** | **Defect found and fixed — §9.2.** Verified on device |
| Keyboard input | **Verified** — numeric filtering, ember cursor, tabular figures |
| Keyboard **insets/resize** | **PARTIAL.** The emulator presented a *floating* IME because a hard keyboard is attached, so the docked-IME resize path was not exercised. **Not claimed as passed** |
| Safe areas | **Verified** — status bar over `scrim.top` on media, gesture bar respected |
| Touch targets | **Verified** — 44pt minimum enforced by `Layout.touchTarget` |
| Text scaling to 200% | **Two defects found and fixed — §9.3, §9.4.** Re-verified |
| Light / dark appearance | **Verified** — Workshop dark is `ground.1`, never `ground.0` |
| Reduced motion | Implemented via `MotionPolicy`; **not exercised on device** — the emulator exposes no reduced-motion toggle. Covered by unit behaviour only |
| Lifecycle background/resume | **Verified** — home, then resume, renders correctly |
| Permission flows | **None requested.** Asserted by the measurement test, not by inspection |
| Accessibility semantics | Every control carries `Semantics` with a localised label; `button`, `selected` and `toggled` set. **Not exercised with TalkBack** |

**Windows desktop was not built**, as directed. The Visual Studio C++ workload was not
installed.

---

## 3. Revised onboarding measurements

**Measured by driving the real widget tree** (`test/onboarding_measurement_test.dart`),
written to `build/onboarding-measurement.txt`. Not estimated from removed screens.

> **The 33 taps / 28 screens figure is the historical pre-CR-027 baseline and is not
> overwritten.**

| | **Path A** — signal available and sufficient | **Path B** — signal unavailable or insufficient |
|---|---|---|
| Navigational screens | **5** | **5** |
| Taps | **4** | **4** |
| Required typing interactions | **5** | **5** |
| OS permission interactions | **0** | **0** |
| External waits | **3** | **3** |
| Blocking states | **0** | **0** |
| Backtracks | **0** | **0** |
| Dead ends | **0** | **0** |

Sequence, both paths:
`ON-02 Welcome → ON-08 Date of birth → ON-05 Account contact → ON-06 Verification code →
Discover`

### 3.1 The finding: A and B are the same walk

Under CR-027 the platform age signal is a **silent server input**. An
available-and-sufficient signal **adds no step**, and an unavailable one is **explicitly
not a negative signal** (rule 66). So the "happy path" and the "fallback path" are
identical in length — which is a property of the approved design, not a measurement error.

The paths diverge only where a **trusted, available signal contradicts the declared age**,
and that is a **hard block to ON-09** — terminal, not longer:

| Path A-blocked | |
|---|---|
| Navigational screens | 3 |
| Taps | 2 |
| Blocking states | 1 |
| **Dead ends** | **1 — by design** (M0 §4.1: no retry loop, no waitlist) |

The dead end is counted rather than hidden, because an undeclared dead end and a designed
one look identical in a summary.

### 3.2 The comparison that cannot yet be drawn

**These figures are not comparable to the 33/28 baseline**, and must not be presented as a
28 → 5 reduction. The baseline counted the whole route to first candidate including the
**profile builder** (PB-02 photos, PB-09 preferences, interests). The profile builder is
**not implemented** — PB-09 exists only as the discovery-preferences surface reached from
Discover, not as an onboarding step. A like-for-like re-measurement is possible once the
profile builder is built, and is carried forward as an obligation.

---

## 4. D-M5-10 — "hide my distance entirely", decided

Deferred to M6 at the M5 gate. **Decision: it suppresses the band shown to other viewers,
and does *not* remove the user from distance-filtered results.**

The reasoning, because the alternative is tempting: removing a user from distance filtering
would make the control cost reach, and a privacy control that costs reach is one people
switch off. The filter runs server-side on a band the viewer never receives, so hiding it
genuinely costs nothing — and the copy beside the control says so in both locales.

A hidden band and an unknown band both arrive at the client as `null` and render
identically. **The client is never told which**, because distinguishing them would turn the
privacy control into a visible signal. Asserted in `test/discovery_test.dart`.

---

## 5. Visual-fidelity results

**37 rendered screens** in `Implementation/app/test/goldens/` — every screen in both modes,
five in fr-CA, two at 200% text.

| Rule | How it holds |
|---|---|
| Rule 1 — `ground.0` is Class A only | Unreachable from Gallery/Workshop by construction. Three tests across every class × mode, chrome included (CR-029) |
| Rule 2 — one accent fill per screen | `PillAccentScope` counts fills and reports after the frame. **Widened during M6 — §9.5** |
| No generic Material components | No `Card`, `TextField`, `ListTile`, `BottomNavigationBar`, `SegmentedButton`, `Divider`, `Slider`. The only Material widget is a transparent one for text defaults |
| Three shape roles | Pills are now `StadiumBorder`, so `height / 2` is structural — **§9.6** |
| Discover is a window, not a card | Full-bleed, `radius 0`, identity on `scrim.text`, three floating `depth.3` actions |
| A pass carries no negative treatment | No red, no `state.danger`, no shake. Rule 24's reasoning applied to declining a person |
| CN-03 states the capability difference | 70% avatar **and** a Play pill in place of the preview — two signals, never opacity alone |

---

## 6. Accessibility results

| | |
|---|---|
| Dynamic Type to 200% | **Verified, after fixing a double-scaling bug — §9.3** |
| Display step-down beyond 150% | Verified: Fraunces → Instrument Sans title metrics |
| Caption floor (11.5pt) | Verified, in both directions |
| Touch targets | 44pt minimum |
| Semantics | `button`, `selected`, `toggled`, `enabled` + localised labels on every control |
| Colour is never the only signal | Tab selection (ink + label), toggle (position + fill), CN-03 (opacity + pill), severity (glyph fill + vignette + dismissal) |
| Reduced motion | `MotionPolicy` in one place; the match beat renders its settled frame rather than disappearing |
| fr-CA | Five screens rendered; 15–25% expansion absorbed; **no truncation anywhere** |

---

## 7. Automated-test results

```
BACKEND   21 migrations applied to a fresh database
          13 SQL suites, 111 assertion groups, 0 failures   (was 12 / 77)
          22 Deno unit tests, 0 failures
          deno lint clean on 16 files; deno check clean
          logging rule PASS · migration lint PASS

CLIENT    flutter analyze: No issues found
          75 tests, 0 failures   (was 45)
            - 37 rendered screens
            - 8 design-rule tests
            - 11 eligibility / five-concept tests
            - 9 discovery / matching tests
            - 5 back-navigation tests
            - 4 logging-rule tests
            - 4 onboarding measurement walks
          flutter build apk --debug: built
          flutter build web --release: built
```

---

## 8. API / backend integration results

**The client is still running on fixtures, and that is stated rather than implied.**
`HttpDomainClient` and the HTTP discovery client are not written; `domainClientFor()`
throws a named `UnimplementedError` rather than existing half-wired.

The server-side contract is nevertheless exercised end to end by suite `130` against a real
PostgreSQL 15, and the fixtures mirror its *observable behaviour* rather than
reimplementing its rules — where the two could disagree, the server is right, and the
fixture says so in a comment.

**The two-user match E2E — the M6 exit gate — passes** (suite `130` §6): a one-sided like
does not match; a mutual like creates exactly **one** row for the pair; both users see the
**same** match id; the match is in the append-only audit ledger in the same transaction;
re-deciding is idempotent; and a match reports `connected = false`, because a match grants
play, not chat.

### 8.1 D-M5-07 — the location validation FAILS on current data, and that is correct

`app.validate_location_resolution()` measures both halves:

* **Privacy** — the k-anonymity of the sparsest occupied cell.
* **Utility** — the number of distinct distance bands.

On the synthetic fixtures it **fails**: `min_cell_k = 1`, 3 singleton cells. A cell occupied
by one person is a location disclosure whatever band is served from it.

**This is the mechanism working, not a defect.** A run with no placed users is also recorded
as a failure, because "nothing measured" must never read as "passed" (rule 58).
**Rule 51 requires the active configuration to be validated before M6 exit, and on the
current data it is not validated.** It needs a run against a populated environment, which
is a dependency on data rather than on engineering.

---

## 9. Deviations, defects and CRs

### 9.1 The Gradle wrapper could not run from this project path

`gradlew.bat` assigned `APP_HOME` unquoted, and the project path contains an ampersand
(`D:\Narrate D & C`), so `cmd` split the command and no Android build was possible. Fixed
by quoting three `set` statements. **Not a CR** — a local toolchain fix with no
architectural effect. It does not arise on macOS, where the shell `gradlew` quotes
correctly.

### 9.2 System back exited the app from mid-onboarding — **found on device**

The flow is state-driven rather than stack-driven, so there was nothing for the platform to
pop: Android back closed the app from the date-of-birth screen while the on-screen control
went back a step. **Two different back behaviours is worse than one, whichever is right.**

Fixed with a `PopScope` that routes system back through `Session.goBack()`, so the gesture
and the control are the same action. `canPop` is true only where back is genuinely not a
route: `welcome` (leaves the app), `ineligible` (**ON-09 is terminal and severity 3 has no
dismiss**), `evaluating` (a request is in flight) and `complete` (a root tab). Five tests,
and re-verified on the device.

### 9.3 Every string was double-scaled — **found on device at 200%**

`DynamicType.resolve` applies the viewer's text scale itself, in order to implement the
display step-down and the caption floor. `Text` then applied the ambient scaler **again**,
so a 200% setting rendered at 400%. It looked plausible in a golden and was unmistakable on
a phone. Fixed by passing `TextScaler.noScaling` to `Text`, and a Welcome-at-200% golden was
added — the composition most sensitive to scaling had not been covered.

### 9.4 Two overflows at 200%

The working-mark row overflowed by 257px, and the placeholder label by 13px. The row is now
a `Wrap`; the placeholder label is pinned at `noScaling`, because it is a **review
annotation, not product copy**.

### 9.5 The accent-fill counter only watched one component

Preferences rendered an ember toggle **and** an ember Save button — two accent fills on one
screen, which rule 2 forbids. The counter had only ever watched `Pill`. It is now public, so
anything carrying an ember fill registers, and the toggle was changed to ink. **Caught by
reading the rendered screen, not by the test that was supposed to catch it** — which is why
the counter was widened rather than the toggle merely recoloured.

### 9.6 Pills rendered as rounded rectangles

`Pill` computed its radius from an assumed 44pt height, so a stretched pill became a 22pt
rounded rectangle — the shape M2 §4 forbids. Now a `StadiumBorder`, so `height / 2` is
structural.

### 9.7 CR-029 — resolved as directed

`ground.0` remains exclusive to Class A, with no severity-interstitial exception. Severity 3
recovers its weight through vignette, a filled glyph and no dismiss route. Recorded in
`CHANGE-REQUESTS.md` and reaffirmed in CLAUDE.md rule 21. **No new CR was needed for any
M6 work.**

---

## 10. Remaining external dependencies

| Dependency | Owner | Note |
|---|---|---|
| **The Supabase DPA written response** | Product owner | The one open M5 criterion. **Not complete, waived or N/A.** CR-028 continues to authorize M6 while M5 stays open solely for it |
| **L1 — non-biometric legal sufficiency** | Counsel | Mandatory **M11** jurisdiction-public-readiness requirement |
| D1 — biometric opinion | Counsel | Deferred unless biometric verification is proposed for activation |
| A populated environment for the D-M5-07 run | Product owner | §8.1 |
| Production photography | Design | Discover and Connections render honest placeholders |
| Apple Developer Program + a Mac | Product owner | iOS compilation and device testing |

---

## 11. M6 exit criteria

> **SUPERSEDED IN PART — read `M6-Exit-Delta.md` with this document.**
>
> The gate review of 2026-10-31 directed a second round of validation, and it changed
> three rows below. **Criterion 12** is no longer "the client runs on fixtures": the HTTP
> client is written and the full authoritative path is proven end to end, though **not
> against hosted DEV**. **Criterion 8 is REOPENED** by a measured touch-target failure
> (CR-031). **Criterion 6** remains open, now with evidence and a recommendation behind it
> (CR-030). The totals in this document are also superseded: the current figures are 22
> migrations, 14 SQL suites, 126 assertion groups, 86 client tests and 7 end-to-end tests.
>
> This document is **not edited** beyond this banner. It records what was reported at the
> time, which is what an exit report is for.

| # | Criterion | Result |
|---|---|---|
| 1 | **Two-user match E2E passes** (the tracker's gate) | **MET** — suite `130` §6 |
| 2 | Discovery implemented, eligibility-gated both ways | **MET** |
| 3 | M0 9.2 cross-border eligibility + stricter-of-two pair ceiling | **MET**, asserted symmetrically |
| 4 | M0 6.1 jurisdiction- and locale-segmented analytics | **MET** |
| 5 | D-M5-10 decided and implemented | **MET** |
| 6 | **D-M5-07 location resolution validated** (rule 51) | **NOT MET** — the mechanism is built and the measurement **fails** on current data. §8.1 |
| 7 | Error, empty and offline states on every delivered surface | **MET** — `Result`/`Async` are sealed, so a screen cannot compile without the failure branch |
| 8 | Accessibility on every delivered surface | **MET**, with TalkBack and device reduced-motion **not exercised** |
| 9 | fr-CA complete on every delivered surface | **MET** |
| 10 | Android runs and is validated | **MET**, with keyboard insets **partial** (§2) |
| 11 | Visual fidelity to M1–M3 | **MET** — 37 rendered screens |
| 12 | Backend integration from the client | **NOT MET** — the client runs on fixtures; no HTTP client is written. §8 |

**10 of 12 met. Two are open and neither is quietly closed:** the D-M5-07 validation needs
a populated environment, and the client is not yet wired to the backend.

**M7 has not begun.**

---

## 12. Status

**Stopped at the M6 approval gate**, as directed.
