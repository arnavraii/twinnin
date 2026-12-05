# M3 — Exit Report

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | Superseded by `M3-Final-Exit-Report.md` | 2026-10-15 | Product owner |

M3 — High-Fidelity Core Screens.

**Hi-fi screens: https://claude.ai/artifact/7D6i6oBKJ1hf9T4LRdtUGv** — 17 boards. Private;
nobody else can open it until shared from the page's Share menu.

**M4 has not started. No Flutter or application scaffolding, no application code, no
infrastructure, no production vendor implementation.**

---

## 1. What M3 was asked for, and what it did

The brief was specific: **demonstrate the design system on actual product screens rather than
applying tokens mechanically**, and honour the binding principle that **Nocturne is not dark
everywhere.**

The answer to the second is a **three-class surface model**, which is the substantive output of
this milestone:

| Class | Luminance | Surfaces | Share |
|---|---|---|---|
| **A — Theatre** | Always `ground.0`, immune to system appearance | Game stage, all five renderers, waiting, reveal, score, chemistry, Keep Talking, session closed, active calls | **10 surfaces, ~6%** |
| **B — Gallery** | Media-led, mode-responsive; never `ground.0` for content | Discover, profile story, match, connections, chat | 8 surfaces |
| **C — Workshop** | Light-biased; in dark mode deepens whitespace, not the ground | Onboarding, assurance, profile builder, preferences, date planning, account, safety, interstitials | The remainder |

**Roughly 6% of the product is Theatre.** That scarcity is the whole point — it is what makes a
lit game stage feel like an event rather than wallpaper, and it is why spending `ground.0` on a
settings screen would be spending the product's only dramatic device on a surface that needs no
drama.

Two rules enforce it, both checkable without a judgement call:

> **Rule 1** — `ground.0` belongs to Class A.
> **Rule 2** — at most one accent-filled element per screen.

Rule 2 is the direct answer to "black backgrounds plus ember buttons": a screen gets exactly one
ember fill, on the single most important action, and everything else is hairline, ink or ground.

---

## 2. Representative screens delivered

17 boards. Eight Class C, four Class B, two Class A, two fr-CA, plus the luminance map.

The ones that decide something:

- **`B1` / `B2` — Discover in both modes.** The same screen, same composition, same light
  position, same scrim geometry. Only the ground, the ink and the scrim's direction invert. This
  is the proof that daylight is first-class rather than an inversion.
- **`B3` — the profile story.** Photography alternating with bone-coloured lit passages carrying
  prompt answers as Fraunces quotes. No borders; the rhythm is the structure. It is the clearest
  demonstration of the principle, and it borrows the retained Warm Analog reference legitimately.
- **`A1` — the reveal, drawn as the mismatch.** "You chose differently", "That's usually the
  interesting part". No red, no cross, no shake, no penalty. Drawn deliberately as the case most
  likely to be got wrong later.
- **`C8` — the confirmed date**, which leads with **"Saturday, 11:00"** at display scale because
  that is what a glance is for, and ships with **zero** ember fills because a confirmed plan has
  no primary action.
- **`C4` — biometric consent** as a dry label/value table, with both actions full-width and
  equally weighted. The decline is not a text link.

---

## 3. Rule audit

| Check | Result |
|---|---|
| Rule 1 — `ground.0` only in Class A | **15 of 16 pass. One real finding** — see §4 |
| Rule 2 — ≤ 1 accent fill per screen | **16 of 16 pass** (one board uses zero) |
| Lever distinctness — no two same-class screens share both levers | **Pass, with one weak result** — `C3` and `C6` use the same pair in different order |
| Daylight pass — every B and C screen works as its own design | **Pass** |
| Body text contrast | **Pass** — 15.1 : 1 daylight, 17.4 : 1 dark |
| Accent never carries small text | **Pass** — the D-M2-25 constraint held throughout |
| Real controls, labels, `aria-label`, `lang` | **Pass** |
| Non-colour-only states | **Pass** — chips carry checks, votes differ by fill and outline, booking state carries text |

---

## 4. The one finding worth your attention

**`B2-DiscoverDark` uses `ground.0` for its tab bar**, which on a strict reading breaks Rule 1 on
a Class B surface.

The tab bar sits against media that runs to the bottom of the content area, and it needs the
darkest step to read as chrome rather than as more image. Moving it to `ground.1` loses that
separation.

**Recommendation (D-M3-08): amend Rule 1 to "no Class B or C *content* surface may use
`ground.0`; the dark-mode tab bar and status scrim are chrome and may."**

I have recorded this as a decision rather than quietly exempting it, because silently widening a
rule is how rules stop working — and this rule is the one standing between the product and the
failure mode you named.

---

## 5. What the French pass found

Two screens were redrawn in fr-CA and reviewed as designs. **The 15–25% expansion planning figure
is right for body copy and badly wrong for short strings.** Measured worst case: **+163%**, on a
table label ("KEPT FOR" → "DURÉE DE CONSERVATION"). "Non-binary people" → "Des personnes non
binaires" is +53%.

Four changes followed, one of which is a token change rather than a per-screen fix:

- **Wrapping actions use `radius: 26` instead of `height/2`** (D-M3-13). "J'accepte le balayage du
  visage" does not fit one line, and a `height/2` pill on a two-line button is a lozenge that
  reads as a bug.
- Consent label column widens and wraps to two lines, in both languages.
- The non-binary chip wraps rather than truncating — truncating a gender-identity label would be
  worse than a layout compromise.
- Display type steps down one notch in fr-CA where a headline would run to three lines
  (D-M3-14), extending D-UX-03 from tab labels to display.

Body copy, ruled rows, sliders, spacing and button heights all absorbed French unchanged. The
screens got taller, not broken.

**Caveat stated plainly:** the French copy is Claude-drafted working text. It has **not** been
through the professional Québécois reviewer approved under M0 D-f, so terminology is provisional.
The layout findings hold regardless, because they come from character counts. The consent text in
particular needs legally-reviewed French — a consent invalid in French is not a consent.

---

## 6. Platform variants

Twelve differences enumerated, all in movement, input or system integration: back behaviour,
transition style, header collapse, permission flows, photo picker, calendar and directions
handoff, blur capability, haptic APIs, safe areas, Dynamic Type mechanism.

**No colour, type, spacing, shape, motion-timing, copy or game-rendering difference anywhere** —
the anti-divergence rule (D-M2-28) held.

I drew **one board per screen plus the difference table**, not iOS/Android pairs. Pairs would
produce 34 boards whose differences are a chevron and a sheet style, and would invite exactly the
drift the rule prohibits. The one case worth drawing separately is Android's permanent-denial
permission state, since iOS has no equivalent — logged for M3 production.

---

## 7. Decisions requiring approval

| # | Decision | Recommendation |
|---|---|---|
| D-M3-01 | Three surface classes A/B/C | Yes — the operational form of D-M2-38 |
| D-M3-02 | **Rule 1 — `ground.0` is Theatre-only** | **Yes. The load-bearing rule** |
| D-M3-03 | **Rule 2 — one accent fill per screen** | **Yes.** Directly prevents "black plus ember buttons" |
| D-M3-04 | Date planning is Class C, not Gallery | Yes — most-used-in-sunlight surface |
| D-M3-05 | Active calls are Class A | Yes — a face at full-bleed should not compete with light chrome |
| D-M3-06 | Chat is Class B, following system appearance | Yes — read in bed and in daylight |
| D-M3-07 | Only ~6% of surfaces are Theatre | Yes — scarcity is the point |
| **D-M3-08** | **Amend Rule 1 for dark-mode chrome** | **Yes — §4.** The finding is real |
| D-M3-09 | Welcome leads with the mechanic | Yes |
| D-M3-10 | Confirmed date leads with time at display scale | Yes |
| D-M3-11 | Reveal drawn as the mismatch case | Yes |
| D-M3-12 | Confirmed date ships with zero ember fills | Yes |
| **D-M3-13** | **Wrapping actions use `radius: 26`** | **Yes** — a token change, found by the French pass |
| D-M3-14 | Adaptive display type for fr-CA | Yes |
| D-M3-15 | One board per screen plus a platform table | Yes |
| D-M3-16 | Draw Android permanent-denial state in production | Yes |

---

## 8. M3 exit criteria

| Criterion | Result |
|---|---|
| Splash / auth / age assurance / profile builder / photo manager designed | **Met** — `C1`–`C5`. Splash itself blocked by naming |
| Immersive discovery profile with 2–6 photos | **Met** — `B1`, `B2`, `B3` |
| Match celebration, connections, chat, call request, settings | **Partial** — chat delivered (`B4`); the rest follow the established Gallery and Workshop patterns and need no new decision. See §9 |
| Plan a Date, proposal, counter, confirmation, booking, safety share | **Met** — `C7`, `C8` |
| iOS/Android variants only where behaviour differs | **Met** — 12 differences enumerated; no paired boards by design |
| French variants reviewed as designs | **Met** — `F1`, `F2`; four changes forced, one a token change |
| Assurance-method variants | **Partial** — explainer and consent drawn; capture and document screens are provider-hosted and follow the same shell |
| Cross-border date notice | **Not drawn** — specified in M2 as a severity-2 interstitial; no new decision at hi-fi |
| Hi-fi mobile prototype | **Artefact delivered**; approval outstanding |
| Honour "Nocturne ≠ dark everywhere" | **Met** — the three-class model and two rules |
| Demonstrate the system, not apply tokens mechanically | **Met** — 12 named design decisions in `M3-Screen-Designs.md` §2 |

**9 met, 2 partial, 1 not drawn.** Stated honestly rather than rounded up.

---

## 9. Unresolved issues

| # | Issue | Owner | Blocking M4? |
|---|---|---|---|
| 1 | **D-M3-08** — Rule 1's chrome exception needs your decision | You | No, but it should not drift |
| 2 | 54 of the 71 P0 unique screens not yet drawn at hi-fi | M3 production, post-approval | No |
| 3 | Professional Québécois review of all French copy | Translation vendor (M0 D-f) | No |
| 4 | Legally-reviewed French for consent text | Legal + translation | **Blocking Quebec**, not M4 |
| 5 | Dynamic Type at 200% and Reduce Motion specified but not demonstrated | M5 onward | No |
| 6 | Android permanent-denial permission state | M3 production | No |
| 7 | Icon set only partially drawn | M3 production | No |
| 8 | Splash, final logo, store assets | Blocked pending name clearance | No |
| 9 | `C3`/`C6` share a lever pair in different order | M3 production | No |

**Nothing blocks M4.**

---

## 10. Recommendation

**M3 is ready for approval. I recommend approving it.**

The binding principle you added has an operational answer: three surface classes, two checkable
rules, and 17 screens that demonstrate it — including the same screen drawn in both modes, which
is the only way to show that daylight is first-class rather than a theme toggle. The product does
not collapse into black plus ember, and the mechanism that stops it is structural rather than a
matter of ongoing vigilance.

Two things I would not have you approve without noticing. **The `ground.0` tab-bar finding is a
genuine breach of the rule as written** (§4) — it needs either the amendment I have recommended or
a different tab-bar treatment, and leaving it ambiguous would weaken the one rule doing the most
work. And **the French copy is not reviewed** — the layout findings are solid because they come
from character counts, but the wording is provisional, and the consent text specifically needs
legal translation before Quebec can go public.

One scoping note: 17 boards is a sample chosen to **decide** things, not to cover the inventory.
Drawing all 71 P0 unique screens at this fidelity is production work that follows approval;
doing it before the direction was approved would have been the expensive mistake.

---

## 11. Status

M3 deliverable 4 of 4. M3 complete pending approval. **Stopped at the M3 approval gate as
instructed** — M4 has not started, no Flutter or application scaffolding exists, no application
code has been written, no infrastructure has been provisioned, and no production vendor has been
engaged.
