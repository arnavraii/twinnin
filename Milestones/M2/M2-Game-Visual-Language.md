# M2 — Game Visual Language

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — frozen with M2** | 2026-10-15 | Design / Engineering |

M2 deliverables **15** (game visual language), **16** (visual progression Icebreaker → Flirty →
Chemistry) and **17** (game-specific visual identities for all five MVP renderers).

This is the document that decides whether the product reads as a premium game or as five
questionnaires with different headings. FDD 5.7 requires a distinct renderer and interaction model
per game; this specifies what "distinct" means concretely enough that it cannot be satisfied by
restyling one screen.

---

## 1. The stage

Every game is played on a **stage**: a dark surround, a single light source, and objects that
exist in that light. Shared across all five, so the product feels like one thing:

| Element | Spec |
|---|---|
| Surround | `ground.0`, full-bleed, `radius 0` |
| Light pool | `scrim.stage`, radial from the game's light position, hue = current intensity level |
| Vignette | `scrim.vignette`, deepening one step per intensity level |
| Chrome | Leave control, round indicator, safety control — overlaid on `scrim.top`, `depth.3` |
| Prompt | `type.display.m` inside the game's text safe area |
| Tab bar | Suppressed (M1-UX-Architecture §3.2) |

**What varies per game — the four axes of distinctness.** A game is only distinct if it differs on
all four. This is the enforceable definition.

| Axis | Why it matters |
|---|---|
| **Composition** | Where things are. The silhouette of the screen should identify the game at a glance, with the text removed |
| **Primary gesture** | What the hand does. Different muscle memory per game |
| **Signature material** | What things are made of. Light, fabric, glass, card stock, mass |
| **Reveal choreography** | The origin and path of the two answers arriving (timing is fixed by `M2-Motion-Haptics-Sound.md` §3.3) |

---

## 2. The five identities

### 2.1 Would You Rather — *the split stage*

| Axis | Spec |
|---|---|
| **Composition** | **Diptych.** Two full-height halves, hard vertical light split down the centre, 2 pt dark seam. Each half is its own lit scene |
| **Gesture** | **Tap to choose, or swipe across the seam.** Committing visibly pulls the seam toward the chosen side |
| **Material** | **Hard directional light.** Two opposed sources, one per half. Strong edge, short falloff |
| **Reveal** | The seam dissolves and both halves slide inward into one pool. On a match the two halves become one continuous scene; on a mismatch the seam re-forms as a hairline |
| **Glyph** | A vertical split bar |
| **Sound** | `sfx.lock` = a low shutter |

The convergence of the two halves is the mechanic FDD 6 calls "choices converge" — and when both
chose the same side, the stage literally becomes one image.

### 2.2 Red Flag / Green Flag — *the throw*

| Axis | Spec |
|---|---|
| **Composition** | **Single spotlit scenario** upper two-thirds; two flags resting at the bottom edge, overlapping, physical |
| **Gesture** | **Drag and release a flag onto the scenario.** It travels with momentum and plants |
| **Material** | **Fabric.** Flags have weight, a soft fold on landing, a slight settle after planting |
| **Reveal** | Both flags plant into the same scenario from opposite sides and the fabric settles; a match lays them side by side, a mismatch crosses their poles |
| **Glyph** | A pennant |
| **Sound** | `sfx.lock` = fabric snap |

**Accessibility, non-negotiable:** red and green flags are also **differently shaped** — the
caution flag is a swallowtail pennant, the approval flag is a square banner — and each carries its
own glyph. Red/green is the worst possible colour pair for colour-vision deficiency, so colour
here is the third signal, never the first (`M2-Accessibility-Localization-Platform.md` §2).

### 2.3 Guess Me — *the mirror*

| Axis | Spec |
|---|---|
| **Composition** | **Mirrored verticals.** Your side lit, their side in shadow. The axis is horizontal — you reach across |
| **Gesture** | **Drag a prediction across the mirror line** into their shadowed side |
| **Material** | **Glass and shadow.** Their side is a darkened reflective plane; your prediction leaves a faint trail across it |
| **Reveal** | Their side lights from behind, their actual answer rising into view beneath your prediction. Accuracy is shown as the two converging on one axis |
| **Glyph** | Two offset facing arcs |
| **Sound** | `sfx.reveal` = a low glass resonance |

The only game where the two sides are asymmetrically lit before the reveal — appropriate, because
it is the only game where you are guessing *about* the other person rather than answering
alongside them.

### 2.4 Chemistry Cards — *the deck*

| Axis | Spec |
|---|---|
| **Composition** | **Centred deck**, cards dealt into the light, held in a loose fan. The only game using `radius.object` as a primary form — a card is genuinely a discrete object |
| **Gesture** | **Flip and deal.** Tap to turn; drag to pass a card to the shared centre |
| **Material** | **Card stock.** Visible edge thickness, matte face, a slight curl, cast light across the face |
| **Reveal** | Both cards turn face-up simultaneously in the centre and square themselves; a match overlaps them into a stack, a mismatch fans them apart |
| **Glyph** | Two offset rounded rectangles |
| **Sound** | `sfx.lock` = card stock on card stock |

This is the one game permitted a card-like form, and the permission is explicit so it cannot be
cited as precedent for cards elsewhere (`M2-Anti-Patterns.md`).

### 2.5 Who Is More Likely — *the balance*

| Axis | Spec |
|---|---|
| **Composition** | **Horizontal balance.** Two avatars at the extremes, a weighted beam between them. The composition is wide, not split |
| **Gesture** | **Push an avatar along the beam** toward the statement. Momentum and resistance |
| **Material** | **Mass.** Avatars have inertia; the beam tilts and settles under load |
| **Reveal** | The beam resolves to its true tilt as both pushes resolve; a match tips decisively to one side, a mismatch balances level |
| **Glyph** | A beam with two weights |
| **Sound** | `sfx.settle` = a low weighted settle |

The only game whose reveal can end **level** — which is the correct visual for two people who
disagreed about which of them is more likely to do something, and a good example of a mismatch
being interesting rather than negative.

### 2.6 The distinctness test

A game fails this test and does not ship if it cannot pass all four:

1. **Silhouette test.** With all text removed and in pure black-and-white, can the game be
   identified from its composition alone?
2. **Gesture test.** Is the primary gesture different from the other four?
3. **Material test.** Would the objects make a different sound if dropped?
4. **Reveal test.** Do the two answers arrive along a different path from the other four?

| Game | Composition | Gesture | Material | Reveal path |
|---|---|---|---|---|
| Would You Rather | Vertical diptych | Tap / swipe across seam | Hard light | Inward, horizontal |
| Red / Green Flag | Single spot + objects at base | Drag and release upward | Fabric | Upward from both sides |
| Guess Me | Mirrored, asymmetric light | Drag across the mirror line | Glass | Rising from behind |
| Chemistry Cards | Centred deck and fan | Flip and pass | Card stock | Turning in place, centre |
| Who Is More Likely | Horizontal beam | Push along an axis | Mass | Tilting, rotational |

Five compositions, five gestures, five materials, five reveal paths. No two share a row.

---

## 3. Intensity progression

M2 deliverable 16. The escalation is carried by **light**, not by labels, badges or colour-coding
(`M2-Design-Tokens.md` §1.5).

| Level | Light hue | Pool radius | Vignette | Surround | Prompt tracking |
|---|---|---|---|---|---|
| **Icebreaker** | `light.ice` cool | 86% — broad, even | 10% | `ground.1` | 0 |
| **Romantic** | `light.warm` amber | 70% | 20% | `ground.1` | −0.5% |
| **Flirty** | `light.rose` rose | 58% | 30% | `ground.0` | −1% |
| **Chemistry** | `light.ember` deep ember | 46% — tight | 40% | `ground.0` | −1.5% |
| *Spicy (modelled, no content)* | `light.crimson` | 38% | 48% | `ground.0` | −1.5% |

**The system is: as intimacy rises, the world gets smaller and warmer.** The pool closes in, the
surround darkens, the light warms, and the type draws tighter. It reads as two people leaning in.
Nothing becomes more explicit; the *attention* narrows. That is how the mechanic stays inside the
M0 §4.2 content boundary while still feeling like it is going somewhere.

### 3.1 The escalation transition

When both users accept a level (FDD 5.9), the change is a 560 ms `ease.light` interpolation of
hue, pool radius and vignette simultaneously. No announcement card, no banner, no confetti. The
room changes. A `type.caption` line names the new level once, then fades.

**A decline produces no transition at all** — the light simply holds. The absence of change must be
indistinguishable from a level that was never offered, because the decline is private and a visible
"nothing happened" moment would leak it (`M2-Motion-Haptics-Sound.md` §3.1, FDD 5.9).

### 3.2 Three signals, never colour alone

| Signal | Carries the level |
|---|---|
| Light hue | Primary, felt rather than read |
| Pool radius and vignette depth | Works in full colour-vision deficiency and in greyscale |
| Explicit text label in the lobby and the round indicator | Works for screen readers and for anyone who wants certainty |

---

## 4. What all five share

So they feel like one product rather than five minigames:

- The stage, surround, vignette and chrome (§1).
- The six named beats and all motion tokens (`M2-Motion-Haptics-Sound.md` §3) — identical timing,
  different paths.
- Prompt typography, text safe area discipline, and the character budget rule (§5).
- The waiting beat, the mismatch posture, and the chemistry result surface.
- The intensity light system.
- Icon stroke, colour tokens, spacing.

**What is never shared:** composition, gesture, material, reveal path. Those four are the identity.

---

## 5. Text in game art — the hard constraint

Carried from `M1-Localization-Layout.md` §4 and made binding here.

| Rule | Consequence if broken |
|---|---|
| **Prompt and option text is a live text layer.** Never baked into an image asset | A baked asset needs re-rendering per locale, multiplying M4 art cost by locale count |
| Each game defines a **text safe area** sized to the longest supported fr-CA string | French text overruns the composition |
| Each game has a **character budget**, enforced at authoring time in both languages | Caught at render instead of at authoring |
| **Budgets are set from the French length**, not the English | Every French prompt breaks |
| A prompt whose fr-CA translation exceeds budget is **rewritten, not re-laid-out** | The composition degrades per prompt |
| Reveal choreography must tolerate a two-line prompt where English is one line | Motion timed to one line breaks visibly |

### 5.1 Per-game budgets

Provisional, to be confirmed in M4 against real fr-CA copy from the approved translation sample.

| Game | Prompt budget | Option budget | Notes |
|---|---|---|---|
| Would You Rather | 90 chars | **28 chars each** | Tightest in the product — two options side by side |
| Red / Green Flag | 140 chars | n/a | Scenario text has the most room |
| Guess Me | 100 chars | 32 chars | Prediction labels sit on the mirror |
| Chemistry Cards | 110 chars | 36 chars | Card faces |
| Who Is More Likely | 100 chars | n/a | Statement only; the answer is an avatar |

Would You Rather's 28-character option budget is the binding constraint on the whole catalog, and
authoring should start there — if a concept cannot be expressed in 28 French characters per side,
it is not a Would You Rather prompt.

---

## 6. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M2-15 | The four axes of distinctness as the shipping test for a game renderer | **Yes.** This is the enforceable version of FDD 5.7 |
| D-M2-16 | Intensity carried by light, pool radius and label — never a badge or progress bar | **Yes** |
| D-M2-17 | Chemistry Cards is the only game permitted a card-like form | Yes, and stated explicitly so it is not cited as precedent |
| D-M2-18 | Red/Green Flag uses **shape plus glyph plus colour**, in that order of priority | **Yes — mandatory.** Red/green is the worst pair for colour-vision deficiency |
| D-M2-19 | Would You Rather's 28-char fr-CA option budget drives catalog authoring | Yes. Confirm against the translation sample in M4 |

---

## 7. Status

M2 deliverable 4 of 9. **APPROVED, frozen.** Visual concepts for all five games are in the M2 canvas.
