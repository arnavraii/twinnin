# M4 — Game Specifications

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — frozen with M4** | 2026-10-15 | Product owner / Design / Engineering |

All sixteen required aspects, defined for each of the five MVP renderers.

**Playable prototypes: https://claude.ai/artifact/JcFznmS9qmXBhPeSisKzHm** — all five renderers
are genuinely interactive. Press Play on any of them, make a choice, and the lock, the opponent
wait and the reveal run as specified.

---

## 1. What is shared, and what is not

The hardest thing about five renderers is that they must feel completely different and still feel
like one product. The split is deliberate and absolute:

| Shared by all five — the product | Unique per game — the identity |
|---|---|
| The stage: `ground.0`, light pool, vignette, chrome | **Composition** |
| Motion durations and easings | **Primary gesture** |
| The six named beats, and their timing | **Material / metaphor** |
| Waiting behaviour and opponent presence | **Reveal path** |
| Intensity system (hue, radius, vignette, label) | Pool centring |
| Mismatch posture — never punished | Per-material sound timbre |
| Prompt typography and the parity rule | Per-game character budget |
| Round transition timing (320 ms) | What returns to rest, and how |

**A renderer that differs only in content is not a renderer.** The four-axis test below is the
enforceable form of that.

---

## 2. The four axes — the shipping test

| Game | Composition | Primary gesture | Material | Reveal path |
|---|---|---|---|---|
| **Would You Rather** | Vertical diptych, hard light split, 2 pt seam | Tap a side, or swipe across the seam | Hard directional light | Inward, horizontal — halves converge |
| **Red / Green Flag** | Single spotlit scenario, objects grounded at the base | Drag and release upward | Fabric, with weight and fold | Upward from both sides — flags plant |
| **Guess Me** | Mirrored verticals, asymmetric light | Drag across the mirror line | Glass and shadow | Rising from behind — their side lights |
| **Chemistry Cards** | Centred deck and loose fan | Flip, then pass to centre | Card stock, visible edge | Turning in place, centred |
| **Who Is More Likely** | Horizontal weighted beam | Push along an axis | Mass and inertia | Rotational — the beam resolves |

No two share a row. Five compositions, five gestures, five materials, five reveal paths.

---

## 3. The sixteen aspects, per game

### 3.1 Would You Rather — *the split stage*

| Aspect | Specification |
|---|---|
| Composition | Full-height diptych; hard vertical light split; 2 pt dark seam; one lit scene per half |
| Primary gesture | Tap a side, or swipe across the seam. Committing pulls the seam toward the chosen side |
| Material | Two opposed hard light sources, strong edge, short falloff |
| Reveal | Seam dissolves; halves slide inward into one shared pool |
| Answer state | Chosen half holds full light at 0.975 scale with a check glyph; other falls to 44% |
| Opponent waiting | Shared breath, 100 → 88 → 100 over 2,400 ms. No spinner, no bar |
| Opponent presence | Avatar present at 40% throughout |
| Match reveal | Seam dissolves fully; the two halves become one continuous scene |
| Mismatch reveal | Seam re-forms as a hairline; halves hold apart. No colour change |
| Round transition | Light dips to 70%, new prompt rises, light returns. 320 ms |
| Intensity | Two mirrored pools, one per half; standard hue / radius / vignette |
| Reduced motion | Cross-fade 220 ms, no travel; seam state changes without animation |
| Haptic | light on press, medium on lock, success on match, **light** on mismatch |
| Sound | `lock` = low shutter |
| Reconnect / resume | Snapshot restores the locked side and the phase; 220 ms light lift, not the full entrance |
| Live vs turn-based | Live breathes; turn-based holds static 55% with your side lit and theirs at rest |

**Character budget: 90 prompt / 28 per option (fr-CA).** The tightest in the catalogue, and the
binding constraint on the whole authoring effort — two options side by side at phone width.

### 3.2 Red / Green Flag — *the throw*

| Aspect | Specification |
|---|---|
| Composition | Single spotlit scenario in the upper two-thirds; two flags resting, overlapping, at the base |
| Primary gesture | Drag a flag up onto the scenario and release. It travels with momentum and plants |
| Material | Fabric — weight, a soft fold on landing, a settle after planting |
| Reveal | Both flags plant into the scenario from opposite sides; fabric settles |
| Answer state | Flag lifts 96 px and plants; the other drops to 34% |
| Opponent waiting | Shared breath; the planted flag's fabric settles once, then stills |
| Opponent presence | Avatar at 40% beside the scenario |
| Match reveal | Both flags lay side by side, fabric settling together |
| Mismatch reveal | Poles cross; both stay planted. No colour change, no cross-out |
| Round transition | Flags return to the base as the light dips; new scenario rises |
| Intensity | Pool centred on the scenario at 32% height |
| Reduced motion | Flag appears planted; no arc, no settle |
| Haptic | medium on release — the plant lands |
| Sound | `lock` = fabric snap |
| Reconnect / resume | Snapshot restores which flag is planted |
| Live vs turn-based | Turn-based: your flag stays planted while you wait |

**Accessibility, non-negotiable:** the flags differ by **silhouette** (swallowtail vs square
banner) and by **glyph** before they differ by colour. Red/green is the worst possible pair for
colour-vision deficiency, and the game must be fully playable in greyscale. Verified on the
distinction board.

**Character budget: 140 prompt.** The most room in the catalogue — scenario text carries the game.

### 3.3 Guess Me — *the mirror*

| Aspect | Specification |
|---|---|
| Composition | Mirrored verticals; your side lit, theirs in shadow; horizontal axis |
| Primary gesture | Drag a prediction across the mirror line into their shadowed side |
| Material | Glass and shadow — their side is a darkened reflective plane; the prediction leaves a faint trail |
| Reveal | Their side lights **from behind**; their actual answer rises into view |
| Answer state | Guess crosses the line downward, scaling to 0.84, and rests on their side |
| Opponent waiting | Shared breath; their half stays fully dark |
| Opponent presence | Their silhouette **is** the presence cue — 30% until reveal |
| Match reveal | Prediction and answer converge onto one axis |
| Mismatch reveal | Their answer rises **beside**, not beneath, the guess. No correction framing |
| Round transition | Mirror re-darkens; guesses return above the line |
| Intensity | Two pools, one per half, mirrored |
| Reduced motion | Guess appears across the line; their side cross-fades lit |
| Haptic | light on cross, medium as their side lights |
| Sound | `reveal` = low glass resonance |
| Reconnect / resume | Snapshot restores the placed prediction and whether their side has lit |
| Live vs turn-based | Turn-based: your guess rests across the line |

**The only game lit asymmetrically before the reveal** — appropriate, because it is the only one
where you are guessing *about* the other person rather than answering alongside them. Guessing
wrong is explicitly not framed as incorrect; the screen-reader string says "you guessed the other
one", never "incorrect".

**Character budget: 100 prompt / 32 per prediction.**

### 3.4 Chemistry Cards — *the deck*

| Aspect | Specification |
|---|---|
| Composition | Centred deck, cards dealt into the light, held in a loose fan |
| Primary gesture | Tap to turn (3D flip on Y), then drag to the shared centre |
| Material | Card stock — visible edge thickness, matte face, slight curl, light raking across the face |
| Reveal | Both cards turn face-up simultaneously in the centre and square themselves |
| Answer state | Card turns 180° over 560 ms and holds face up |
| Opponent waiting | Shared breath; the deck's remaining cards sit still |
| Opponent presence | Their card back visible edge-on at 40% |
| Match reveal | Cards overlap into a single squared stack |
| Mismatch reveal | Cards fan apart and square themselves. Both remain face up and equal |
| Round transition | Played cards slide out; the next card deals in |
| Intensity | Pool centred on the deck at 46% height |
| Reduced motion | Card cross-fades face up; no 3D turn |
| Haptic | medium on turn, medium on pass |
| Sound | `lock` = card stock on card stock |
| Reconnect / resume | Snapshot restores whether your card is turned and passed |
| Live vs turn-based | Turn-based: your card rests face up, theirs face down |

**The only game permitted a card-like form** (`radius.object`), stated explicitly so it is never
cited as precedent elsewhere in the product.

**Character budget: 110 prompt / 36 per option.**

**This is the milestone's fully polished renderer** (M4 review requirement 1). The prototype runs
the complete nine-beat sequence — deal → prompt → turn → choice → pass → waiting → partner reveal
→ match/mismatch → next card — with production-intent card material: warm laid-paper stock with a
printed inner border and grain, visible edge thickness on two sides, a raking light across the
face, letterpress-weight Fraunces at 19.5 px, an index mark, and a contact shadow where the card
meets the lit stage. The reverse is a deep oxblood back with a bordered emblem. It also carries
the Reduced Motion toggle.

One rule clarification it forced: **the contact shadow beneath the card is light occlusion by a
physical object, not UI elevation.** The no-drop-shadow rule governs UI planes in dark mode; a
card lying on a lit stage that cast no shadow would read as a sticker. Recorded as D-M4-13 rather
than taken silently.

### 3.5 Who Is More Likely — *the balance*

| Aspect | Specification |
|---|---|
| Composition | Horizontal weighted beam; avatars at the extremes; wide, not split |
| Primary gesture | Push an avatar along the beam toward the statement. Momentum and resistance |
| Material | Mass — avatars have inertia; the beam tilts and settles under load |
| Reveal | The beam resolves to its true tilt as both pushes resolve. Rotational |
| Answer state | Avatar travels 46 px along the beam; beam tilts 5° |
| Opponent waiting | Shared breath; the beam holds its tilt under load |
| Opponent presence | Their avatar is already on the beam at 60% — the most present of the five |
| Match reveal | Beam tips decisively to one side and settles at 9° |
| Mismatch reveal | **Beam returns level.** The right picture for two people who each named the other |
| Round transition | Beam levels; avatars return to the extremes |
| Intensity | Wide shallow pool along the beam |
| Reduced motion | Beam appears at its final angle; no rotation |
| Haptic | light on push, medium on settle |
| Sound | `settle` = low weighted landing |
| Reconnect / resume | Snapshot restores the beam angle and which avatar moved |
| Live vs turn-based | Turn-based: the beam holds your tilt until they push |

**The only game whose reveal can end level** — and a good demonstration that a mismatch can be
interesting rather than negative. A level beam is a *result*, not a failure.

**Character budget: 100 statement.** The answer is an avatar, so there are no option strings.

---

## 4. The mismatch posture, restated

It appears in all five rows above and is the single most important shared rule:

> **No red. No shake. No cross. No error sound. No score penalty. No "incorrect".**

Different answers are the interesting part of a compatibility game. Punishing disagreement would
teach users to answer strategically rather than honestly and destroy the signal the chemistry
result is built on. Each game expresses it differently — a re-formed seam, crossed poles, an
answer rising beside rather than beneath, a fan, a level beam — but **none of them expresses it as
loss**.

---

## 5. Screen-reader behaviour

A game is mostly non-text, so without this it is unplayable. Shared across all five:

| Element | Announcement |
|---|---|
| Stage entry | Game name, round *n* of *total*, current intensity level by name |
| Prompt | Read in full |
| Options | Position and label — "Option 1 of 2, [label]" |
| Lock | "Answer locked. Waiting for [name]." |
| Waiting, after 20 s | "Still waiting for [name]." Announced once |
| Reveal | "You chose [x]. [Name] chose [y]." Then "You matched" or "You chose differently" — **never "incorrect"** |
| Escalation | Prompt read in full, both options equally weighted, **no indication the other user is waiting** |

Per-game additions: Guess Me announces "Your guess is on their side" after the cross; Who Is More
Likely announces the beam state ("tipped toward Jordan", "level"); Chemistry Cards announces
"Card turned face up".

---

## 6. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M4-01 | The four-axis test gates shipping, per game | **Yes.** Enforceable form of FDD 5.7 |
| D-M4-02 | 28-character fr-CA option budget for Would You Rather drives catalogue authoring | **Yes.** Author that game first; if a concept cannot be said in 28 French characters per side, it is not a WYR prompt |
| D-M4-03 | Red/Green Flag uses shape first, glyph second, colour third | **Yes — mandatory** |
| D-M4-04 | Chemistry Cards is the only game permitted a card-like form | Yes, stated explicitly |
| D-M4-05 | Mismatch is never expressed as loss, in any of the five | **Yes** |
| D-M4-06 | Backgrounding never forfeits; only explicit foreground dismissal does | Yes |

---

## 7. Status

M4 deliverable 1 of 6. No M5 work, no production Flutter or application scaffolding, no
production backend, no infrastructure.
