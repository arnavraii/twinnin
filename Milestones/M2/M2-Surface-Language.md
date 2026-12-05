# M2 — Surface Visual Language

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — frozen with M2** | 2026-10-15 | Design / Engineering |

M2 deliverables **11** (dating profile), **12** (Discover), **13** (Connections and chat),
**14** (date planning) and **19** (blocking-interstitial severity system). Photography treatment
(deliverable 8) is in `M2-Design-Tokens.md` §7.

Each surface is specified by its **structuring device** — what organises it in the absence of
bordered containers.

---

## 1. Discover — *the window*

**Device: full-bleed photography with a scrim, and nothing else.**

| Element | Spec |
|---|---|
| Candidate | One full-bleed photo, `radius 0`, edge to edge, top to above the action row. **Not a card** |
| Photo paging | Hairline segments at the top, one per photo, `ink.hi` active / `ink.faint` inactive. Never dots |
| Identity block | Over `scrim.text.dark` at the lower third: name and age `type.display.m`, then `type.body` for intent and approximate distance |
| Interests | Up to three pills, `ink.mid` hairline, wrapping. Pills, never boxes |
| Verification | A single glyph beside the name, `ink.hi`. No badge chip |
| Actions | Three floating pills in a row above the safe area on `depth.3`: Pass, Like, **Invite to play** (wider, `accent.ember` filled) |
| Advance | Vertical swipe to the next candidate, horizontal swipe within the photo story |

**Why no card.** A card implies a deck to be dispatched, which is the swipe-volume posture the
brand rejects (`M2-Brand-And-Directions.md` §2.1). A full-bleed window implies a person you are
looking at. The visual difference is a border; the emotional difference is the whole product.

**Empty states** (DS-06, DS-07, DS-11) use the same full-bleed ground with no photo: `ground.1`,
a single soft light pool at centre, `type.display.l` headline, and the onward routes as pills.
They read as a quiet room, not a broken screen.

---

## 2. Profile — *the story*

**Device: an alternating vertical rhythm of full-bleed media and lit text passages.**

```
full-bleed photo 1          (100% width, 80% viewport height)
  ↓ scrim.text.dark, name + age + intent over the lower third
lit text passage            (ground.1, space.8 padding, prompts)
full-bleed photo 2
lit text passage            (interests as pills, intent)
full-bleed photo 3
compatibility passage       (shared interests, games played if any)
full-bleed photo 4…6
action row                  (depth.3 pills, pinned)
```

| Rule | Reason |
|---|---|
| Media and text **alternate**; never two text passages in a row | The rhythm is the structure. Consecutive text blocks need containers to separate them, and containers are forbidden |
| Each text passage is lit by a soft pool from the top | Gives it presence without a border |
| Prompts are `type.body.l` on `ground.1`, question in `ink.lo` `type.caption` above | A prompt is a quote, not a form field |
| Exact distance is never shown | FDD 5.3 |
| Report and block are a single `depth.3` control, top right, present on every scroll position | M1 principle P4 |

---

## 3. Connections and chat — *the thread*

**Device: a single continuous vertical rhythm, with the only permitted bubbles in the product.**

### 3.1 Connections list

| Element | Spec |
|---|---|
| Row | 72 pt tall, avatar 48 pt circle, name `type.title`, preview `type.body` `ink.mid`. **Separated by `space.3` of ground, not by dividers** |
| Upcoming dates strip | Pinned above the list when a plan is confirmed (D-UX-01). `ground.2`, `radius.object`, a date plan genuinely is a discrete object |
| Matched-not-connected row (CN-03) | Same row metrics, avatar at 70% opacity, a single "Play" pill in place of the preview. The visual difference states the capability difference |
| Unread | A 6 pt `accent.ember` dot, plus `type.title` weight step. Never colour alone |

### 3.2 Chat thread

| Element | Spec |
|---|---|
| Bubbles | `radius.object` with asymmetric tail corner (20/20/20/4). Yours `ground.3` with `ink.hi`; theirs `ground.2` with `ink.hi` |
| **Not** colour-coded by sender | Position and tail carry it. Coloured bubbles are the single most dated pattern in messaging |
| Day separators | A centred `type.caption` on ground, no rule line |
| Delivery and read | `type.caption` `ink.lo` beneath the last of a run only — not per message |
| Temporary match conversation (CN-15) | Identical bubbles, with a persistent `ground.2` banner at the top stating it is temporary and what makes it permanent (FDD B3) |
| Composer | A pill input on `depth.3`, `accent.ember` filled send |

### 3.3 Calls

Full-bleed. Voice: the partner's photo full-bleed with a heavy `scrim.vignette` and a slow light
breath. Video: their stream full-bleed, your stream a `radius.media.inset` thumbnail. Controls as
`depth.3` pills over `scrim.top`. Block and report always present.

---

## 4. Date planning — *the object*

**Device: this is the one place the product uses discrete objects, because a date plan genuinely is
one.**

| Element | Spec |
|---|---|
| Date option (DT-20) | `ground.2`, `radius.object`. Venue image at `radius.media.inset` on the leading edge, details trailing |
| Votes | Two avatar dots per option. Filled = voted, hairline = not yet. **Visible to both users** (FDD B4) — this is coordination, not consent |
| Selected option | Gains a `accent.ember` hairline and a check glyph; the others drop to 60% opacity and stay visible |
| Date types (DT-02) | A pill grid. Unavailable types (drinking-age pre-filter, FDD B6) are shown at 40% with a strike through the label and an inline `type.caption` reason — **never hidden**, because a silently missing option is confusing |
| Confirmed plan (DT-12) | `ground.2` object, `type.display.m` headline, facts in a label/value rhythm, actions as pills |
| Offline | The confirmed plan renders from cache with no visual degradation (M1-State-Model §4) |
| Cross-border notice (DT-08) | Severity 2 interstitial (§5) |

---

## 5. Blocking-interstitial severity system

M2 deliverable 19. One family, three severities (D-UX-09). Ten surfaces inherit it.

| | **Severity 1 — Informational** | **Severity 2 — Action required** | **Severity 3 — Blocking** |
|---|---|---|---|
| Ground | `ground.2` | `ground.1` | `ground.0` |
| Light | Soft broad pool | Narrowed pool | Tight pool, heavy vignette |
| Accent | `state.info` hairline | `state.caution` hairline | `state.danger` hairline |
| Glyph | 32 pt outline | 32 pt outline | 32 pt, filled |
| Headline | `type.title` | `type.display.m` | `type.display.m` |
| Dismiss | Tap outside or a single control | Explicit acknowledge | **No dismiss.** Only the stated route |
| Haptic | none | `haptic.light` | `haptic.warning` |

| Surface | Severity | Note |
|---|---|---|
| CN-08 Call request | 1 | A person is asking, not a system warning |
| DT-17 Safety check-in | 1 | Caring, not alarming |
| CN-14 Connection ended | 1 | Neutral |
| PL-33 Partner disconnected | 2 | Offers convert-to-turn-based |
| DT-08 Cross-border notice | 2 | Must be acknowledged before confirming |
| AC-11 Re-verification needed | 2 | |
| **SY-12 Suspended** | **2** | **Deliberately severity 2, not 3** — a jurisdiction change is something the world did, not something the user did |
| SF-08 Moderation notice | 2 | |
| SY-03 Maintenance | 2 | |
| SY-02 Reconnecting in session | 2 | Another player is waiting |
| **SF-09 Account restricted** | **3** | Enforcement against this user |
| SY-04 Force update | 3 | No route forward |
| ON-09 Under 18 | 3 | Terminal |

The SY-12 / SF-09 split is the point of having severities at all: it is what stops a house move
from looking like a ban (M1-State-Model §7).

---

## 6. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M2-20 | Discover is a full-bleed window, not a card stack | **Yes.** The single most load-bearing anti-boxes decision |
| D-M2-21 | Profile alternates media and lit text passages, never two text blocks consecutively | Yes |
| D-M2-22 | Chat bubbles are **not** colour-coded by sender | Yes. Position and tail suffice |
| D-M2-23 | Unavailable date types shown struck through with a reason, not hidden | Yes. A silently missing option is worse than a visibly refused one |
| D-M2-24 | SY-12 suspended is severity 2, SF-09 restricted is severity 3 | **Yes** |

---

## 7. Status

M2 deliverable 5 of 9. **APPROVED, frozen.**
