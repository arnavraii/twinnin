# M3 — Bilingual Review & Platform Variants

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — frozen with M3** | 2026-10-15 | Design / Engineering |

Two M3 obligations: **French variants reviewed as designs** (M0 §8.4) and **iOS/Android variants
only where platform behaviour differs** (Milestones M3). Boards `F1-ConsentFR` and
`F2-PreferencesFR`.

---

## 1. The fr-CA review — what it actually found

Two screens were redrawn in fr-CA and reviewed as designs, not spot-checked as string swaps. The
copy is Claude-drafted working French; **it has not been through the professional Québécois
reviewer** approved under M0 D-f, so the terminology is provisional. The **layout findings are
real regardless of final wording**, because they come from character counts.

### 1.1 Measured expansion on real strings

| English | fr-CA | Change |
|---|---|---|
| "I agree to the face scan" | "J'accepte le balayage du visage" | 23 → 32 chars, **+39%** |
| "I don't agree — use another way" | "Je refuse — utiliser une autre méthode" | 31 → 38, +23% |
| "Non-binary people" | "Des personnes non binaires" | 17 → 26, **+53%** |
| "Maximum distance" | "Distance maximale" | 16 → 17, +6% |
| "Friends first" | "D'abord des amis" | 13 → 16, +23% |
| "Continue" | "Continuer" | 8 → 9, +13% |
| "KEPT FOR" (label) | "DURÉE DE CONSERVATION" | 8 → 21, **+163%** |
| "PURPOSE" (label) | "RAISON D'ÊTRE" | 7 → 13, +86% |

**The 15–25% planning figure is right for body copy and badly wrong for short strings.** The
worst case measured is +163%, on a four-character-wide uppercase table label.

### 1.2 Four changes the review forced

**1. Consent action buttons lose their pill radius.**
"J'accepte le balayage du visage" does not fit one line at 390 pt. The buttons wrap to two lines,
and a `height/2` pill on a two-line button produces a lozenge that reads as a mistake. Both
consent buttons therefore use **`radius: 26px`** — half of the single-line height — so a one-line
English button still looks like a pill and a two-line French one looks deliberate.

> **This is a token change, not a per-screen fix.** Recorded as **D-M3-13**: a pill whose content
> may wrap uses `radius: 26` rather than `height/2`. Applies to any full-width action that can
> hold a sentence.

**2. The consent label column widens from 76 pt to 88 pt, and labels wrap to two lines.**
"DURÉE DE CONSERVATION" cannot sit on one line in any sane column width. The label column now
wraps with `line-height: 1.3`, and the English labels wrap too rather than having two layouts.

**3. "Des personnes non binaires" needs a wrapping chip.**
At +53% this chip exceeds one line in the flow. It wraps with `line-height: 1.25` and the check
glyph is `flex-shrink: 0` so it never collapses. **The chip is not truncated** — AP-21, and for a
gender-identity label truncation would be worse than a layout compromise.

**4. Headline sizes step down one notch.**
"Avant d'utiliser votre caméra" at `display.l` 34 px runs to three lines and pushes the table off
screen. fr-CA uses 29 px here, and "Qui vous voulez rencontrer" uses 30 px against the English 32.
This is the adaptive typography approved in D-UX-03, applied to display rather than only to tab
labels.

### 1.3 What held without change

Body copy, the ruled-row pattern, the slider rows, the progress pips, the spacing scale and the
button heights all absorbed French with no adjustment. The vertical-rhythm-absorbs-expansion rule
from M2 did its job — the screens got taller, not broken.

### 1.4 Outstanding

| # | Item | Owner |
|---|---|---|
| 1 | Professional Québécois review of all copy on these two boards | Translation vendor (M0 D-f) |
| 2 | The remaining 15 boards in fr-CA | M3 production, after direction approval |
| 3 | fr-CA labels for all 84 interest tags, including the 4 chip-width risks | Translation vendor |
| 4 | Legally-reviewed French for the consent text specifically — a consent invalid in French is not a consent | Legal + translation (M0 §8.5) |
| 5 | **fr-CA for the new chemistry states** — "A strong start", "Strong", "Some signal", "Not enough yet", "Nothing on this yet". Qualitative band names carry meaning, so these need the reviewer, not a literal translation | Translation vendor |
| 6 | **fr-CA for the new chat context line and contextual actions** — "You connected after…", "Play again", "Plan a date". "Play again" is a short string, so expect the worst-case expansion | Translation vendor |

Item 4 is the one that is not merely a quality matter.

---

## 2. Platform variants

The principle from M2 §5: **the brand owns what things look and feel like; the platform owns how
you move through them.** A difference is permitted only where the platform convention is about
movement, input or system integration.

### 2.1 Where the M3 screens differ by platform

| Screen area | iOS | Android | Why it differs |
|---|---|---|---|
| Onboarding back | Leading chevron **and** edge-swipe | System/predictive back; **no in-app chevron** on a root-stack screen | Movement convention. Drawing both would double-up on Android |
| Screen transitions | Horizontal push | Shared-axis horizontal | Movement — **our 320 ms and our easing**, not Material defaults |
| Header on scroll | Large title collapsing to `type.title` | Collapsing toolbar, same two states | Convention, same end states |
| Permission primers (PB-15/16) | Primer → system alert; usage-description strings | Primer → runtime request; must handle "don't ask again" | System integration. Android needs a third state iOS does not have |
| Photo picker (C5) | PHPicker sheet | Photo Picker | System integration |
| Add to calendar (C8) | Event edit sheet | Intent chooser | System integration |
| Directions (C8) | Maps / third-party sheet | Intent chooser | System integration |
| Share with a friend (C8) | Share sheet | Share sheet | Both native; identical placement |
| Blur on translucent surfaces | Native blur | Native where available, else `ground.3` at 94% | Capability. **Layout never changes** |
| Haptics | `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` | `VibrationEffect` predefined | API mapping |
| Safe areas | Notch / Dynamic Island / home indicator | Display cutouts / gesture-nav inset | Hardware |
| Dynamic Type | Native | `sp` + font-scale listener | Platform mechanism |

### 2.2 Where they must not differ

Colour, type, spacing, shape, elevation, motion timing and easing, iconography, photography
treatment, scrims, copy, the five game renderers, and the luminance classes. **Nothing in the 17
boards changes between platforms except the items in §2.1.**

### 2.3 Why no separate iOS and Android boards were drawn

Drawing both platforms for every screen would produce 34 boards whose differences are a back
chevron and a sheet style — and it would invite exactly the drift D-M2-28 prohibits. The
differences are enumerated above and are implementation-level. **One board per screen, plus this
table, is the correct artefact.**

The one case worth drawing separately later is the **Android permanent-permission-denial state**,
because it is a state iOS does not have. Logged for M3 production.

---

## 3. Accessibility spot-check on the drawn screens

| Check | Result |
|---|---|
| Body text ≥ 4.5 : 1 | **Pass.** Daylight `#141317` on `#FBF9F6` = 15.1 : 1; dark `#F7F4F0` on `#141317` = 17.4 : 1 |
| Secondary text | `#4A453F` on `#FBF9F6` = 8.1 : 1; `#B3ACA4` on `#141317` = 7.8 : 1. Pass |
| Caption ink | `#6E675E` on `#FBF9F6` = 4.9 : 1; `#8A837B` on `#141317` = 4.6 : 1. Pass at the floor |
| Accent fills | Daylight `#A8431F` with `#FBF9F6` label = 5.4 : 1. Dark `#E2603A` with `#141317` label = 4.7 : 1. Pass |
| Accent as text | Not used for small text anywhere in the set — the D-M2-25 constraint held |
| Touch targets | All actions ≥ 44 pt; icon-only buttons 36–52 pt with the target at 44+ |
| Real controls | Every action is a `<button>`; inputs have `<label>`; icon-only buttons have `aria-label`; decorative SVG is `aria-hidden` |
| Non-colour-only | Selected chips carry a check glyph; votes differ by fill **and** outline; booking state carries text; mismatch uses position and words, never colour |
| `lang` attribute | `fr-CA` on both French boards, so screen readers switch voice |

**One honest gap:** these are static boards, so Dynamic Type at 200% and Reduce Motion are
specified but not demonstrated. Both need a built surface, which is M5 onward. Recorded as an M3
production obligation rather than claimed as verified.

---

## 4. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M3-13 | **Wrapping actions use `radius: 26` rather than `height/2`** | **Yes.** A two-line pill is a lozenge; this is a token change found by the French pass, not a per-screen patch |
| D-M3-14 | Adaptive display type for fr-CA — one step down where a headline would run to three lines | Yes. Extends D-UX-03 from tab labels to display |
| D-M3-15 | One board per screen plus the platform difference table, rather than iOS/Android pairs | Yes — pairs invite the drift D-M2-28 prohibits |
| D-M3-16 | Draw the Android permanent-denial permission state separately in M3 production | Yes — it is a state iOS does not have |

---

## 5. Status

M3 deliverable 3 of 4. No M4 work, no Flutter or application scaffolding, no application code, no
infrastructure, no production vendor implementation.
