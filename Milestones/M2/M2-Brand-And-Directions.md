# M2 — Brand Personality & Visual Directions

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — Nocturne. Baseline frozen 2026-10-15** | 2026-10-15 | Product owner / Design |

> **APPROVED 2026-10-15.** **A — Nocturne** is the primary visual direction. **B — Warm Analog**
> is retained only as a documented secondary reference and fallback. **C — Luminous Depth is
> rejected** as a product direction and is not to be revisited.
>
> One binding principle was added at approval and governs M3 onward: **Nocturne ≠ dark
> everywhere** — see §4.1.

M2 deliverables **1** (brand personality and emotional direction) and **2** (primary and
secondary visual directions).

Visual references: **https://claude.ai/artifact/E841nTafzxEL7rTgCiPLXQ**

---

## 1. What the visual system has to do

Not a mood board exercise. The system has five jobs, each traceable to a frozen requirement, and
each direction below is judged against them.

| # | Job | Source |
|---|---|---|
| J-a | Make a two-player game feel like a **premium mobile game**, not a questionnaire | FDD 1, 6 |
| J-b | Make **five games visually distinct** so they cannot collapse into one renderer | FDD 5.7 |
| J-c | Carry **escalating intimacy** (Icebreaker → Chemistry) without crudeness or store risk | FDD 5.9, M0 §4.2 |
| J-d | Support **full-bleed photography** and layered depth, not bordered cards | FDD 6 |
| J-e | Stay **legible and accessible** in two languages and at 200% text | M0 §8.4, FDD 6 |

And one negative job, which the product owner has raised three times and which the anti-pattern
document enforces: **J-f — never look like boxes, borders and text.**

---

## 2. Brand personality

### 2.1 The positioning problem

This product sits between two unattractive poles. One is the swipe-volume marketplace — efficient,
transactional, visually loud. The other is the earnest relationship app — tasteful, safe, and
quietly boring. Narrate is neither: its claim is that **you find out whether you like someone by
playing with them.** Play is the mechanism and intimacy is the outcome.

That gives the brand a specific emotional job: it must feel like **an invitation to play that a
grown adult would not be embarrassed to accept.** Playful without being juvenile; intimate without
being explicit; premium without being cold.

### 2.2 Personality

| Trait | Means | Does not mean |
|---|---|---|
| **Warm** | Human, inviting, lit from within | Soft, pastel, wellness-adjacent |
| **Composed** | Confident, unhurried, well-made | Austere, corporate, minimal-for-its-own-sake |
| **Playful** | Tactile, surprising, willing to delight | Cartoonish, emoji-led, gamified with badges |
| **Candid** | Says what it means; consent language is plain | Blunt, clinical, or coy |
| **Intimate** | Feels like low light and close attention | Sexual, suggestive in imagery, or voyeuristic |

### 2.3 Emotional arc

The system should move the user through four emotional registers, and the visual language has to
support all four without feeling like four different products:

```
curiosity   →   amusement   →   recognition   →   anticipation
(Discover)      (early game)    (reveal / score)   (connection, date)
```

**Recognition is the pivotal moment** — the beat where two answers land side by side and something
true is revealed. The whole visual system should be built to make that moment land, because it is
the product's actual value. A system optimised for the feed instead of for the reveal would be
optimised for the wrong thing.

### 2.4 Voice, in one line each

- **Interface:** plain, warm, second person. "Keep talking?" not "Proceed to connection."
- **Consent:** unambiguous and non-persuasive. Never nudges toward yes.
- **Refusal:** kind and final. "Narrate isn't in your area yet."
- **Game:** light, curious, a little arch. Never innuendo-by-default.

---

## 3. The three directions

Each is a complete, buildable system — not a theme. They differ in their **structuring device**:
what organises the screen when you are not allowed to use bordered boxes.

| | Direction A — **Nocturne** | Direction B — **Warm Analog** | Direction C — **Luminous Depth** |
|---|---|---|---|
| Structuring device | **Light** — pooling, falloff, scrim | **Paper and ink** — texture, rule lines, asymmetry | **Depth** — translucency, blur, parallax |
| Ground | Near-black, warm-biased | Warm off-white | Mid-dark desaturated gradient field |
| Accent | Ember / coral-amber | Terracotta + deep ink | Duotone pair that shifts with intensity |
| Display type | High-contrast serif | Humanist serif | Geometric sans, optical sizing |
| Photography | Full-bleed, graded warm, scrim-lit | Warm, generous margins, editorial crop | Full-bleed behind translucent layers |
| Game surfaces | **Lit stages** — content emerges from darkness | **Printed boards** — flat, textured, risograph | **Volumetric scenes** — depth of field |
| Intensity mechanic | Light temperature and pooling tighten | Ink saturation and paper warmth deepen | Duotone hue rotation and depth compression |
| Feels like | Late evening, a theatre, close attention | A good magazine, a Sunday, warmth | A modern game, tactile, dimensional |

### 3.1 Direction A — Nocturne

A warm near-black ground. Nothing is contained by a border; things are **revealed by light**. A
single warm light source per surface establishes hierarchy — the thing that matters is the thing
that is lit. Photography runs full-bleed with gradient scrims rather than sitting in cards.
Display type is a high-contrast serif with a little warmth in its curves, set large and tight.

Game surfaces are **lit stages**: the prompt is lit, the options are lit, the surroundings fall
away into the ground. The reveal is a lighting change — two answers come up into the same pool of
light.

**Why it serves the jobs.** It is the only one of the three whose structuring device *is* the
reveal mechanic (J-a, and especially the recognition beat in §2.3). Full-bleed photography needs no
container at all (J-d). Light temperature is a continuous, non-verbal escalation signal that never
has to say anything explicit (J-c). And because hierarchy comes from light rather than containers,
the boxes-and-borders failure mode is structurally unavailable (J-f).

**Risks, honestly.** Dark-first is a crowded choice in this category and can read "nightclub" if
the accent goes neon. Contrast management on photography requires disciplined scrims or text
fails. And a genuine light mode must be designed as *daylight*, not an inversion — an inverted
dark theme always looks wrong.

### 3.2 Direction B — Warm Analog

A warm off-white ground with deep ink and terracotta. Structure comes from **typography and
asymmetry** — editorial layout, hairline rules, generous and uneven margins. Photography is warmly
graded and deliberately framed with air around it. Game surfaces are **printed boards**: flat
shapes, slight paper texture, hand-feeling marks, risograph-adjacent registration offsets.

**Why it serves the jobs.** It is the furthest from the category's visual defaults, so it would be
immediately distinctive. It is the kindest to accessibility — light ground, high-contrast ink, no
translucency (J-e). It reads as grown-up and non-transactional, which suits the positioning.

**Risks.** It fights J-a. "Premium mobile game" and "nice magazine" are different promises, and
printed-board game surfaces risk looking like a pleasant quiz rather than something you would
replay. The intensity mechanic is the weakest of the three: ink saturation on paper does not carry
escalating intimacy nearly as legibly as light temperature does. And warm off-white plus terracotta
is close to the current wellness-app centre of gravity, so "distinctive" could decay into
"familiar" within a year.

### 3.3 Direction C — Luminous Depth

A mid-dark desaturated ground with a slow gradient field. Structure comes from **layered
translucent material** — content sits on planes at different depths, with blur, saturation shift
and parallax doing the work borders would otherwise do. Games are volumetric scenes with real
depth of field.

**Why it serves the jobs.** The most contemporary and the most obviously "game". Depth gives each
of the five games a distinct spatial signature cheaply (J-b). Parallax and depth compression are
a strong, physical escalation mechanic (J-c).

**Risks, and they are the largest of the three.** Translucency over photography is an
accessibility minefield — contrast becomes content-dependent, which means it cannot be guaranteed
(J-e, hard fail risk). It is the heaviest to render, and blur on mid-range Android is where
frame-rate problems live. It is also the most fashion-bound: layered-glass is a 2020s signature
and will date, which matters for a product whose schedule puts launch 33–50 weeks out. And it is
the direction most likely to drift into generic glassmorphism, which is a different flavour of the
same failure the product owner is trying to avoid.

---

## 4. Recommendation

> ## Recommend Direction A — Nocturne

**The deciding argument is that Nocturne's structuring device and the product's core moment are
the same thing.** The product's value lands at the reveal — two answers in one pool of light. A
system where light *is* the hierarchy makes that beat native rather than decorative. In B the
reveal is a layout change; in C it is a depth change; in A it is a lighting change, which is what
a reveal actually is.

Second: it is the only direction where the boxes-and-borders failure is **structurally
unavailable** rather than merely discouraged. If hierarchy comes from light and scrim, a designer
or a coding agent cannot satisfy the spec with a stack of bordered rounded rectangles — the system
has no borders to reach for. That is a stronger guarantee than an anti-pattern document, though we
are writing one of those too.

Third, it carries intensity escalation better than either alternative, and escalation is a
consent-bearing mechanic, not an aesthetic one. Light temperature moving from cool moonlight to
deep ember says "this is getting warmer" without a single explicit image or word — which is exactly
what M0 §4.2's content boundary needs.

**What I am accepting by recommending it.** Dark-first is the crowded choice, so the execution has
to carry the distinctiveness; a disciplined serif and a restrained single-accent palette are what
keep it from reading as nightclub. Photography scrims must be systematic, not per-screen
judgement. And light mode is real design work, not a toggle — §5.

**Where B wins and it is close:** accessibility and longevity. If contrast or Dynamic Type
compliance proves harder than expected in M3, B is the fallback with the least rework, because its
tokens are a light-ground inversion of the same type and spacing system. I would not switch to C
at any point; its accessibility and performance risks are the ones that bite late.

### 4.1 BINDING — Nocturne is not dark everywhere

> Added at M2 approval. Governs M3 and every milestone after it.

**The daylight system is a first-class part of the product, not a fallback theme.** M3 chooses
light, neutral or dark treatment **by context**, and does not force every surface onto
`ground.0`.

| Where Nocturne's darkest expression belongs | Where brighter treatment is evaluated first |
|---|---|
| Game stages, reveals, chemistry moments, calls | Discovery and profiles |
| | Utility, account and settings surfaces |
| | Date planning |

**The failure this prevents:** the product collapsing into black backgrounds with ember buttons.
That is a real risk of a dark-first system and it is now a named defect, not a matter of taste.

**Variation must come from** photography, typography, whitespace, scale, lighting, motion,
composition and game-specific material — **not** from adding accent colour. Operationalised as a
surface luminance map and a set of variation levers in `M3-Surface-Luminance-Strategy.md`, with
two hard rules: no surface outside the theatre class may use `ground.0` in dark mode, and at most
one accent-filled element per screen.

---

## 5. Light and dark

Nocturne is **dark-first with a designed daylight mode**, not a theme toggle.

| | Dark (primary) | Light (daylight) |
|---|---|---|
| Ground | Warm near-black | Warm bone, not white |
| Hierarchy device | Light pooling out of darkness | Shadow and warmth pooling into paper |
| Photography | Scrim darkens toward text | Scrim warms and lifts toward text |
| Accent | Ember, used sparingly | Ember deepened for contrast on light ground |
| Game stages | Lit from a point source | Lit from a broad window |

The rule that keeps them one brand: **the light source does not move.** Each surface has the same
notional light position and direction in both modes; only the ground and the falloff invert. That
is why they will read as one product rather than two themes.

---

## 6. What this direction forbids

Carried into `M2-Anti-Patterns.md` as enforceable rules:

- No bordered container used for grouping. Grouping is done by light, proximity and scrim.
- No drop shadows on dark surfaces. Depth is light falloff and blur.
- No uniform corner radius applied to everything. Three shape roles only (§`M2-Design-Tokens.md`).
- No neon, no saturated secondary accents. One warm accent family.
- No emoji in product UI or as iconography.
- No gradient wash used decoratively. Gradients are scrims and light falloff only, and they have a direction and a reason.

---

## 7. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M2-01 | Visual direction | **Nocturne (A)** — **APPROVED** |
| D-M2-02 | Dark-first with designed daylight mode, or dark-only at MVP | **Both modes at MVP.** Dark-only would be cheaper, but a dating app is used outdoors in daylight, and photography-forward surfaces in a dark UI at midday is a real legibility problem |
| D-M2-03 | Display typeface | **Fraunces** — variable, optical sizing, warmth in its curves, not a category default. Alternatives in `M2-Design-Tokens.md` §3 |
| D-M2-04 | Keep B as the documented fallback if M3 hits accessibility trouble | **APPROVED** — B is a secondary reference and fallback only |
| D-M2-38 | **Nocturne ≠ dark everywhere** (§4.1) | **APPROVED at M2 sign-off.** Binding on M3 onward |
| — | C — Luminous Depth | **REJECTED** as a product direction |

---

## 8. Status

M2 deliverable 1 of 9. **APPROVED, frozen.**
