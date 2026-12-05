# M2 — Accessibility, Localization & Platform Adaptation

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — frozen with M2** | 2026-10-15 | Design / Engineering |

M2 deliverables **20** (accessibility: contrast, Dynamic Type, reduced motion, non-colour-only),
**21** (English / fr-CA expansion rules) and **22** (iOS / Android adaptation without creating two
brands).

---

## 1. Contrast validation

Measured against WCAG 2.2 AA: 4.5 : 1 for text under 24 pt, 3 : 1 for text 24 pt and above and
for meaningful non-text.

### 1.1 Dark mode

| Foreground | Background | Ratio | Required | Result |
|---|---|---|---|---|
| `ink.hi` `#F7F4F0` | `ground.1` `#141317` | **17.4 : 1** | 4.5 | Pass |
| `ink.hi` | `ground.2` `#1D1B21` | 15.1 : 1 | 4.5 | Pass |
| `ink.mid` `#B3ACA4` | `ground.1` | **7.8 : 1** | 4.5 | Pass |
| `ink.lo` `#8A837B` | `ground.1` | **4.6 : 1** | 4.5 | Pass — this is the text floor |
| `ink.lo` | `ground.3` `#272429` | 3.9 : 1 | 4.5 | **Fail** — `ink.lo` is not permitted on `ground.3`; use `ink.mid` |
| `accent.ember` `#E2603A` | `ground.1` | **4.7 : 1** | 4.5 | Pass, but see §1.3 |
| `accent.ember.text` `#F0906E` | `ground.1` | **7.9 : 1** | 4.5 | Pass — the token for accent-coloured small text |
| `accent.gold` `#D9A441` | `ground.0` `#0B0A0C` | 9.1 : 1 | 3.0 | Pass (display numerals) |
| `ink.faint` `#4A464C` | `ground.1` | 1.9 : 1 | — | Non-text only. Never carries text |

### 1.2 Daylight mode

| Foreground | Background | Ratio | Result |
|---|---|---|---|
| `ink.hi` `#141317` | `ground.0` `#FBF9F6` | **15.1 : 1** | Pass |
| `ink.mid` `#4A453F` | `ground.0` | **8.1 : 1** | Pass |
| `ink.lo` `#6E675E` | `ground.0` | **4.9 : 1** | Pass — text floor |
| `ink.lo` | `ground.2` `#EBE6DD` | 4.3 : 1 | **Fail** — use `ink.mid` on `ground.2` and above |
| `accent.ember.deep` `#A8431F` | `ground.0` | **5.4 : 1** | Pass |
| `accent.ember` `#E2603A` | `ground.0` | 3.1 : 1 | **Fail for text.** Daylight uses `accent.ember.deep` for anything textual |

### 1.3 Two findings worth surfacing

**`accent.ember` at 4.7 : 1 is too close to the line to use for small text.** It passes, but a
4.7 : 1 margin is fragile against any future hue adjustment. **Rule: `accent.ember` is permitted
for fills, icons and text at 24 pt and above only. `accent.ember.text` exists for everything
smaller.** This is in the token table as a constraint rather than a note, so M3 cannot miss it.

**`ink.lo` fails on `ground.3` in both modes.** Tertiary text on the highest plane needs
`ink.mid`. Recorded as a token pairing rule rather than left to per-screen judgement.

### 1.4 Intensity light and photography

Intensity hues are **never used for text or as a lone state signal**, so they are not contrast-
bearing (`M2-Game-Visual-Language.md` §3.2). Text over photography is always on a scrim token
(`M2-Design-Tokens.md` §1.7), which makes its contrast independent of the image — the only way to
guarantee it, since we cannot constrain what users upload.

---

## 2. Non-colour-only states

WCAG 1.4.1. Every state carries at least two of: **shape, glyph, text, position, light**.

| State | Colour | Second signal | Third |
|---|---|---|---|
| Selected option | `accent.ember` hairline | Check glyph | Light pool tightens |
| Unread connection | `accent.ember` dot | Type weight step | — |
| Verified | — | Glyph | — |
| **Red flag / green flag** | Hue | **Different silhouette** — swallowtail vs square banner | Distinct glyph |
| Intensity level | Light hue | Pool radius and vignette depth | Explicit text label |
| Match | Light warms | Pair draws together, joining arc | `haptic.success` |
| Mismatch | **none** | Lateral separation | `haptic.light` |
| Vote cast | Avatar dot filled | Filled vs hairline shape | — |
| Unavailable date type | 40% opacity | Strikethrough | Inline text reason |
| Interstitial severity | `state.*` hairline | Outline vs filled glyph, headline size | Dismiss behaviour |

**Red/Green Flag is the highest-risk case in the product** — red and green are the worst pair for
the most common colour-vision deficiencies, and they are the game's name. Shape is therefore the
primary signal and colour the third. The game must be fully playable in greyscale.

### 2.1 Screen reader behaviour in a game

Not an afterthought — a game is mostly non-text, so without this it is unplayable.

| Element | Announcement |
|---|---|
| Stage entry | Game name, round number of total, current intensity level by name |
| Prompt | Read in full |
| Options | Position and label: "Option 1 of 2, [label]" |
| Lock | "Answer locked. Waiting for [name]." |
| Waiting, after 20 s | "Still waiting for [name]." Announced once, politely, never repeated |
| Reveal | "You chose [x]. [Name] chose [y]." Then "You matched" or "You chose differently" — **never "incorrect"** |
| Chemistry score | Value, then each dimension |
| Escalation | Prompt read in full; both options equally weighted; **no indication the other user is waiting** (FDD 5.9 privacy) |

---

## 3. Dynamic Type and text scaling

Supported to **200%**.

| Token | Scaling |
|---|---|
| `type.display.*` | Scales to 150%, then switches to `type.title` metrics rather than wrapping to five lines |
| `type.title`, `type.body.l`, `type.body` | Scale linearly to 200% |
| `type.label` | Scales to 200%; container grows, **never truncates** |
| `type.caption` | Scales up; never scales below its 11.5 pt floor |

| Layout rule | Reason |
|---|---|
| No fixed-height text container | Growth must be absorbed vertically |
| Buttons and list rows: two-line minimum, height derived from content | Single-line assumptions break first |
| Game prompts scroll within the text safe area beyond 150% | Better than shrinking the composition |
| Touch targets stay 44 pt (iOS) / 48 dp (Android) regardless of label size | A longer label never shrinks a target |
| Pills wrap to multiple rows; never horizontal-scroll as the only affordance | Hidden chips are unreachable |

---

## 4. English / fr-CA expansion rules

Carried from `M1-Localization-Layout.md` and bound to tokens here. fr-CA runs roughly 15–25%
longer; **short strings expand worst**, which puts the risk exactly on buttons, chips and tabs.

| Component | Rule |
|---|---|
| **Tab labels** | Icon plus localised label with adaptive typography (D-UX-03): `type.label` may step down one size in fr-CA at the smallest width. **Never truncate, never abbreviate** |
| Buttons and pills | Content-derived width, two-line minimum. Paired actions stay visually equal — asymmetry would bias a consent decision |
| Chips | Wrap to rows. A taxonomy label is never truncated; a tag whose fr-CA label does not fit is **renamed in both languages** (`M1-Interest-Taxonomy.md` §5) |
| Intensity level names | Must fit the lobby indicator and the round chrome at the smallest width in both locales |
| Game prompts | Per-game character budget set from the **French** length (`M2-Game-Visual-Language.md` §5) |
| Headlines and titles | Two lines permitted; no ellipsis on a screen title, ever |
| Toasts, errors, safety copy | Never truncated |
| Dates, times, currency, numerals | Locale-formatted. Plan times render in **each user's own** locale and timezone, so the two users may legitimately see different strings for one instant |

**Ellipsis is permitted only on user-generated content previews.** Nowhere else.

**Design review rule:** every core screen is reviewed in fr-CA **as a design**, not spot-checked
as a string swap (M0 §8.4). The hard test case is smallest supported width × 200% text × fr-CA.

---

## 5. Platform adaptation — one brand, two platforms

M2 deliverable 22. The principle: **the brand owns what things look and feel like; the platform
owns how you move through them.**

| Owned by the brand (identical on both) | Owned by the platform (differs) |
|---|---|
| Colour, type, spacing, shape, elevation tokens | Navigation gestures and transitions |
| Motion durations and easing | System back behaviour |
| All five game renderers | Permission request flow and copy |
| Photography treatment, scrims, light | Share sheet, calendar, maps handoff |
| Iconography | Billing and subscription management |
| Sound set | Haptic API mapping |
| Copy and voice | Notification presentation and channels |

### 5.1 Specifics

| Concern | iOS | Android |
|---|---|---|
| Back | Edge-swipe plus a leading chevron | Predictive back gesture and system back; no in-app back chevron on root-stack screens |
| Screen transition | Horizontal push, `motion.transition` | Shared-axis horizontal, `motion.transition` — **our duration and easing, not Material's defaults** |
| Sheets | Native sheet with `radius.sheet` top corners, detents | Bottom sheet, same radius and detents |
| Large titles | `type.display.l` collapsing to `type.title` on scroll | Collapsing toolbar, same two states |
| Haptics | `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` | `VibrationEffect` predefined effects |
| Blur | Native blur | Native where available; `ground.3` at 94% opacity fallback. **Layout never changes** |
| Permissions | Usage-description strings, system prompt after our primer | Runtime permissions after our primer; handle permanent denial |
| Billing | StoreKit | Google Play Billing |
| Calls | CallKit where applicable | Foreground service constraints |
| Fonts | Fraunces and Instrument Sans bundled, not system | Same |
| Dynamic Type | Native Dynamic Type | `sp` scaling plus font-scale listener |
| Safe areas | Notch, Dynamic Island, home indicator | Display cutouts, gesture nav inset |

### 5.2 The anti-divergence rule

> A platform difference is permitted only where the **platform convention is about movement,
> input or system integration.** Any difference in colour, type, spacing, shape, motion timing,
> game rendering or copy is a defect, not an adaptation.

If a screen looks meaningfully different side by side on the two platforms and the difference is
not in that list, it has gone wrong.

---

## 6. Validation results

| Check | Result |
|---|---|
| Dark-mode text tokens meet 4.5 : 1 on their permitted grounds | **Pass**, with two pairing constraints found (§1.3) |
| Daylight text tokens meet 4.5 : 1 | **Pass**, with `accent.ember` restricted to `accent.ember.deep` for text |
| Text over photography has guaranteed contrast | **Pass** — scrim tokens make it image-independent |
| Every state has a non-colour signal | **Pass** — 10 states audited (§2) |
| Red/Green Flag playable in greyscale | **Pass by design** — shape is the primary signal |
| Dynamic Type to 200% without truncation | **Pass by rule**; verified in M3 against real screens |
| Game surfaces have screen-reader semantics | **Specified** (§2.1); verified in M4 |
| fr-CA expansion absorbed without truncation | **Specified**; verified in M3 against real fr-CA copy |
| Reduce Motion preserves every state change | **Pass** (`M2-Motion-Haptics-Sound.md` §4) |

Two are specified-but-unverified by nature: fr-CA layout needs real translated copy (M3, after the
approved translation sample) and game screen-reader behaviour needs a built renderer (M4). Both are
recorded as M3/M4 exit obligations rather than closed here.

---

## 7. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M2-25 | `accent.ember` restricted to fills, icons and text ≥ 24 pt; `accent.ember.text` for smaller | **Yes.** 4.7 : 1 is too thin a margin to spend on body text |
| D-M2-26 | `ink.lo` not permitted on `ground.3` | Yes |
| D-M2-27 | Red/Green Flag uses shape as the primary signal, colour third | **Yes — mandatory** |
| D-M2-28 | The anti-divergence rule (§5.2) | **Yes.** This is what stops one brand becoming two |
| D-M2-29 | Dynamic Type ceiling of 200% | Yes. Above that, display switches to title metrics rather than degrading |

---

## 8. Status

M2 deliverable 6 of 9. **APPROVED, frozen.**
