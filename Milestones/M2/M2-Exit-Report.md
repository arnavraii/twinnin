# M2 — Exit Report

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED 2026-10-15 — M2 COMPLETE, baseline frozen** | 2026-10-15 | Product owner |

M2 — Brand + Visual Design System. Returns against all 24 required deliverables and the eight
required exit outputs.

**Visual references: https://claude.ai/artifact/E841nTafzxEL7rTgCiPLXQ** — 17 boards. Private;
nobody else can open it until shared from the page's Share menu.

> **M2 APPROVED / COMPLETE 2026-10-15. Baseline frozen.** Nocturne is the primary direction.
> Warm Analog is retained only as a documented secondary reference and fallback. **Luminous Depth
> is rejected.** One binding principle was added: **Nocturne ≠ dark everywhere** (D-M2-38) —
> the daylight system is first-class, M3 chooses treatment by context, and the product must not
> collapse into black backgrounds with ember buttons. D-M2-37 modified: naming no longer blocks
> M3 product design; a temporary internal wordmark is used, and final logo, splash and store
> assets stay blocked pending clearance. Active milestone advanced to **M3 — High-Fidelity Core
> Screens**.

---

## 1. Visual direction options

Three complete, buildable systems. They differ in their **structuring device** — what organises a
screen when bordered boxes are forbidden. Boards: `A-Nocturne`, `B-WarmAnalog`, `C-LuminousDepth`.

| | **A — Nocturne** | **B — Warm Analog** | **C — Luminous Depth** |
|---|---|---|---|
| Device | **Light** — pooling, falloff, scrim | **Paper and ink** — texture, rules, asymmetry | **Depth** — translucency, blur, parallax |
| Ground | Warm near-black | Warm off-white | Mid-dark gradient field |
| Games | Lit stages | Printed boards | Volumetric scenes |
| Intensity mechanic | Light temperature and pool radius | Ink saturation | Hue rotation and depth compression |
| Strength | Reveal is native to the system | Most distinctive; kindest to accessibility | Most obviously "game" |
| Risk | Crowded category choice; execution carries it | Fights the premium-game promise | **Contrast becomes content-dependent** |

---

## 2. Recommended direction

> ## Direction A — Nocturne

**The deciding argument: Nocturne's structuring device and the product's core moment are the same
thing.** The value lands at the reveal — two answers in one pool of light. In B a reveal is a
layout change; in C a depth change; in A a lighting change, which is what a reveal actually is.

Second, it is the only direction where the boxes-and-borders failure is **structurally
unavailable**. If hierarchy comes from light and scrim, an implementer cannot satisfy the spec
with a stack of bordered rectangles — the system has no border token, no card component and no
neutral grey surface to put one on. That is a stronger guarantee than an anti-pattern document,
though we wrote one too.

Third, light temperature carries escalating intimacy without a single explicit image or word,
which is exactly what the M0 §4.2 content boundary needs from a consent-bearing mechanic.

**What I am accepting.** Dark-first is crowded, so execution carries the distinctiveness — a
disciplined serif and one restrained accent keep it from reading as nightclub. Photography scrims
must be systematic. Daylight mode is real design work, not a toggle.

**B is retained as the documented fallback** if M3 hits accessibility trouble; its tokens are a
light-ground inversion of the same type and spacing system, so the rework is small. **I would not
switch to C at any point** — its accessibility and performance risks are the ones that bite late.

---

## 3. Design tokens

Full specification in `M2-Design-Tokens.md`. Boards: `T-Color`, `T-TypeShape`.

| Family | Summary |
|---|---|
| Ground | 4 steps, dark and daylight. Each step is a *light level*, not a card background |
| Ink | 4 steps; `ink.lo` is the text floor at 4.6 : 1 |
| Accent | **One warm family.** `accent.ember`, `accent.ember.text`, `accent.ember.deep`, `accent.gold` |
| Intensity light | 5 hues carrying escalation, paired with pool radius and an explicit label |
| Scrim | 5 tokens — the system's most-used family; how media carries text without a card |
| Space | 4 pt base, 10 named steps, 16 pt gutter |
| Type | **Fraunces** display + **Instrument Sans** text; 8 steps, 11.5 pt floor |
| Shape | **Three roles only: bleed `0`, pill `height/2`, object `20`.** No general-purpose card |
| Depth | 4 levels by light, not shadow. No drop shadows in dark mode |
| Material | Translucency in exactly 3 places; never behind body text, consent copy or an interstitial |
| Motion | 6 durations (90–720 ms), 4 easings. No spring, no bounce, no overshoot |
| Haptic / sound | 4 haptics, 7 sounds. Diegetic, never interface beeps |

**31 components** specified with states, tokens, localization and accessibility obligations
(`M2-Component-Spec.md`) — the contract M3 designs against.

---

## 4. Representative screen concepts

Boards: `S-Discover`, `S-Profile`, `S-Chat`, `S-Date`. Each demonstrates a different
anti-card device.

| Screen | Structuring device |
|---|---|
| **Discover** | A full-bleed window with a scrim and three floating pills. Not a card stack — a card implies a deck to be dispatched, which is the posture the brand rejects |
| **Profile** | An alternating rhythm of full-bleed media and lit text passages. Never two text blocks consecutively, because consecutive blocks need containers to separate them |
| **Chat** | The only bubbles in the product, with an asymmetric tail corner. **Not colour-coded by sender** — position and tail carry it |
| **Date confirmed** | The one place the product uses discrete objects, because a date plan genuinely is one. Shows the new multi-option voting model from CR-007 C-3 |

---

## 5. Game visual concepts

Boards: `G-WouldYouRather`, `G-Flags`, `G-GuessMe`, `G-Cards`, `G-Balance`, plus `Intensity`.

Each game differs on **all four axes**, which is the enforceable form of FDD 5.7:

| Game | Composition | Gesture | Material | Reveal path |
|---|---|---|---|---|
| Would You Rather | Vertical diptych | Tap / swipe the seam | Hard light | Inward, horizontal |
| Red / Green Flag | Single spot, objects at base | Drag and release | Fabric | Upward, both sides |
| Guess Me | Mirrored, asymmetric light | Drag across the mirror | Glass | Rising from behind |
| Chemistry Cards | Centred deck and fan | Flip and pass | Card stock | Turning in place |
| Who Is More Likely | Horizontal beam | Push along an axis | Mass | Rotational |

No two share a row. **The shipping test:** silhouette, gesture, material, reveal — all four must
pass, or the game does not ship.

**Intensity progression:** as intimacy rises the world gets smaller and warmer — the pool closes
from 86% to 46%, the surround darkens, the light warms from cool moonlight to deep ember, the
type draws tighter. Nothing becomes explicit; the attention narrows.

---

## 6. Accessibility and localization validation

Full results in `M2-Accessibility-Localization-Platform.md` §6.

| Check | Result |
|---|---|
| Dark-mode text tokens ≥ 4.5 : 1 on permitted grounds | **Pass** — two pairing constraints found |
| Daylight text tokens ≥ 4.5 : 1 | **Pass** — `accent.ember` restricted for text |
| Text over photography has guaranteed contrast | **Pass** — scrim tokens make it image-independent |
| Every state has a non-colour signal | **Pass** — 10 states audited |
| Red/Green Flag playable in greyscale | **Pass by design** — shape is the primary signal |
| Dynamic Type to 200% without truncation | **Pass by rule**; verified against real screens in M3 |
| Reduce Motion preserves every state change | **Pass** |
| Game surfaces have screen-reader semantics | **Specified**; verified in M4 |
| fr-CA expansion absorbed without truncation | **Specified**; needs real copy in M3 |

**Two findings worth your attention.** `accent.ember` measures 4.7 : 1 — it passes, but that
margin is too thin to spend on body text, so it is restricted to fills, icons and text ≥ 24 pt,
with `accent.ember.text` for anything smaller. And `ink.lo` fails on `ground.3` in both modes, so
tertiary text on the highest plane must use `ink.mid`. Both are now token pairing constraints
rather than per-screen judgement.

Two checks are specified-but-unverified by nature: fr-CA layout needs real translated copy (M3,
after the approved sample) and game screen-reader behaviour needs a built renderer (M4). Both are
recorded as M3/M4 exit obligations rather than closed here.

---

## 7. Decisions requiring approval

37 decisions, D-M2-01 to D-M2-37, across the eight documents. The ten that matter most:

| # | Decision | Recommendation |
|---|---|---|
| D-M2-01 | Visual direction | **Nocturne** |
| D-M2-02 | Both dark and daylight at MVP | Yes — a dating app is used outdoors |
| D-M2-03/05/06 | Fraunces + Instrument Sans | Yes |
| D-M2-08 | **Three shape roles, no general-purpose card** | **Yes — the load-bearing anti-boxes rule** |
| D-M2-10 | **Mismatch gets no negative treatment** | **Yes — the strongest recommendation here** |
| D-M2-15 | Four axes of distinctness gate game shipping | Yes |
| D-M2-18 | Red/Green Flag: shape first, colour third | **Yes — mandatory** |
| D-M2-20 | Discover is a full-bleed window | Yes |
| D-M2-28 | The anti-divergence rule for iOS/Android | Yes — what stops one brand becoming two |
| D-M2-31 | **No gamification layer** — no streaks, XP, trophies | **Yes** |
| D-M2-37 | **Settle the product name before M3** | **Yes — the one blocker on M3** |

**On D-M2-10:** a mismatch must get no red, no shake, no error sound, no ✗. Different answers are
the interesting part of a compatibility game. Punishing disagreement would teach users to answer
strategically rather than honestly, which destroys the signal the chemistry score is built on.
This is the recommendation I would least want overturned.

**On D-M2-31:** gamification would reward volume over attention — and worse, it would make
declining an escalation feel like losing points, which corrupts a consent mechanism.

---

## 8. M2 exit criteria

All 24 required deliverables:

| # | Deliverable | Where | Status |
|---|---|---|---|
| 1 | Brand personality and emotional direction | Brand §2 | **Met** |
| 2 | Primary and secondary visual directions | Brand §3; 3 boards | **Met** |
| 3 | Colour system, light and dark | Tokens §1; `T-Color` | **Met** |
| 4 | Typography hierarchy | Tokens §3; `T-TypeShape` | **Met** |
| 5 | Spacing / grid system | Tokens §2 | **Met** |
| 6 | Shape / corner / elevation / glass / material | Tokens §4–5 | **Met** |
| 7 | Iconography system | Tokens §6 | **Met** (system specified; glyphs drawn in M3) |
| 8 | Photography / profile-image treatment | Tokens §7 | **Met** |
| 9 | Motion principles | Motion §1–2 | **Met** |
| 10 | Haptic and sound principles | Motion §5–6 | **Met** |
| 11 | Dating profile visual language | Surface §2; `S-Profile` | **Met** |
| 12 | Discover visual language | Surface §1; `S-Discover` | **Met** |
| 13 | Connections / chat visual language | Surface §3; `S-Chat` | **Met** |
| 14 | Date-planning visual language | Surface §4; `S-Date` | **Met** |
| 15 | Game visual language | Game §1 | **Met** |
| 16 | Visual progression Icebreaker → Chemistry | Game §3; `Intensity` | **Met** |
| 17 | Game-specific identities, all five renderers | Game §2; 5 boards | **Met** |
| 18 | Choice / reveal / match / mismatch / score animation | Motion §3 | **Met** |
| 19 | Blocking-interstitial severity system | Surface §5 | **Met** |
| 20 | Accessibility rules | A11y §1–3 | **Met** |
| 21 | English / fr-CA expansion rules | A11y §4 | **Met** |
| 22 | iOS / Android adaptation, one brand | A11y §5 | **Met** |
| 23 | Component / token spec sufficient for M3 | Component Spec; 31 components | **Met** |
| 24 | Explicit anti-pattern section | Anti-Patterns; `AntiPatterns` board | **Met** |

**24 of 24 met.** Exit gate "design system approved" — artefacts delivered, approval outstanding.

---

## 9. Unresolved issues

| # | Issue | Owner | Blocking M3? |
|---|---|---|---|
| 1 | Final product name and brand mark | You | **No longer blocking** (D-M2-37 modified). M3 uses a temporary internal wordmark; final logo, splash and store assets remain blocked |
| 2 | Real fr-CA copy for layout verification | Translation sample (M0 D-f) | No — rules are specified |
| 3 | Icon glyphs not drawn | M3 | No — system specified |
| 4 | Reaction set, sound assets | M4 | No |
| 5 | Photography grade LUT not built | M3 | No — grade specified numerically |
| 6 | Game screen-reader behaviour unverified | M4 | No |
| 7 | Dynamic Type at 200% unverified against real screens | M3 | No |

**Nothing now blocks M3.** Item 1 was unblocked at approval by permitting a temporary internal wordmark.

---

## 10. Recommendation

**M2 was approved on 2026-10-15 with Nocturne. The recommendation below is retained as the
record of what was put forward.**

**M2 is ready for approval. I recommend approving it, with Nocturne as the direction.**

The system does what it was asked to do: it makes "generic boxes, borders and text" structurally
unavailable rather than merely discouraged. The three shape roles leave no general-purpose card to
reach for; depth is light rather than shadow, so there is nothing to put a border on; and the five
games are separated on four independent axes with a shipping test that can fail a renderer without
a debate about taste.

Two honest limits. **Nothing here has been built**, so the claims about performance, contrast on
real photography and fr-CA layout are specified rather than proven — M3 and M4 are where they get
tested, and §6 names which. And **dark-first is a crowded choice**; the distinctiveness lives in
execution — the serif, the single accent, the light discipline — which means M3's quality bar
matters more than usual.

**Before M3 starts, the product name has to be settled.** It is the one item that blocks work
rather than merely informing it.

---

## 11. Status

M2 deliverable 9 of 9. **M2 COMPLETE AND APPROVED, baseline frozen 2026-10-15.** Active
milestone advanced to M3 — High-Fidelity Core Screens.
