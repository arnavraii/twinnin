# M6 — Visual-Fidelity Checkpoint

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | **AWAITING REVIEW — work stopped here as directed** | 2026-10-31 | Product owner / Design |

The M5/M6 transition decision directed that M6 **not** be built invisibly and shown at the
end: once the Flutter foundation and the first representative approved screens run, stop and
present visual evidence. This is that stop. **It is an implementation-fidelity review, not a
new design milestone, and it does not reopen M1–M4.**

The rendered screens are in `Implementation/app/test/goldens/` — 24 PNGs, every screen in
**both modes**, three in **fr-CA**, one at **200% text**.

---

## 1. What was built

### 1.1 Foundation

| Required by the authorization | Where it lives | Note |
|---|---|---|
| Flutter project structure | `Implementation/app/` | One codebase. Platform targets: android, ios, web, windows |
| Environment / configuration | `lib/config/environment.dart` | `--dart-define` only; **defaults to offline**. Throws on a production-looking host or a service-role key |
| Routing / navigation | `lib/app/router.dart` | **State-driven, not stack-driven** — see §3.2 |
| Approved design tokens | `lib/design/tokens/` | colour · space · typography · shape · motion, and `depth.dart` |
| Typography | `lib/design/tokens/typography.dart` | Fraunces + Instrument Sans, both **variable**, both SIL OFL, licences shipped beside them |
| Nocturne Class A/B/C surfaces | `lib/design/surface.dart` | Rule 1 enforced by the resolver, not by convention |
| Localization infrastructure | `lib/l10n/`, `l10n.yaml` | gen-l10n, `L10n` class |
| en-CA / en-US / fr-CA | 5 `.arb` files | fr-CA is a **real translation**, not a string swap |
| Accessibility foundations | `components/text.dart`, `Semantics` on every control | Dynamic Type to 200%, display step-down, caption floor |
| Reduced motion | `tokens/motion.dart` → `MotionPolicy` | One place decides what reduced motion *means* |
| API / domain client boundary | `lib/domain/client.dart` | Interface + fixtures. **No HTTP client written yet** — see §4 |
| Auth / session integration | `lib/app/session.dart` | Holds the server's answer; derives nothing |
| Error / loading / offline framework | `lib/domain/result.dart` | `Result` and `Async` are sealed, so a screen **cannot compile** without the failure branch |
| Analytics / observability | `lib/observability/analytics.dart` | The logging rule, client side. Throws in debug |
| Test structure | `test/` | 24 goldens + 21 behavioural tests |

### 1.2 Screens

Nine surfaces, all in the identity / profile / eligibility entry path.

| Screen | M1 id | Class | Mode shown |
|---|---|---|---|
| Welcome | ON-02 | C Workshop | both |
| Date of birth | ON-08 / ON-13 **repurposed** | C | both + **fr-CA** |
| Account contact | ON-05 **promoted** | C | both |
| Verification code | ON-06 | C | both |
| Evaluating (silent check) | — | C | both |
| Under 18 | ON-09, **severity 3** | C | both |
| Additional verification required | **new**, severity 2 | C | both |
| Verification status — five concepts | AC-level | C | both + **fr-CA** |
| Root shell — four tabs | D-UX-01 | B / C per tab | both + **fr-CA** |

---

## 2. Fidelity to the frozen baselines

### 2.1 The two hard rules, enforced rather than reviewed

M3 §3 says both rules are "checkable in review without a judgement call". They are now also
checkable at runtime, which is strictly better than a reviewer remembering.

**Rule 1 — `ground.0` belongs to Class A.** `Surface.ground` is a switch on the surface
class; a Gallery or Workshop screen has **no reachable expression** that returns the theatre
floor. Three tests assert it across every class × mode combination, including the navigation
chrome that D-M3-08 explicitly refused an exception to.

**Rule 2 — one accent-filled element per screen.** `PillAccentScope` counts the ember fills
mounted beneath it and reports a violation after the frame. A screen with two fills has no
primary action, and now says so in the console.

### 2.2 Generic Flutter avoided, specifically

| Forbidden | What was built instead |
|---|---|
| Material `Card` | Nothing. `cardTheme` is neutralised in the theme so one cannot appear by accident |
| Bordered containers | Hairlines only where a **real edge** exists: between ruled list items, beneath an editable, atop the tab bar |
| Repetitive rounded rectangles | Three shape roles. `radius.object` appears **nowhere** at the checkpoint — none of these nine screens holds a qualifying physical object |
| Default Material components | No `ElevatedButton`, `TextField`, `BottomNavigationBar`, `SegmentedButton`, `Divider` or `ListTile`. The method selector is two pills, the tab bar is a `Row`, the inputs are `EditableText` on a lit plane |
| Generic form layouts | No floating labels, no Material underline animation. Small uppercase label above, lit plane below |
| Material ink splash | Removed. Press is `motion.instant`, scale 0.975, light lift, haptic |

The one Material widget in the tree is `Material(type: MaterialType.transparency)` at the
screen root. It contributes no ground, no elevation and no shape; without it Flutter renders
every string with its yellow "text outside a Material" error decoration. It is
infrastructure, not a component.

### 2.3 CR-027 in the client

- The DOB screen mentions **no scan, no camera, no face**. Camera permission and biometric
  consent are absent from the standard path entirely.
- The status screen has **no `verified` badge**. Photo and identity verification render as
  **"Not offered yet"** with "It isn't something you're missing" — never as a negative.
- Age eligibility carries the line *"This is what lets you see and be seen. It doesn't say
  who you are."* — rule 64 stated where the user reads it.
- The platform age signal is **never rendered**, never stored on the device, and the client
  has **no field with which to claim it is trusted**.
- The severity-2 interstitial states that interaction is paused and what completes it, and
  **does not state why** — disclosing a report would identify the reporter.

---

## 3. Decisions taken in implementation

These are implementation decisions, not design changes. Each is reversible.

### 3.1 The welcome screen's actions are pinned, not scrolled

The first draft overflowed by 169px at the 390 × 844 base. The actions now sit in the bottom
action area, which already reserves `space.14` plus the inset. The alternative — letting the
primary action scroll — would push "Get started" off a short screen.

### 3.2 Onboarding is state-driven, not stack-driven

The screen shown is a function of the server's answer, not a navigation stack. There is no
`Navigator.push` into eligibility, because a pushed route can be popped, and "back out of the
gate" is not a transition the state machine has. That mirrors the server:
`app.age_eligibility_transitions` has no `ineligible -> eligible` edge, and the client should
not be able to express one either — not even as a back gesture.

### 3.3 The date of birth is three fields, not a picker

A picker makes a user scroll back thirty years and is a wheel-and-pointer affordance. Three
numeric fields under one small label, tabular figures so the digits do not jitter.

### 3.4 Photography is an honest placeholder

Production photography is not an M6 deliverable and inventing brand imagery would be a frozen
baseline change without a CR. `PlaceholderMedia` paints the **approved warm grade** (+4
warmth, −6 saturation, lifted blacks to `#17141A`) as an abstract field and **labels itself**.
A convincing fake is how unbuilt work gets signed off.

---

## 4. What is deliberately absent

| Not built | Why |
|---|---|
| **Discovery and matching** | M6's own surfaces. The next stretch, after this review |
| The five game renderers | **M7 remains prohibited** |
| `HttpDomainClient` | Nothing at the checkpoint makes a backend call. An unused HTTP path holding a key is a liability, not progress. It throws a named `UnimplementedError` rather than existing half-wired |
| The native platform age-signal calls | Both APIs are gated behind platform review and store configuration (M11/M12). A half-configured call returns `unavailable` **from a bug**, and that is indistinguishable downstream from the platform declining — so the boundary reports `unavailable` honestly and the native call has exactly one place to land |
| Step-up / additional-verification flow | The interstitial exists; the flow behind it does not. No vendor selected, no biometric processing enabled |
| An analytics provider | Selecting one adds a subprocessor, which is a C17 register entry **before** it is a dependency |

---

## 5. Verification

```
flutter analyze          No issues found
flutter test             21 behavioural tests passed
flutter test (goldens)   24 screens rendered, 0 failures
flutter build web        built
```

Backend is untouched by this work: 18 migrations, 77 assertion groups, 6 functions, all as
recorded in `M5/M5-Hosted-Verification-Record.md`.

**Platform status on this machine**

| Target | State |
|---|---|
| **Chrome / web** | **Works now.** `flutter run -d chrome` |
| **Windows desktop** | Needs the Visual Studio "Desktop development with C++" workload. A product-owner action |
| **Android** | SDK 36 present; **licences not accepted** — `flutter doctor --android-licenses` |
| **iOS** | Platform target created and the code is iOS-compatible. Compilation needs macOS/Xcode |

---

## 6. Raised for the product owner

### 6.1 CR-029 — two frozen baselines disagree on the severity-3 ground

`M2-Surface-Language.md` §5 gives severity 3 `ground.0`; M3 rule 1 / D-M3-08 withdrew
`ground.0` from Class C with no exception. **M3 governs** — it is later and decided this exact
point — so severity 3 was built on the deepest permitted ground, recovering its gravity from a
heavy vignette, a filled glyph and no dismiss route. Recorded as CR-029. **Reverse it and
raise a fresh CR if the M2 reading was meant to survive D-M3-08.**

### 6.2 The onboarding tap and screen count must be re-measured

CR-027 UX amendment §5 obligation 1. The approved baseline is **33 taps / 28 screens**, and
CR-027 removed three screens from the standard path. **Rule 19 forbids treating structural
validity as acceptance, and the same discipline applies to an improvement** — so the new count
is to be measured against the M0 §6.3 guardrails, not estimated. The flow now runs end to end,
so it can be.

### 6.3 Two things that need you, not me

- **The Supabase DPA response.** Still the one open M5 criterion. Not engineering.
- **Android licences and the VS C++ workload**, if you want to review on more than Chrome.

---

## 7. Status

**Stopped for review as directed.** Discovery and matching — M6's own surfaces — begin on your
approval of this checkpoint.
