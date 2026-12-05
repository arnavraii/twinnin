# M2 — Design Tokens

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — frozen with M2** | 2026-10-15 | Design / Engineering |

M2 deliverables **3** (colour, light and dark), **4** (typography), **5** (spacing and grid),
**6** (shape, corner, elevation, glass, material) and **7** (iconography). Direction: **Nocturne**
(`M2-Brand-And-Directions.md`).

Every value is a token. Nothing in M3 or later hardcodes a colour, size, radius or duration.

---

## 1. Colour

### 1.1 Ground — dark (primary)

Warm-biased near-blacks. Each step is a *light level*, not a card background.

| Token | Hex | Use |
|---|---|---|
| `ground.0` | `#0B0A0C` | Deepest. Behind full-bleed media, game stage surround |
| `ground.1` | `#141317` | App ground |
| `ground.2` | `#1D1B21` | Raised plane — sheets, lit regions |
| `ground.3` | `#272429` | Highest plane — floating controls, in-game drawer |

### 1.2 Ground — daylight

| Token | Hex | Use |
|---|---|---|
| `ground.0` | `#FBF9F6` | Warm bone. **Not white** |
| `ground.1` | `#F4F1EB` | App ground |
| `ground.2` | `#EBE6DD` | Raised plane |
| `ground.3` | `#E1DBD0` | Highest plane |

### 1.3 Ink

| Token | Dark | Light | Use | Contrast on its ground |
|---|---|---|---|---|
| `ink.hi` | `#F7F4F0` | `#141317` | Primary text, display | 17.4 : 1 / 15.1 : 1 |
| `ink.mid` | `#B3ACA4` | `#4A453F` | Secondary text | 7.8 : 1 / 8.1 : 1 |
| `ink.lo` | `#8A837B` | `#6E675E` | Tertiary, captions | 4.6 : 1 / 4.9 : 1 |
| `ink.faint` | `#4A464C` | `#C8C2B6` | Hairlines, disabled | Non-text only |

`ink.lo` is the floor for text. Nothing below it carries text, ever.

### 1.4 Accent

One warm family. No secondary accent hue.

| Token | Hex | Use | Notes |
|---|---|---|---|
| `accent.ember` | `#E2603A` | Primary action, brand mark | 4.7 : 1 on `ground.1`. **Large text and icons only** |
| `accent.ember.text` | `#F0906E` | Accent-coloured small text on dark | 7.9 : 1 on `ground.1` |
| `accent.ember.deep` | `#A8431F` | Primary action on daylight ground | 5.4 : 1 on `ground.0` light |
| `accent.gold` | `#D9A441` | Chemistry score, highlights | Decorative and numeric; never a lone state signal |

**Rule:** `accent.ember` is the only hue allowed to carry a call to action. A second competing
accent is how a restrained palette becomes a loud one.

### 1.5 Intensity light — the escalation mechanic

The light temperature of a game stage *is* the intensity signal (FDD 5.9). It never appears as a
coloured badge or a progress bar.

| Level | Token | Hex | Light character |
|---|---|---|---|
| Icebreaker | `light.ice` | `#8FA8C4` | Cool moonlight, broad and even |
| Romantic | `light.warm` | `#E0A878` | Warm lamp, pool narrows |
| Flirty | `light.rose` | `#DD7F74` | Rose, pool narrows further, vignette deepens |
| Chemistry | `light.ember` | `#D4553F` | Deep ember, tight pool, strong falloff |
| Spicy *(modelled, no content — M0 S4)* | `light.crimson` | `#A8304A` | Reserved. No prompts authored |

Three simultaneous signals carry the level, so none is colour-alone (FDD 6, WCAG 1.4.1):
**light hue**, **pool radius and falloff**, and **an explicit text label**. A user who cannot
distinguish the hues still sees the pool tighten and reads the name.

### 1.6 Semantic

| Token | Dark | Light | Use |
|---|---|---|---|
| `state.success` | `#6FA86B` | `#3E7A3C` | Confirmed, verified |
| `state.caution` | `#C98B2E` | `#8A5E13` | Blocking interstitial, severity 2 |
| `state.danger` | `#C1503F` | `#9A3528` | Destructive confirm, severity 3 |
| `state.info` | `#7E97B8` | `#3F5F8A` | Neutral notice, severity 1 |

**`state.danger` is never used for a game mismatch.** Different answers are content, not failure
(`M2-Motion-Haptics-Sound.md` §4).

### 1.7 Scrim

The system's most-used token family. A scrim is how photography carries text without a card.

| Token | Value | Use |
|---|---|---|
| `scrim.text.dark` | linear, `#0B0A0C` 0% → 72%, over the bottom 45% | Text over full-bleed media, dark mode |
| `scrim.text.light` | linear, `#1A1714` 0% → 58%, over the bottom 45% | Same, daylight mode |
| `scrim.top` | linear, `#0B0A0C` 48% → 0%, over the top 18% | Status area and overlaid controls |
| `scrim.stage` | radial from the light position, intensity hue 16% → transparent at 72% radius | Game stage light pool |
| `scrim.vignette` | radial, transparent → `#0B0A0C` 40% at the edges | Deepens with intensity level |

**Rule:** any text over media sits on a scrim token. No text is ever placed on raw photography.

---

## 2. Grid and spacing

4 pt base. Named steps only — no arbitrary values.

| Token | pt | Typical use |
|---|---|---|
| `space.1` | 4 | Icon-to-label |
| `space.2` | 8 | Within a group |
| `space.3` | 12 | Related elements |
| `space.4` | 16 | **Screen gutter**, standard separation |
| `space.5` | 20 | Comfortable separation |
| `space.6` | 24 | Between groups |
| `space.8` | 32 | Section break |
| `space.10` | 40 | Major break |
| `space.14` | 56 | Above a primary action |
| `space.18` | 72 | Display headline breathing room |

**Layout:** 16 pt side gutter, content width 358 pt at 390 pt base. Vertical rhythm is 4 pt.
Safe areas respected per platform; the bottom action area reserves `space.14` plus inset.

**No multi-column grid on mobile.** Columns are a desktop device; here structure comes from
light and rhythm. Two-up arrangements (Would You Rather, avatar pairs) use a 50/50 flex with
`space.2` gutter, not a grid.

---

## 3. Typography

### 3.1 Families

| Role | Family | Why |
|---|---|---|
| Display | **Fraunces** (variable; `opsz`, `SOFT`, `WONK`) | High-contrast serif with warmth in its curves. Optical sizing keeps large display tight and small sizes readable. Distinctive without being a period piece |
| Text | **Instrument Sans** | Warm-neutral grotesque, excellent at small sizes, strong fr-CA diacritics |
| Numerals | Instrument Sans, `tnum` | Tabular for scores, timers, counts so values do not jitter |

**Alternatives considered.** Playfair Display (too familiar, weak small-size optics), Newsreader
(good, less distinctive), Instrument Serif (beautiful display, too few weights for a system),
GT Super / Canela (licensed, not needed at this stage). Inter, Roboto and Arial are excluded.

### 3.2 Scale — 390 pt base

| Token | Family / weight | Size / line | Use |
|---|---|---|---|
| `type.display.xl` | Fraunces 600, `opsz` 72 | 44 / 48 | Chemistry score, match celebration |
| `type.display.l` | Fraunces 600, `opsz` 48 | 34 / 38 | Screen headlines |
| `type.display.m` | Fraunces 500, `opsz` 36 | 27 / 32 | Game prompt |
| `type.title` | Instrument Sans 600 | 21 / 26 | Section titles, names |
| `type.body.l` | Instrument Sans 400 | 17 / 25 | Primary reading, chat |
| `type.body` | Instrument Sans 400 | 15 / 22 | Standard |
| `type.label` | Instrument Sans 500 | 13 / 18 | Buttons, chips, tabs |
| `type.caption` | Instrument Sans 500 | 11.5 / 16 | Metadata. **Floor — nothing smaller** |

### 3.3 Rules

- Display is **never** used below 24 pt; small serif at high contrast fails on dark grounds.
- Tracking: display −1.5%, text 0, `type.caption` +1%.
- Game prompt is `type.display.m` with a **character budget per game**, set from the fr-CA length
  (`M2-Game-Visual-Language.md` §5).
- **Dynamic Type to 200%.** Display steps down to `type.title` metrics beyond 150% rather than
  wrapping to five lines. Text scales linearly. `type.caption` never scales below its floor.
- fr-CA: `type.label` may step down one size at the smallest supported width; it may **never**
  truncate (`M2-Accessibility-Localization-Platform.md` §3).

---

## 4. Shape

The anti-boxes rule, made concrete. **Three shape roles. There is no general-purpose card.**

| Role | Radius | What qualifies |
|---|---|---|
| **Bleed** | `0` | Photography, game stages, anything that reaches a screen edge. The default for media |
| **Pill** | `height / 2` | Anything interactive that floats: buttons, chips, toggles, the availability control |
| **Object** | `radius.object` = 20 | Only where the content *is* a discrete physical thing: a playing card, a venue, a date plan, a message bubble (asymmetric, see below) |

| Token | pt |
|---|---|
| `radius.object` | 20 |
| `radius.sheet` | 28 (top corners only) |
| `radius.media.inset` | 12 (media that is deliberately inset, e.g. a photo thumbnail in a list) |

**Message bubbles** use asymmetric radii — 20 / 20 / 20 / 4 — so the tail indicates the speaker
without a pointer graphic.

**Forbidden:** a 12 pt radius rectangle with a 1 pt border used to group unrelated content. If
content needs grouping, use light (`scrim.stage`), proximity (`space.*`) or a single hairline
where a real edge exists.

---

## 5. Elevation and material

### 5.1 Depth by light, not shadow

No drop shadows in dark mode. Four depth levels, expressed as light behaviour:

| Token | Device | Reads as |
|---|---|---|
| `depth.0` | `ground.0`, no light | Behind everything |
| `depth.1` | `ground.1` | The app surface |
| `depth.2` | `ground.2` + `scrim.stage` at 8% | A lit plane |
| `depth.3` | `ground.3` + hairline `ink.faint` at 8% + receding layer blurred 12 | Floating |

In daylight mode `depth.2` and `depth.3` add a soft warm shadow — `#5A4A3A` at 10%, y+6, blur 20 —
because on a light ground shadow is the honest depth cue.

### 5.2 Material (translucency)

Used in exactly **three** places. Everywhere else is opaque.

| Where | Spec |
|---|---|
| In-game chat drawer | blur 24, saturate 1.35, `ground.3` at 72% |
| Sheet over a live game session | blur 32, saturate 1.2, `ground.2` at 78% |
| Overlaid controls on full-bleed media | blur 16, saturate 1.1, `ground.0` at 40%, **plus** `scrim.top` |

**Never translucent:** anything carrying body text over photography, any consent surface, any
blocking interstitial. Translucency makes contrast content-dependent, and a consent notice whose
legibility depends on the photo behind it is not a consent notice.

Android fallback: where blur is unavailable or costly, substitute `ground.3` at 94% opacity. The
layout does not change.

---

## 6. Iconography

| Property | Value |
|---|---|
| Grid | 24 × 24, 1.5 pt live area inset |
| Stroke | 1.5 pt, round cap, round join |
| Corner | 2 pt internal radius |
| Construction | Geometric, single weight, no fills except where a glyph is inherently solid |
| Sizes | 20 (inline), 24 (standard), 32 (prominent), 44 (touch target minimum, icon may be smaller inside it) |
| Colour | `ink.mid` default, `ink.hi` active, `accent.ember` only for a primary action |

**Never emoji.** Not in UI, not in reactions, not as a game affordance. In-game reactions use a
bespoke set drawn to the icon system.

**Game glyphs.** Each of the five games has one signature object glyph — split, flag, mirror,
card, balance — used in the catalog, the lobby and notifications so a game is identifiable before
its name is read (`M2-Game-Visual-Language.md`).

**Tab bar:** icon plus localised label, label permitted to step down one size in fr-CA (D-UX-03).

---

## 7. Photography and profile media

M2 deliverable **8**.

| Rule | Why |
|---|---|
| **Full-bleed by default**, `radius 0`, reaching screen edges | FDD 6; the primary anti-card device |
| Warm grade: +4 warmth, −6 saturation, lifted blacks to `#17141A` | Unifies wildly inconsistent user photos into one product |
| `scrim.text.dark` beneath any overlaid text; never text on raw media | Guarantees contrast independent of the photo |
| Photo story paging: horizontal, full-bleed, progress as hairline segments at the top, not dots | Dots read as a carousel widget; hairlines read as film |
| Faces: crop to upper-third rule of thirds; never centre-crop a portrait | Centre-cropping decapitates in list views |
| Inset thumbnails: `radius.media.inset`, 1 pt `ink.faint` hairline | The one place media gets a radius |
| No filters offered to users | A dating product that lets people restyle their face undermines its own verification badge |
| Moderation-pending media: `ground.2` with a centred `type.caption` label, never a greyed photo | A greyed photo looks like a load failure |

---

## 8. Token naming

`category.role.variant` — lower case, dot-separated: `ground.1`, `ink.hi`,
`accent.ember.text`, `light.rose`, `scrim.text.dark`, `space.4`, `type.display.l`,
`radius.object`, `depth.2`, `motion.reveal`.

Theme is **not** in the token name. `ink.hi` resolves per mode. A token named
`ink.hi.dark` would force every consumer to know the mode, which is how a two-theme system
becomes two codebases.

---

## 9. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M2-05 | Display typeface: **Fraunces** | Yes. Variable, optically sized, distinctive, open-licensed |
| D-M2-06 | Text typeface: **Instrument Sans** | Yes. Open-licensed, strong diacritics |
| D-M2-07 | Single accent family (no secondary hue) | Yes. A second accent is how restraint is lost |
| D-M2-08 | Three shape roles, no general-purpose card | **Yes — this is the load-bearing anti-boxes rule** |
| D-M2-09 | `accent.gold` for chemistry score only | Yes, and never as a lone state signal |

---

## 10. Status

M2 deliverable 2 of 9. **APPROVED, frozen.**
