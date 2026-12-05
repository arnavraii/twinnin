# M2 — Motion, Haptics & Sound

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — frozen with M2** | 2026-10-15 | Design / Engineering |

M2 deliverables **9** (motion principles), **10** (haptic and sound principles) and **18**
(choice / reveal / match / mismatch / chemistry-score animation principles).

---

## 1. The governing principle

> **Light moves. Objects settle.**

In Nocturne, light carries change and objects carry weight. A state change is announced by light
*before* anything moves, and objects arrive with mass rather than springing. This single rule is
what will keep motion coherent across five game renderers designed by different hands.

Three consequences:

1. **Light leads.** An entering element is lit a frame before it is positioned. A reveal is a
   lighting change first and a movement second.
2. **Objects have weight.** Nothing bounces. Cards, flags and avatars decelerate into place with
   a long tail and no overshoot. Overshoot reads as cartoon; weight reads as premium.
3. **Motion communicates state, never decorates.** FDD 6 requires motion to communicate
   selection, waiting, reveal, score, match and unlock. If an animation does not mark one of
   those, it does not ship.

---

## 2. Tokens

### 2.1 Duration

| Token | ms | Use |
|---|---|---|
| `motion.instant` | 90 | Press feedback, haptic-synced |
| `motion.micro` | 140 | Selection, toggle, chip |
| `motion.standard` | 220 | Sheet, drawer, inline state change |
| `motion.transition` | 320 | Screen-to-screen, lobby to stage |
| `motion.reveal` | 480 | The reveal beat |
| `motion.celebrate` | 720 | Match, connection, chemistry score |

Nothing exceeds 720 ms. A user waiting on another human must never also wait on our animation.

### 2.2 Easing

| Token | Curve | Use |
|---|---|---|
| `ease.standard` | `cubic-bezier(0.2, 0, 0, 1)` | Almost everything |
| `ease.settle` | `cubic-bezier(0.16, 1, 0.3, 1)` | Objects arriving — long tail, no overshoot |
| `ease.light` | `cubic-bezier(0.4, 0, 0.6, 1)` | Light intensity and temperature changes |
| `ease.exit` | `cubic-bezier(0.4, 0, 1, 1)` | Leaving — accelerate out |

**No spring curves, no overshoot, no bounce anywhere in the product.** A single exception is
documented in §4 for the chemistry score numeral, and it is a settle, not a bounce.

### 2.3 Transform discipline

Animate `opacity`, `transform` and light tokens. Never animate layout, width, height or text
size — that is both a performance problem and the reason text reflows mid-animation.

---

## 3. The named beats

M2 deliverable 18. These six are the product's signature moments and are specified once here so
all five games inherit them.

### 3.1 Choice

| Phase | Spec |
|---|---|
| Press | `motion.instant`, scale 0.975, light pool brightens 6%. Haptic `light` |
| Commit | `motion.micro`, chosen option's light pool tightens 12% and holds; unchosen option's pool falls to 40% |
| Lock | Chosen option gains a 1 pt `accent.ember` hairline **and** a check glyph — never colour alone |

The unchosen option **dims, it does not grey out or disable visually**. The user may still change
their answer until lock, and a disabled appearance would lie about that.

### 3.2 Waiting for the other player

The most-seen beat in the product, and the easiest to get wrong.

- A slow, continuous light breath on the stage: intensity 100% → 88% → 100% over 2,400 ms,
  `ease.light`. Not a spinner.
- The partner's avatar is present and lit at 40%. Presence matters more than progress.
- **No progress indicator**, because we cannot know how long another human will take, and a bar
  that stalls is worse than no bar.
- After 20 s, a `type.caption` line appears: "Still thinking…" — informational, never impatient.
- Turn-based never shows this beat; it shows a resting state instead (§3.6).

### 3.3 Reveal

The product's pivotal moment (`M2-Brand-And-Directions.md` §2.3). `motion.reveal`, 480 ms.

```
0 ms     both answers hidden; stage light at 70%
0–120    light rises to 110% and widens — anticipation, nothing has moved yet
120–320  both answers travel in from opposite off-axis origins, ease.settle,
         arriving simultaneously in one shared pool of light
320–480  light settles to 100%, pool tightens around the pair
```

**Both answers arrive at the same instant.** Staggering them implies one matters more, and in a
mutual-discovery product that is the wrong statement. The per-game variation is the *origin and
path* of that travel, not the timing (`M2-Game-Visual-Language.md`).

### 3.4 Match and mismatch

The asymmetry here is deliberate and is a product position, not a style choice.

| | **Match** (answers align) | **Mismatch** (answers differ) |
|---|---|---|
| Light | Warm bloom: temperature shifts one step toward the current intensity hue, intensity 100% → 125% → 100% over `motion.celebrate` | No change. Light holds steady |
| Movement | The pair draws together by `space.2` and settles | The pair separates laterally by `space.3` and settles |
| Colour | Intensity hue warms | **Neutral. No `state.danger`, no red** |
| Shape | A hairline arc joins the pair | Nothing |
| Haptic | `success` | `light` — the same as any settle |
| Sound | Warm two-note rise | A single soft settle |

> **A mismatch is content, not failure.** Different answers are the interesting part of a
> compatibility game. Any red, any shake, any downward sound, any "✗" treatment would teach users
> that disagreement is a loss — which would push them toward answering strategically rather than
> honestly, and destroy the signal the chemistry score is built on.

### 3.5 Chemistry score

`motion.celebrate`, 720 ms.

- The numeral counts from 0 to value in tabular numerals, `ease.standard`, finishing at 560 ms.
- Stage light intensity tracks the numeral — as the number rises, the pool brightens and tightens.
  The light *is* the gauge; there is no arc, ring or progress bar.
- The numeral settles with a 2% scale overshoot damped over the final 160 ms — the one permitted
  overshoot in the system, because a number landing should feel like it lands.
- Dimension breakdown rows fade in sequentially at 60 ms intervals after the numeral settles.
- `accent.gold` is used for the numeral only.

### 3.6 Turn-based resting state

Turn-based is a first-class mode (D-UX-05), so it gets a designed resting state rather than the
live waiting beat.

- The stage is lit at 55%, static. No breathing, no animation at all.
- Your own answer is shown locked and lit; their side is in shadow with their avatar at 30%.
- A `type.caption` line states when they last played. Factual, no urgency language.
- Returning to a turn-based session plays a 220 ms light lift, not the full stage entrance —
  resuming is not arriving.

---

## 4. Reduce Motion

FDD 6 requires it. The implementation rule:

> **Reduce Motion removes movement, never the state change.**

| Beat | Reduced form |
|---|---|
| Choice | Light and hairline only; no scale |
| Waiting | Static light at 94%; the "Still thinking…" line appears at 10 s instead of 20 s |
| Reveal | Cross-fade both answers in over 220 ms, no travel |
| Match | Light temperature shift and the joining arc; no bloom, no draw-together |
| Mismatch | Light holds; separation becomes a static `space.3` gap |
| Chemistry score | Value appears directly; light at final intensity; no count-up, no overshoot |
| Screen transitions | Cross-fade `motion.standard` |

Parallax, continuous looping motion and all decorative movement are disabled entirely. Every
state remains distinguishable without movement — which is also what makes the system work for a
screen-reader user.

---

## 5. Haptics

Mapped to platform APIs; one semantic set, two implementations.

| Token | iOS | Android | Used for |
|---|---|---|---|
| `haptic.light` | `UIImpactFeedbackGenerator` light | `EFFECT_TICK` | Selection, chip, toggle, **mismatch settle** |
| `haptic.medium` | impact medium | `EFFECT_CLICK` | Answer lock, card deal, flag release |
| `haptic.success` | `UINotificationFeedbackGenerator` success | `EFFECT_DOUBLE_CLICK` | Mutual match, connection created, date confirmed |
| `haptic.heavy` | impact heavy | `EFFECT_HEAVY_CLICK` | Chemistry score landing |

**`haptic.warning` and `haptic.error` are never used for anything in a game session.** They exist
only for destructive confirmations (block, unmatch, delete account) and for severity-3
interstitials.

Rules: at most one haptic per user action. None during the waiting beat — vibrating at someone
while they wait for another person is nagging. All haptics respect the system setting and a
product-level toggle in AC-06.

---

## 6. Sound

### 6.1 Posture

Sound is **on by default inside a game session and silent everywhere else.** A game without sound
feels like a form, which is the exact failure the product owner is guarding against; a dating app
that chirps in a chat thread is intolerable. The split resolves both.

Toggle in AC-06. Respects the device silent switch and ducks fully for calls.

### 6.2 Principles

| # | Principle |
|---|---|
| 1 | **Diegetic, not interface.** Sounds are the objects making noise — a card sliding, a flag's fabric snap, a weight settling. No beeps, no synth blips, no notification tones |
| 2 | **Short.** Nothing over 600 ms except the match rise |
| 3 | **Warm and low-mid.** Nothing above 6 kHz; nothing that reads as alert or error |
| 4 | **No music.** Optional low ambience per game stage at −32 dB, off by default |
| 5 | **Nothing for a mismatch** beyond the same soft settle used for any object landing — consistent with §3.4 |
| 6 | **Sound never carries information alone.** Every sound has a visual and usually a haptic counterpart |

### 6.3 The set

| Token | Character | Beat |
|---|---|---|
| `sfx.select` | Soft wooden tick | Choice press |
| `sfx.lock` | Low muted thud | Answer lock |
| `sfx.reveal` | Breath of air, rising | Reveal, under the light rise |
| `sfx.match` | Two warm notes rising a fourth | Match |
| `sfx.settle` | Single soft landing | Mismatch, and any object arrival |
| `sfx.score` | Low swell resolving | Chemistry score |
| `sfx.connect` | Warm three-note rise | Connection created |

Per-game variants are timbral only — the card deck's `sfx.lock` is card stock, the flag game's is
fabric — so the semantics stay identical across games while the texture differs
(`M2-Game-Visual-Language.md`).

---

## 7. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M2-10 | **Mismatch gets no negative treatment** — no red, no shake, no error sound | **Yes.** The strongest recommendation in this document. Punishing disagreement would make users answer strategically and destroy the chemistry signal |
| D-M2-11 | Sound on by default in game sessions, silent elsewhere | Yes |
| D-M2-12 | No progress indicator while waiting on another player | Yes. A stalled bar is worse than honest light |
| D-M2-13 | No spring or bounce curves anywhere | Yes. Weight reads premium; bounce reads cartoon |
| D-M2-14 | Optional per-game ambience, off by default | Yes, and it is an M4 nice-to-have rather than an M4 requirement |

---

## 8. Status

M2 deliverable 3 of 9. **APPROVED, frozen.**
