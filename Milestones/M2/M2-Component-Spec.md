# M2 — Component & Token Specification

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — frozen with M2** | 2026-10-15 | Design / Engineering |

M2 deliverable **23**: a component and token specification sufficient for M3 to produce
high-fidelity screens without inventing anything.

**31 components.** Each lists its states, its tokens and its localization and accessibility
obligations. Nothing here is code; it is the contract M3 designs against and M5 onward implements.

---

## 1. Token index

Defined in full in `M2-Design-Tokens.md`. Enumerated here so the component table can reference
them without ambiguity.

| Family | Tokens |
|---|---|
| Ground | `ground.0` `ground.1` `ground.2` `ground.3` |
| Ink | `ink.hi` `ink.mid` `ink.lo` `ink.faint` |
| Accent | `accent.ember` `accent.ember.text` `accent.ember.deep` `accent.gold` |
| Intensity light | `light.ice` `light.warm` `light.rose` `light.ember` `light.crimson` |
| Semantic | `state.success` `state.caution` `state.danger` `state.info` |
| Scrim | `scrim.text.dark` `scrim.text.light` `scrim.top` `scrim.stage` `scrim.vignette` |
| Space | `space.1` `2` `3` `4` `5` `6` `8` `10` `14` `18` |
| Type | `type.display.xl` `.l` `.m` · `type.title` · `type.body.l` `type.body` · `type.label` · `type.caption` |
| Radius | `0` · `height/2` · `radius.object` · `radius.sheet` · `radius.media.inset` |
| Depth | `depth.0` `1` `2` `3` |
| Motion | `motion.instant` `.micro` `.standard` `.transition` `.reveal` `.celebrate` |
| Easing | `ease.standard` `.settle` `.light` `.exit` |
| Haptic | `haptic.light` `.medium` `.success` `.heavy` |
| Sound | `sfx.select` `.lock` `.reveal` `.match` `.settle` `.score` `.connect` |

### 1.1 Pairing constraints — binding

| Constraint | Reason |
|---|---|
| `ink.lo` is **not permitted** on `ground.3` (either mode) | Fails 4.5 : 1 |
| `accent.ember` carries text only at **≥ 24 pt**; use `accent.ember.text` below | 4.7 : 1 is too thin a margin |
| Daylight mode uses `accent.ember.deep` for all accent text | `accent.ember` is 3.1 : 1 on light ground |
| Text over media always sits on a scrim token | Guarantees contrast independent of the image |
| Intensity light tokens never carry text and are never a lone state signal | WCAG 1.4.1 |
| No drop shadow in dark mode | Depth is light falloff |

---

## 2. Components

### 2.1 Action

| # | Component | States | Spec |
|---|---|---|---|
| C-01 | **Pill button, primary** | rest · press · loading · disabled | `height/2`, `accent.ember` fill, `ink.hi` label `type.label`. Press: scale 0.975 `motion.instant` + `haptic.light`. Min height 48, two-line capable, content-derived width |
| C-02 | **Pill button, secondary** | as above | 1 pt `ink.hi` hairline, transparent fill |
| C-03 | **Pill button, quiet** | as above | No border, `ink.mid` label |
| C-04 | **Paired action row** | — | Two C-01/C-02 at equal width, `space.2` gutter. **Must remain visually equal in both locales** — asymmetry would bias a consent decision |
| C-05 | **Floating action cluster** | — | `depth.3`, pills in a row over `scrim.top`. Used in Discover and on media surfaces |
| C-06 | **Icon button** | rest · press · active · disabled | 44 pt target, 24 pt glyph, `ink.mid` → `ink.hi` active. `aria-label` mandatory |

### 2.2 Input

| # | Component | States | Spec |
|---|---|---|---|
| C-07 | **Text field** | rest · focus · filled · error · disabled | `ground.2`, `radius.object`, 1 pt `ink.faint` hairline → `accent.ember` on focus. Label above in `type.label`. Error: `state.danger` hairline **plus** glyph **plus** text |
| C-08 | **Chip, selectable** | rest · selected · disabled | `height/2`, hairline `ink.faint` → `accent.ember` fill + check glyph when selected. **Wraps to rows; never truncates** |
| C-09 | **Chip grid** | — | Wrapping flow, `space.2` gutters. Never horizontal-scroll as the only affordance |
| C-10 | **Dual-range slider** | rest · dragging | Age range in the F1 preference surface. Track `ink.faint`, thumbs `accent.ember`, values `type.label` tabular |
| C-11 | **Single slider** | rest · dragging | Distance |
| C-12 | **Toggle** | off · on · disabled | Pill track, `ink.faint` → `accent.ember`. State announced, not colour-only |
| C-13 | **Single-select list** | rest · selected | Rows separated by ground, not dividers. Selected gains `accent.ember` hairline + check |
| C-14 | **Composer** | rest · focus · sending · offline | Pill input on `depth.3` + `accent.ember` send. Offline: queued indicator |

### 2.3 Media

| # | Component | States | Spec |
|---|---|---|---|
| C-15 | **Full-bleed media** | loading · loaded · error | `radius 0`, edge to edge, warm grade. `scrim.text.dark` beneath overlaid text. Loading: `ground.2` with a light pool, no spinner |
| C-16 | **Photo story** | — | Horizontal paging over C-15. Hairline segment indicators at top. **Never dots** |
| C-17 | **Inset thumbnail** | — | `radius.media.inset`, 1 pt `ink.faint`. The only media permitted a radius |
| C-18 | **Avatar** | rest · dimmed · present | Circle, 32 / 48 / 58 / 92. Dimmed = 40% for an absent or unconnected party |
| C-19 | **Photo grid cell** | empty · pending · approved · rejected | Profile build. Pending: `ground.2` + `type.caption` label, **never a greyed photo** |

### 2.4 Structure

| # | Component | States | Spec |
|---|---|---|---|
| C-20 | **Tab bar** | — | 4 items, icon + localised label. `type.label` may step down one size in fr-CA. Active: `ink.hi` + 2 pt top indicator. **Never truncate a label** |
| C-21 | **Screen header** | expanded · collapsed | `type.display.l` → `type.title` on scroll. No ellipsis on a title, ever |
| C-22 | **Lit text passage** | — | `ground.1`, `space.8` padding, soft top light pool. The profile's text block. **No border** |
| C-23 | **Object surface** | — | `ground.2`, `radius.object`. Permitted only for: a playing card, a venue, a date option, a message bubble |
| C-24 | **Sheet** | — | `radius.sheet` top corners, `depth.3`, drag handle, detents. **Never used for consent or legal commitment** |
| C-25 | **List row** | rest · press · unread | 72 pt, separated by `space.3` of ground. Unread: `accent.ember` dot + type weight step |

### 2.5 Feedback

| # | Component | States | Spec |
|---|---|---|---|
| C-26 | **Blocking interstitial** | severity 1 · 2 · 3 | Per `M2-Surface-Language.md` §5. One family, three severities |
| C-27 | **Toast** | info · success · caution | `ground.3`, `radius.object`, two-line minimum, **never truncated** |
| C-28 | **Inline error** | — | `state.danger` hairline + glyph + text. Retains user input |
| C-29 | **Empty state** | — | `ground.1`, centred light pool, `type.display.l` headline, **at least one onward route as a pill**. An empty state without a route is a defect |
| C-30 | **Offline banner** | — | Persistent, `ground.3`, `type.caption`. Per-surface degradation defined in `M1-State-Model.md` §4 |
| C-31 | **Waiting beat** | live · turn-based | Live: breathing light 100→88→100 over 2,400 ms + partner avatar at 40%. **No progress indicator.** Turn-based: static 55% |

---

## 3. Game components

Specified in `M2-Game-Visual-Language.md`. Listed so M3 knows what it does **not** own.

| Component | Owner | Note |
|---|---|---|
| Game stage (surround, light pool, vignette, chrome) | **M2 spec, M4 build** | Shared across all five |
| Five round renderers | **M4** | Must pass the four distinctness tests |
| Reveal choreography ×5 | **M4** | Timing fixed by M2; path per game |
| Escalation sheet | M2 spec, M3 build | Private; paired equal actions (C-04) |
| Chemistry result | M2 spec, M3 build | `accent.gold` numeral, light as the gauge |
| In-game chat drawer | M2 spec, M4 build | One of three permitted translucent surfaces |

---

## 4. What M3 needs that M2 has not produced

Stated honestly so M3 does not start with a false assumption.

| Gap | Owner | Impact |
|---|---|---|
| Final product name and brand mark | Outstanding | **No longer blocks M3** (D-M2-37 as modified). M3 uses a temporary internal wordmark. Final logo, splash branding and store assets remain blocked pending CIPO + USPTO clearance |
| Real fr-CA copy | Translation sample (M0 D-f) | Layouts are specified for expansion but unverified against real strings |
| Final interest tag labels in fr-CA | Translation sample | 4 tags flagged for chip-width risk |
| Icon set drawn | M3 | System specified (24 grid, 1.5 pt stroke); glyphs not drawn |
| Reaction set drawn | M4 | Bespoke, non-emoji |
| Sound assets | M4 | Principles and set specified; nothing recorded |
| Photography grade LUT | M3 | Numeric grade specified; not built |

---

## 5. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M2-34 | Adopt the 31-component spec as M3's contract | Yes |
| D-M2-35 | `radius.object` restricted to four content types (card, venue, date option, message bubble) | **Yes.** Without the whitelist, "object" becomes "card" within a week |
| D-M2-36 | Sheets never carry consent or legal commitment | Yes — a dismissible surface is not a consent |
| D-M2-37 | Product naming and M3 | **MODIFIED AND APPROVED.** Naming does **not** block M3 high-fidelity product design. M3 uses a temporary internal wordmark. Final logo, splash branding and store assets stay blocked pending CIPO + USPTO clearance (M0 §1) |

---

## 6. Status

M2 deliverable 8 of 9. **APPROVED, frozen.**
