# M3 — Screen Designs

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.2 | **APPROVED — frozen with M3** | 2026-10-15 | Product owner / Design / Engineering |

The high-fidelity screens, with the decision behind each one. **Hi-fi screens:
https://claude.ai/artifact/7D6i6oBKJ1hf9T4LRdtUGv** — 17 boards.

M3's brief was to **demonstrate the system on real product screens, not apply tokens
mechanically.** This document records what each screen decides, and the per-screen audit against
the luminance rules.

> **Revised 2026-10-15 at M3 review.** Four changes applied — see §7. `C7` date voting rebuilt as
> an editorial list; `B4` chat context strengthened while staying quiet; `C1` welcome copy
> future-proofed; `A2` chemistry result rebuilt so no numeric dimension is shown without
> sufficient evidence. FDD/TDD Amendment C (v2.3) carries the binding requirement.

---

## 1. What is drawn

17 boards: the luminance map, eight Class C Workshop screens, four Class B Gallery screens, two
Class A Theatre screens, and two fr-CA review boards.

| Board | Screen | Class | Mode | Primary levers |
|---|---|---|---|---|
| `Main` | Luminance map | — | daylight | — |
| `C1-Welcome` | ON-02 Welcome | C | daylight | Photography (full-bleed), scale |
| `C2-Account` | ON-04 Create account (F6 consolidated) | C | daylight | Whitespace, typography |
| `C3-AgeCheck` | ON-13 Age check explainer | C | daylight | Composition (ruled list), whitespace |
| `C4-Consent` | ON-14 Biometric consent | C | daylight | Typography (label/value), whitespace |
| `C5-Photos` | PB-02 Photo manager | C | daylight | Photography (inset grid), composition |
| `C6-Preferences` | PB-09 Preferences (F1 consolidated) | C | daylight | Whitespace, composition |
| `C7-DateOptions` | DT-20 Options and voting | C | daylight | Photography (inset), composition |
| `C8-DateConfirmed` | DT-12 Date confirmed | C | daylight | Scale, whitespace |
| `B1-DiscoverDay` | DS-01 Discover | B | **daylight** | Photography (full-bleed), composition |
| `B2-DiscoverDark` | DS-01 Discover | B | **dark** | Photography (full-bleed), composition |
| `B3-ProfileDay` | DS-02 Profile story | B | daylight | Photography + whitespace rhythm, typography |
| `B4-ChatDark` | CN-04 Chat | B | dark | Composition, typography |
| `A1-Reveal` | PL-20 Reveal, mismatch | **A** | fixed dark | Lighting, composition |
| `A2-Chemistry` | PL-26 Chemistry result | **A** | fixed dark | Lighting, scale |
| `F1-ConsentFR` | ON-14 in fr-CA | C | daylight | Review pass |
| `F2-PreferencesFR` | PB-09 in fr-CA | C | daylight | Review pass |

`B1` and `B2` are **the same screen in both modes**, which is how the daylight system proves it
is first-class rather than an inversion.

---

## 2. Decisions the screens make

These are design decisions taken in M3, not restatements of M2.

### 2.1 Welcome leads with the mechanic, not the mood

`C1-Welcome` says "Play a game. See what happens." Photography runs to the top edge and the
headline overlaps the scrim's lower edge, so the type sits *in* the image rather than beneath it.
The two feature lines name the differentiator and the consent posture — the two things that make
this product not-Tinder — before asking for anything.

The temporary internal wordmark sits at the top left of the photography, small, with "working
mark" labelled beside it so no one mistakes it for a decision. Final logo, splash and store
assets stay blocked (D-M2-37 as modified).

### 2.2 The age-assurance explainer is a ruled list, not cards

`C3-AgeCheck` uses hairline-ruled rows — three claims, each with an icon, a bold line and a plain
line. No boxes. The rules are real edges between list items, which is the one permitted use
(AP-2). This is the pattern for every "here is what happens" surface in the product.

It also states, in body copy rather than fine print, that **the profile stays private until
verification passes** — the progressive-onboarding promise, made where the user is deciding
whether to continue.

### 2.3 Consent is a label/value table, deliberately dry

`C4-Consent` presents purpose, captured, kept-for and never as a four-row table with small
uppercase labels. It reads like a disclosure because it is one. The retention row shows
`[RETENTION PERIOD]` with "rendered from policy, never hardcoded" beneath — the placeholder is
the design, since M0 C16 has not set the period.

**Both actions are full-width and equally weighted**, agree filled and decline outlined. The
decline is not a text link, which is the dark pattern this screen exists to avoid.

### 2.4 Photo manager shows the moderation state honestly

`C5-Photos` has a six-cell grid: two approved, one "Checking" on `ground.2` with a label, three
empty dashed add-slots. The pending cell is **not a greyed photo** (AP-13), and an amber note
explains that two approved photos are needed before anyone can see the profile. A user can
finish onboarding and still not be discoverable; the screen says so rather than implying success.

### 2.5 Preferences is one surface with three decisions

`C6-Preferences` is F1 applied: who you want to meet, age range, distance, and what you're looking
for, on one scrollable surface with `space.6` between groups. No required field was removed. The
intent group carries the line "We show this on your profile but don't use it to filter people
out" — the honest statement of M0 §10.5's decision, at the point it affects the user.

### 2.6 Date voting is an editorial list, not a stack of cards

**Revised.** The first version used three equally weighted `radius.object` containers, which read
as exactly the stacked-card pattern AP-1 prohibits — three of the same object at the same weight
holding different content.

The rebuilt surface has **one emphasised option and a ruled list**:

- The mutually voted option gets a **full-width media band** with a warm scrim, the time at
  `display.m` in Fraunces, and a check glyph. It is the only container-like element, and it earns
  it by being the decision.
- Every other option is a **ruled row** — 54 pt inset thumbnail, time in Fraunces, venue and
  area, vote state, two vote dots — separated by hairlines on the bone ground. **No container.**
- Unselected options stay fully visible and votable; emphasis does not remove them.
- "Suggest another" is a quiet text action with an icon, not a bordered button.

Structure now comes from photography, whitespace, typography and separators, which is what the
brief asked for and what the rest of the system already does.

A footnote states that drinks options aren't shown because one user is under the local drinking
age — the D-1 pre-filter (CR-010) surfaced as an explanation rather than a silent absence.

### 2.7 The confirmed date leads with time, not venue

`C8-DateConfirmed` sets **"Saturday, 11:00"** at `display.l` scale, because that is what someone
checks when they glance at it. Venue, address and booking state follow as ruled rows. Booking
reads "Not booked — walk in" in caution ink: the plan is confirmed, the booking is not, and the
two are never conflated (FDD 7).

### 2.8 Discover is the same screen twice

`B1` daylight and `B2` dark. Identical composition, identical light position, identical scrim
geometry. What changes: the ground behind the chrome, the ink, and the scrim's direction of
travel. The action row is three pills — pass and like as icon-only circles, "Invite to play" as
the one ember fill, which makes the differentiator the visually dominant action without a second
accent.

### 2.9 The profile story alternates media and bone

`B3-ProfileDay` is the clearest demonstration of D-M2-38. Photography, then a bone passage
carrying a prompt answer set as a Fraunces quote, then photography, then a bone passage of
interests. No borders anywhere; the rhythm is the structure. In dark mode the same rhythm runs
with `ground.1` passages — **never `ground.0`**, which is Rule 1.

### 2.10 Chat is quiet, and carries its context

**Revised.** The first version had a lit "Play again?" passage above the composer, which was
drifting toward a game surface inside a messaging thread. The rebuilt version is quieter *and*
more contextual:

- **Header subtitle is now the origin plus the carried level** — "Would You Rather · Romantic" —
  so the game that produced the connection and the intensity it carries forward are always on
  screen.
- **The thread opens with a quiet context line**, centred and non-interactive: "You connected
  after Would You Rather", with the date beneath. Stated once, at the top, where a thread's
  history begins.
- **Two restrained contextual actions sit above the composer** — Play again and Plan a date — as
  hairline pills in `ink.mid`, **not accented**. They are entry points to other surfaces.
- The lit passage is gone. Plan a date has moved out of the header, which now holds call and
  overflow only, so the two contextual actions sit together rather than competing.

**Chat carries no stage, no light pool, no game material, no score and no game chrome.** It is a
messaging surface that knows where it came from. Bound as FDD C3.

`ground.2` for theirs, `ground.3` for yours, asymmetric tail corners; position and tail carry the
speaker, never colour.

### 2.11 The reveal does not punish a mismatch

`A1-Reveal` is the strongest test of D-M2-10, so it is drawn as the **mismatch** case. The two
answers sit side by side in one pool of light, the headline reads "You chose differently", and
the subline reads "That's usually the interesting part". No red, no cross, no shake, no score
penalty. The round indicator continues normally.

### 2.12 Chemistry shows only what the answers support

**Revised, and this was the most serious finding in the review.** The first version displayed four
dimensions as two-digit integers — 88, 79, 66, 62 — derived from five binary choices in a single
game. That is fabricated precision: the numbers imply a measurement the evidence cannot support,
and two of those dimensions had essentially no relevant evidence at all.

The rebuilt surface applies the new binding rule (FDD C1):

| Element | Treatment | Why |
|---|---|---|
| Session result | **"A strong start"** at display scale, with a 4-segment meter at 3 of 4, and "Based on 5 rounds together" | A qualitative band from a documented, ordered set. No numeral claiming precision |
| Humour | **"Strong"**, 3 filled dots, "4 of 5 rounds" | Sufficient relevant evidence for a band; the basis is stated |
| How you talk | **"Some signal"**, 2 of 3 dots, "2 of 5 rounds" | A weaker band, honestly weaker |
| Lifestyle | **"Not enough yet"**, no indicator, "Nothing on this yet" | Explicit unavailable state. Not hidden, not zero, not estimated |
| What you're looking for | **"Not enough yet"** | Same |

Every displayed value **states its basis** — the count of relevant responses behind it. The
progression line is truthful about what would change it: "Play a different game and the empty
ones fill in", rather than implying more play raises a score.

The honest cost: the big gold numeral was the most immediately satisfying element on the screen,
and a qualitative band is less of a hit. That is the correct trade. A number that looks precise
and isn't would eventually be noticed, and a compatibility product caught inventing precision has
lost the only thing it sells.

---

## 3. Per-screen rule audit

Rule 1 — `ground.0` only in Class A. Rule 2 — at most one accent fill per screen.

| Board | Class | Ground used | Rule 1 | Ember fills | Rule 2 |
|---|---|---|---|---|---|
| C1-Welcome | C | `#FBF9F6` | Pass | 1 (Get started) | Pass |
| C2-Account | C | `#FBF9F6` | Pass | 1 (Continue) | Pass |
| C3-AgeCheck | C | `#FBF9F6` | Pass | 1 (Camera check) | Pass |
| C4-Consent | C | `#FBF9F6` | Pass | 1 (I agree) | Pass |
| C5-Photos | C | `#FBF9F6` | Pass | 1 (Continue) | Pass |
| C6-Preferences | C | `#FBF9F6` | Pass | 1 (Continue) | Pass |
| C7-DateOptions | C | `#FBF9F6` | Pass | 1 (Confirm) | Pass |
| C8-DateConfirmed | C | `#FBF9F6` | Pass | **0** | Pass — a confirmed plan has no primary action |
| B1-DiscoverDay | B | `#F4F1EB` / `#FBF9F6` | Pass | 1 (Invite to play) | Pass |
| B2-DiscoverDark | B | `#141317` / `#0B0A0C` chrome | **See §3.1** | 1 (Invite to play) | Pass |
| B3-ProfileDay | B | `#F4F1EB` / `#FBF9F6` | Pass | 1 (Invite to play) | Pass |
| B4-ChatDark | B | `#141317` | Pass | 1 (Send) | Pass |
| A1-Reveal | A | `#0B0A0C` | Pass (Class A) | 1 (Next round) | Pass |
| A2-Chemistry | A | `#0B0A0C` | Pass (Class A) | 1 (Keep talking) | Pass |
| F1-ConsentFR | C | `#FBF9F6` | Pass | 1 | Pass |
| F2-PreferencesFR | C | `#FBF9F6` | Pass | 1 | Pass |

### 3.1 The one finding — RESOLVED at approval

`B2-DiscoverDark` originally used `ground.0` for its tab bar, which on a strict reading of Rule 1
was a Class B surface touching the theatre's floor. I proposed amending the rule to exempt chrome.

**That proposal was rejected at M3 approval (D-M3-08), and the rule stands as written.**
`ground.0` is exclusive to Class A Theatre; Class B navigation chrome uses the Class B mode
surface.

**Corrected:** the dark-mode tab bar is now **`ground.2`** with a hairline top edge at
`ink.faint` 10%. It reads as a raised chrome plane against the full-bleed media above it, which
turns out to be the better answer anyway — `ground.2` separates by being *lighter* than the media's
dark edge, where `ground.0` was separating by being darker and competing with the scrim.

The rejection was right. I had reached for an exception where a different token solved it.

### 3.2 Lever distinctness

No two screens in the same class share both primary levers:

| Class | Lever pairs used |
|---|---|
| C | photography+scale · whitespace+typography · composition+whitespace · typography+whitespace · photography+composition · whitespace+composition · photography(inset)+composition · scale+whitespace |
| B | photography+composition (×2, but those are the same screen in two modes) · photography+whitespace · composition+typography |
| A | lighting+composition · lighting+scale |

One near-collision in Class C: `C3-AgeCheck` uses composition+whitespace and `C6-Preferences`
uses whitespace+composition. They are the same pair in a different order. They read differently in
practice — a ruled claim list versus a grouped control surface — but **it is the weakest
distinctness result in the set** and worth flagging rather than claiming a clean pass.

---

## 4. What is not drawn, and why

| Not drawn | Reason |
|---|---|
| The five game renderers in high fidelity | **M4's gated scope.** M3 draws two Theatre surfaces to prove the class, not the renderers |
| Match celebration, connections list, calls | Patterns are established by the four Gallery boards; no new decision to make |
| Settings, privacy, legal, help | Class C pattern established by six boards; these are the same pattern with different content |
| Blocking interstitials | Severity system specified in M2; no new decision |
| Splash, final logo, store assets | **Blocked** pending name clearance (D-M2-37) |
| Icon set beyond those used | Icons drawn as needed; full set is a later production task |

**17 boards is a sample chosen to decide things, not to cover the inventory.** Covering all 71
P0 unique screens at this fidelity is production work for after approval, and drawing them before
the direction is approved would be the expensive mistake.

---

## 5. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M3-08 | **Amend Rule 1** — dark-mode tab bar and status scrim are chrome and may use `ground.0`; no Class B or C *content* surface may | **Yes.** The finding in §3.1 is real; widen the rule explicitly or move the tab bar and lose chrome separation |
| D-M3-09 | Welcome leads with the mechanic ("Play a game. See what happens.") rather than a mood line | Yes |
| D-M3-10 | Confirmed date leads with **time** at display scale, venue second | Yes — it is what a glance is for |
| D-M3-11 | Reveal is drawn as the mismatch case in the approved set | Yes — it is the case most likely to be got wrong later |
| D-M3-12 | `C8-DateConfirmed` ships with **zero** ember fills | Yes — a confirmed plan has no primary action, and inventing one would be noise |
| D-M3-17 | Date options as one emphasised media band plus a ruled list | **Applied** at review |
| D-M3-18 | Chat carries origin + carried level in the header, a context line at thread open, and two quiet contextual actions | **Applied** at review |
| D-M3-19 | No consumer copy states the catalogue size | **Applied** at review |
| D-M3-20 | **No numeric chemistry dimension without a documented rule and sufficient relevant responses** | **Applied** at review. Bound as FDD C1 / TDD B18 |
| D-M3-08 | `ground.0` chrome exception | **REJECTED** at approval. Tab bar corrected to `ground.2` |

---

## 7. Revisions applied at M3 review (2026-10-15)

| # | Change required | What was done | Spec |
|---|---|---|---|
| 1 | Reduce the stacked rounded-card look in date voting; explore editorial/list treatment | `C7` rebuilt: one emphasised media band for the voted option, ruled rows with inset thumbnails for the rest, hairline separators, no containers | FDD C2 |
| 2 | Strengthen chat context while keeping it quiet; preserve origin; restrained Play Again and Plan a Date; not a game surface | `B4` rebuilt: origin + carried level in the header subtitle, quiet context line at thread open, two hairline contextual pills above the composer, lit passage removed | FDD C3 |
| 3 | Replace "Five games" with future-proof wording | `C1` now reads **"Games built for two"** | FDD C4 |
| 4 | Binding: no numeric chemistry dimension without a documented rule and sufficient relevant responses | `A2` rebuilt with a qualitative session band, per-dimension bands where evidence supports one, explicit "Not enough yet" where it does not, and the basis stated on every value | **FDD C1 / TDD B18** |

Change 4 also produced a real data model: `chemistry_dimensions` with
`min_relevant_responses` and `rule_ref`, `prompt_dimension_relevance` so relevance is counted per
dimension rather than per round, and `session_dimension_results.presentation` decided
server-side as numeric, qualitative or unavailable. The client cannot render a number without its
basis because the API does not return one.

## 6. Status

M3 deliverable 2 of 5. **APPROVED, frozen.** No M4 work, no Flutter or application scaffolding, no application code, no
infrastructure, no production vendor implementation.
