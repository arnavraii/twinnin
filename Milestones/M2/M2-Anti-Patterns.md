# M2 — Anti-Patterns: What Must Not Be Built

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — frozen with M2** | 2026-10-15 | Design / Engineering / coding agents |

M2 deliverable **24**. This document exists because the failure mode is specific and named: a
requirements document becomes "generic boxes, borders and text" when an implementer satisfies each
requirement with the cheapest available container.

Each rule below is phrased so a reviewer can fail a screen against it without a debate about
taste. **Every rule has a "build this instead."**

---

## 1. The five named anti-patterns

### AP-1 — Generic stacked cards

**Forbidden:** a vertical list of equal-weight rounded rectangles on a contrasting ground, each
holding mixed content.

Why it is wrong here: it flattens hierarchy — a person, a game, a date and a notice all become the
same object. It is also the Discover failure in particular: a card implies a deck to be dispatched
(`M2-Surface-Language.md` §1).

**Build instead:** full-bleed media with a scrim; or a continuous rhythm separated by `space.*` of
ground; or — where the content genuinely *is* one discrete thing — a single `radius.object`
surface. Discrete objects in this product are exactly four: a playing card, a venue, a date option,
a message bubble.

**Review test:** if two adjacent surfaces have the same radius and background and contain
different kinds of content, fail.

---

### AP-2 — Excessive bordered containers

**Forbidden:** a 1 pt border used to group content. Any border whose only job is to say "these
things belong together."

**Build instead:** grouping by **light** (`scrim.stage`), **proximity** (`space.*`), or
**rhythm** (alternating media and text). A hairline is permitted only where a real edge exists —
the top of a sheet, the boundary of an inset thumbnail, a selected-state indicator.

**Review test:** count the borders on a screen. More than one, and each must be defended as a real
edge. In dark mode, remember there are **no drop shadows** either — depth is light falloff
(`M2-Design-Tokens.md` §5.1).

---

### AP-3 — Repetitive rounded rectangles

**Forbidden:** one corner radius applied to everything, so every element is the same soft
rectangle at a different size.

**Build instead:** the **three shape roles** (`M2-Design-Tokens.md` §4) — `0` for bleed,
`height/2` for pills, `radius.object` 20 for genuine objects. These are not stylistic preferences;
they are semantic. A radius states what kind of thing something is.

**Review test:** list every distinct radius on the screen. More than two (plus sheet corners), and
the shape system has been ignored.

---

### AP-4 — Form-like game screens

**Forbidden, and this is the most important rule in the document:** a game round rendered as a
question with answer rows beneath it.

Specifically forbidden in any game surface:
- a question label above a vertical list of tappable options;
- radio buttons, checkboxes, or any control that reads as a form input;
- a "Next" or "Submit" button advancing the round;
- a progress bar as the primary indicator of position;
- a card containing the question.

**Build instead:** the stage (`M2-Game-Visual-Language.md` §1) — a dark surround, one light source,
and **objects in that light** that are manipulated by a game-specific gesture. The prompt is lit
text in a text safe area, not a label. The round advances from the game's own mechanic, not from a
button.

**Review test:** remove all text and render in black and white. If the result is indistinguishable
from a settings screen, the game has not been designed. If it is indistinguishable from the other
four games, see AP-5.

---

### AP-5 — Visually identical game renderers

**Forbidden:** five games sharing one layout with different copy, colours or icons.

**Build instead:** each game differs on **all four axes of distinctness** —
composition, primary gesture, signature material, reveal path
(`M2-Game-Visual-Language.md` §2.6).

**Review test — the four tests, all of which must pass:**

1. **Silhouette.** Text removed, black and white: is the game identifiable from composition alone?
2. **Gesture.** Is the primary gesture different from the other four?
3. **Material.** Would the objects make a different sound if dropped?
4. **Reveal.** Do the two answers arrive along a different path?

A game that fails any of the four does not ship. This is the enforceable form of FDD 5.7.

---

## 2. Further anti-patterns specific to this product

| # | Forbidden | Build instead | Why |
|---|---|---|---|
| AP-6 | Emoji as iconography, reactions or affordances | The icon system; a bespoke reaction set drawn to it | Emoji render differently per platform and font version, cannot be styled, and read as juvenile in an adults-only product |
| AP-7 | Decorative gradient washes | Gradients only as **scrims and light falloff**, with a direction and a reason | A gradient with no light source is noise |
| AP-8 | Red, shake, error sound or ✗ on a game mismatch | Lateral separation, steady light, `haptic.light` | Punishing disagreement makes users answer strategically and destroys the chemistry signal (`M2-Motion-Haptics-Sound.md` §3.4) |
| AP-9 | A progress bar or spinner while waiting on another player | The breathing light beat plus their avatar | We cannot know how long a human takes; a stalled bar is worse than honest light |
| AP-10 | A "waiting for them to accept" state on an escalation or Keep Talking decision | Nothing. The light holds, identical to a level never offered | The state's **duration** leaks the private answer (FDD 5.9) |
| AP-11 | Coloured chat bubbles by sender | Position plus asymmetric tail corner | The most dated pattern in messaging |
| AP-12 | Dots as a photo-story indicator | Hairline segments | Dots read as a marketing carousel; segments read as film |
| AP-13 | Greying out a photo pending moderation | `ground.2` with a `type.caption` label | A greyed photo looks like a load failure |
| AP-14 | Translucency behind body text, consent copy or any interstitial | Opaque `ground.*` | Translucency makes contrast content-dependent; a consent notice whose legibility depends on the photo behind it is not a consent notice |
| AP-15 | Centring everything | A deliberate rhythm; leading-edge alignment for text | Centred layouts have no hierarchy and no reading line |
| AP-16 | Intensity level shown as a coloured badge, pip row or progress bar | Light hue, pool radius, plus the text label | Escalation is a felt state, not a score |
| AP-17 | Streaks, XP, levels, trophies, leaderboards | The chemistry result and nothing else | Gamification rewards volume; this product rewards attention. It would also make declining an escalation feel like losing points |
| AP-18 | A full-screen interstitial designed one-off | The severity system (`M2-Surface-Language.md` §5) | Ten one-off takeovers is ten tones of voice |
| AP-19 | Spring, bounce or overshoot curves | `ease.settle` — long tail, no overshoot | Bounce reads cartoon; weight reads premium |
| AP-20 | A second accent hue competing with ember | One warm accent family | A second accent is how a restrained palette becomes loud |
| AP-21 | Ellipsis on a title, action, taxonomy label, error or safety message | Wrap to two lines; rename the content if it still does not fit | Truncating a safety message is a safety defect, not a layout compromise |
| AP-22 | Face filters or beautification on profile photos | No filters at all | A product that lets people restyle their face undermines its own verification badge |

---

## 3. The structural guarantee

The reason the chosen direction is enforceable rather than merely aspirational: **Nocturne has no
borders to reach for.** Hierarchy comes from light, scrim and rhythm. An implementer who tries to
satisfy a grouping requirement with a bordered card finds that the system supplies no border token,
no card component and no neutral grey surface to put it on.

That is a stronger guarantee than this document. This document catches what gets through.

---

## 4. How this is enforced

| Stage | Mechanism |
|---|---|
| M3 design review | Every screen is failed against §1 and §2 before acceptance |
| M4 game review | The four distinctness tests, per game, before any implementation |
| M5 onward | `CLAUDE.md` carries the load-bearing rules so a coding agent cannot reintroduce them |
| Any milestone | A deviation needs a change request, not a judgement call |

### 4.1 The three tests, in one place

Printable, for design review:

1. **Black-and-white silhouette test.** Remove all text and colour. Is the screen still
   identifiable, and is its hierarchy still readable? (Catches AP-1 to AP-5, AP-15, AP-16.)
2. **Radius census.** Count distinct corner radii. More than two plus sheet corners fails.
   (Catches AP-3.)
3. **Border defence.** Every border must be named as a real edge. (Catches AP-2.)

---

## 5. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M2-30 | Adopt AP-1 to AP-22 as review-enforceable rules | Yes |
| D-M2-31 | **No gamification layer** — no streaks, XP, levels, trophies or leaderboards (AP-17) | **Yes.** It would reward volume over attention, and make declining an escalation feel like losing points |
| D-M2-32 | The four distinctness tests gate game shipping | Yes — this is the enforceable form of FDD 5.7 |
| D-M2-33 | Carry the load-bearing rules into `CLAUDE.md` for M5 onward | Yes |

---

## 6. Status

M2 deliverable 7 of 9. **APPROVED, frozen.**
