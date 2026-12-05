# M3 — Final Exit Report

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED 2026-10-15 — M3 COMPLETE, baseline frozen** | 2026-10-15 | Product owner |

M3 — High-Fidelity Core Screens, after the four revisions required at review.

**Hi-fi screens: https://claude.ai/artifact/7D6i6oBKJ1hf9T4LRdtUGv** — 17 boards, four
re-rendered. Private; nobody else can open it until shared from the page's Share menu.

> **M3 APPROVED / COMPLETE 2026-10-15. Baseline frozen.** All four revisions accepted.
> **D-M3-08 resolved against my recommendation:** `ground.0` remains exclusive to Class A
> Theatre; Class B navigation chrome including the dark-mode tab bar must use the Class B mode
> surface. Recorded as a binding design-system rule; `B2-DiscoverDark` corrected to `ground.2`.
> The chemistry fail-safe is preserved: insufficient relevant evidence means an **unavailable**
> result — never zero, inferred, interpolated or fabricated. Active milestone advanced to
> **M4 — Game Experience Prototype**.

---

## 1. The four required changes

| # | Required | Done | Spec |
|---|---|---|---|
| 1 | Reduce the stacked rounded-card look in date voting; explore an editorial/list treatment | **`C7` rebuilt** — one emphasised media band for the mutually voted option, ruled rows with inset thumbnails for the rest, hairline separators, no containers | FDD C2, CR-012 |
| 2 | Strengthen chat context while keeping it quiet; preserve origin; restrained Play Again / Plan a Date; not a game surface | **`B4` rebuilt** — origin and carried level in the header subtitle, quiet context line at thread open, two hairline contextual pills above the composer, lit passage removed | FDD C3, CR-013 |
| 3 | Replace copy hardcoding "Five games" | **`C1` now reads "Games built for two"** | FDD C4, CR-014 |
| 4 | Binding: no numeric chemistry dimension without a documented rule and sufficient relevant responses | **`A2` rebuilt**, and the requirement written into the specs with a data model behind it | **FDD C1 / TDD B18**, CR-011 |

Specs advanced to **v2.3** — `Dating_Chemistry_App_FDD_v2.3.docx` and
`Dating_Chemistry_App_TDD_v2.3.docx`, Amendment C.

---

## 2. Change 1 — date voting

The first version used three equally weighted `radius.object` containers. That was a drift back
toward AP-1: three of the same object, same weight, holding different content.

**Now:** the mutually voted option gets a full-width media band with a warm scrim, the time at
display scale in Fraunces, and a check glyph — the only container-like element on the screen, and
it earns it by being the decision. Every other option is a ruled row: 54 pt inset thumbnail, time
in Fraunces, venue and area, vote state, two vote dots, hairline separator, **no container**.
"Suggest another" is a quiet text action, not a bordered button.

Unselected options stay fully visible and votable. Emphasis distinguishes; it does not remove.

---

## 3. Change 2 — chat

The first version had a lit "Play again?" passage above the composer — drifting toward a game
surface inside a messaging thread while simultaneously under-stating where the connection came
from. Both wrong in opposite directions.

**Now quieter and more contextual at once:**

- Header subtitle carries origin plus carried level: "Would You Rather · Romantic".
- The thread opens with a quiet, non-interactive context line — "You connected after Would You
  Rather", with the date beneath.
- Two restrained contextual actions above the composer — Play again, Plan a date — as hairline
  pills in `ink.mid`, **not accented**.
- The lit passage is gone; Plan a date moved out of the header, which now holds call and overflow
  only.

**No stage, no light pool, no game material, no score, no game chrome.** A messaging surface that
knows where it came from. Bound as FDD C3 and `CLAUDE.md` rule 32 so it cannot drift back.

---

## 4. Change 4 — chemistry scoring

This was the most serious finding in the review, and you were right to catch it.

The first screen showed four dimensions as two-digit integers — 88, 79, 66, 62 — from five binary
choices in one game. Two of those dimensions, lifestyle and dating intent, had essentially **no
relevant evidence** from a Would You Rather session. The numbers implied a measurement that did
not exist.

**The rebuilt surface:**

| Element | Treatment |
|---|---|
| Session result | **"A strong start"**, 4-segment meter at 3 of 4, "Based on 5 rounds together" |
| Humour | **"Strong"**, 3 dots, **"4 of 5 rounds"** |
| How you talk | **"Some signal"**, 2 of 3 dots, **"2 of 5 rounds"** |
| Lifestyle | **"Not enough yet"** — no indicator, "Nothing on this yet" |
| What you're looking for | **"Not enough yet"** |

Every displayed value **states its basis**. The progression line is truthful about what changes
it: "Play a different game and the empty ones fill in" — not an implication that more play raises
a score.

**And it is enforced, not just drawn.** TDD B18 adds a real model: `chemistry_dimensions` carries
`min_relevant_responses` and `rule_ref`; `prompt_dimension_relevance` means relevance is counted
**per dimension, not per round**, so a five-round single-game session can legitimately yield zero
relevant responses for a dimension; `session_dimension_results.presentation` is decided
**server-side** as numeric, qualitative or unavailable. The API returns the presentation mode and
the response count alongside any value, **so a client cannot render a number without its basis** —
in the unavailable state there is no value to render. No interpolation, no zero-fill, no defaults,
no carry-forward. Rules and band sets are versioned so a stored result stays explicable after a
rule changes.

**The honest cost:** the big gold numeral was the most immediately satisfying element on that
screen, and a qualitative band is less of a hit. That is the right trade. A number that looks
precise and isn't would eventually be noticed, and a compatibility product caught inventing
precision has lost the only thing it sells.

---

## 5. What else changed, and what did not

**Also updated:** `M3-Screen-Designs.md` §2.6, §2.10, §2.12 and a new §7 recording the
revisions · `M1-FDD-Traceability.md` extended with Amendment C (C1–C4 all traced; three new
business rules) · `CLAUDE.md` gains rules 31–34 so M5 onward cannot reintroduce fabricated
precision, a game-ified chat, stacked date cards or a hardcoded catalogue size · CR-011 to CR-014
logged.

**Deliberately unchanged**, per your instruction to preserve them: the Class A Theatre / B Gallery
/ C Workshop architecture, Rule 1 (`ground.0` is Theatre-only), Rule 2 (one accent fill per
screen), the eight variation levers, the ~6% Theatre share, and every Nocturne hard rule. None of
the four revisions touched the luminance model.

**Also flagged:** the four re-rendered screens introduce new strings that need fr-CA from the
reviewer — the qualitative band names especially, since "Some signal" and "Not enough yet" carry
meaning that a literal translation would lose, and "Play again" is a short string where expansion
is worst. Logged in `M3-Bilingual-And-Platform.md` §1.4 items 5 and 6.

---

## 6. Exit criteria

| Criterion | Result |
|---|---|
| Splash / auth / age assurance / profile builder / photo manager | **Met** — splash itself blocked by naming |
| Immersive discovery profile with 2–6 photos | **Met** |
| Match celebration, connections, chat, call request, settings | **Partial** — chat delivered and now revised; the rest follow established patterns and need no new decision |
| Plan a Date, proposal, counter, confirmation, booking, safety share | **Met** |
| iOS/Android variants only where behaviour differs | **Met** — 12 differences enumerated |
| French variants reviewed as designs | **Met** — four layout changes forced, one a token change |
| Assurance-method variants | **Partial** — explainer and consent drawn; capture screens are provider-hosted |
| Cross-border date notice | **Not drawn** — specified in M2; no new hi-fi decision |
| Hi-fi mobile prototype | **Artefact delivered**; approval outstanding |
| Honour "Nocturne ≠ dark everywhere" | **Met** |
| Demonstrate the system, not apply tokens mechanically | **Met** |
| **Four review revisions applied** | **Met — 4 of 4** |

**10 met, 2 partial, 1 not drawn.** Unchanged from the first report except that the four
revisions now land.

---

## 7. Unresolved

| # | Issue | Owner | Blocking M4? |
|---|---|---|---|
| 1 | ~~D-M3-08 chrome exception~~ | — | **Closed** — rejected at approval; tab bar corrected to `ground.2` |
| 2 | 54 of 71 P0 unique screens not yet drawn at hi-fi | M3 production | No |
| 3 | Québécois review of all French copy, incl. the new chemistry and chat strings | Translation vendor (M0 D-f) | No |
| 4 | Legally-reviewed French for consent text | Legal + translation | **Blocking Quebec**, not M4 |
| 5 | Dynamic Type 200% and Reduce Motion specified, not demonstrated | M5 onward | No |
| 6 | Android permanent-denial permission state | M3 production | No |
| 7 | **Chemistry scoring rules and per-dimension minimums not yet authored** | M4 content / M7 engine | No — but it is now a gate: without them, no dimension displays at all |
| 8 | Splash, final logo, store assets | Blocked pending name clearance | No |

Item 7 is new and worth noting: the requirement is written, but the actual rules, minimums and
band sets per dimension are content and engine work. Until they exist, the correct behaviour is
that **nothing displays** — which is the intended fail-safe, not a bug.

**Nothing blocks M4.**

---

## 8. Recommendation

**M3 is ready for final approval.**

All four required changes are applied, and three of them improved the product rather than merely
complying. The date-voting rebuild removed a genuine drift back toward the pattern the whole
visual direction exists to prevent. The chat revision made the surface quieter *and* more
contextual, which is the harder of the two directions to get. And the chemistry change is the one
that mattered most: it turned a presentation problem into a specified data model with a
server-side gate, so the fabrication cannot come back through a view layer.

**D-M3-08 was settled at approval by rejecting my proposed exception.** That was the right call —
`ground.2` separates the tab bar from full-bleed media by being lighter than the media's dark
edge, where `ground.0` was competing with the scrim. I had reached for an exception where a
different token solved it.

M4 — Game Experience Prototype — has not started.

---

## 9. Status

M3 deliverable 5 of 5. **Stopped at the M3 approval gate as instructed** — M4 has not started,
no application code, no Flutter scaffolding, no infrastructure, no production vendor engaged.
