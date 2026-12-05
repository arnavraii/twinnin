# M4 — Final Exit Report

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED 2026-10-15 — M4 COMPLETE, baseline frozen** | 2026-10-15 | Product owner |

M4 — Game Experience Prototype, after the five items required at review.

**Prototype: https://claude.ai/artifact/JcFznmS9qmXBhPeSisKzHm** — 16 boards, five playable
renderers, one of them polished. Private; nobody else can open it until shared from the page's
Share menu.

> **M4 APPROVED / COMPLETE 2026-10-15. Baseline frozen.** D-M4-01 to D-M4-20 accepted as
> recorded, with **D-M4-12 explicitly retained as an M7 dependency, not resolved by M4.**
> Chemistry Cards accepted as the required near-production playable proof. Haptic and final sound
> validation remain deferred to device implementation and do not reopen M4.
>
> **Recorded explicitly: the other four renderers still require production-art passes, and their
> effort must NOT be inferred from Chemistry Cards.** See §11.
>
> Active milestone advanced to **M5 — Engineering / Backend Foundation**, beginning at its
> architecture and infrastructure decision gate.

---

## 1. The five required items

| # | Required | Done |
|---|---|---|
| 1 | Bring Chemistry Cards to near-production quality as the milestone's polished renderer, demonstrating the nine-beat sequence | **`G4` rebuilt** — full nine beats, production-intent card material |
| 2 | Add a Reduced Motion mode, demonstrated on Would You Rather, Chemistry Cards and Who Is More Likely | **Live toggle on all three**, in-board and switchable |
| 3 | Chemistry: thresholds explicitly provisional; no session numeral; neutral low band; fail-safe preserved | **All four applied** — band is now "Different takes" |
| 4 | Prompt catalogue as locale-independent versioned source records with localized renderings | **Modelled** — FDD/TDD Amendment D, v2.4 |
| 5 | D-M4-01 to D-M4-12 in a decision table with seven dimensions | **`M4-Decision-Register.md`** — plus 8 later decisions |

Haptics and final sound playback are noted as deferred to device implementation, as you specified,
and are not claimed as met here.

---

## 2. Chemistry Cards, polished

The nine beats run in order, and each is labelled on screen as you play so the beat under review
is unambiguous:

**deal → prompt → turn → choice → pass → waiting → partner reveal → match/mismatch → next card**

Two prompts alternate, and the partner's answer is set so that **both a match and a mismatch are
reachable** without editing anything — press "Next card" after an outcome and the second round
resolves the other way.

**Card material**, replacing the placeholder geometry:

| Element | Treatment |
|---|---|
| Stock | Warm laid paper, three-stop gradient, with a fine diagonal grain |
| Printed border | Inner hairline at 12 px inset, warm brown at 30% |
| Edge thickness | Darker 3 px strips on the right and bottom, so the card has a body |
| Raking light | Diagonal highlight falling across the upper-left face |
| Typography | Fraunces 19.5 px at letterpress weight, warm near-black; label and index in 9.5 px tracked uppercase |
| Index mark | A small rotated diamond with a rule, bottom-left |
| Reverse | Deep oxblood with a bordered double-diamond emblem and its own inner border |
| Deck | Three visible card edges behind, rotated and dimmed, which lift as the card deals |
| Contact shadow | Soft ellipse where the card meets the stage |

**One rule clarification this forced, recorded rather than taken quietly.** The contact shadow is
**light occlusion by a physical object, not UI elevation.** The no-drop-shadow rule governs UI
planes in dark mode; a card lying on a lit stage that cast no shadow would read as a sticker.
Logged as **D-M4-13**.

**What is still not final:** the card has no illustration or printed ornament beyond the emblem,
and the paper is CSS rather than a scanned stock. It is near-production, not production.

---

## 3. Reduced Motion

A live toggle in the chrome of `G1`, `G4` and `G5`. Switch it and replay — it resets the beat so
the difference is directly comparable.

| Removed | Replaced by |
|---|---|
| Card travel, rotation and 3D flip | Instant state change, 120 ms opacity only |
| Avatar travel along the beam | Beam and avatars appear at their final positions |
| Press scale | Nothing — light and the check glyph carry it |
| Opponent breath | Static light at full |
| Reveal rise | 220 ms cross-fade |
| Pass and deal easing | 120 ms linear |

**Verification — state remains fully understandable.** Each of the three boards carries an
explicit beat label, and in reduced mode the copy also becomes more literal rather than less:

- Waiting changes from "Jordan is choosing…" to "Jordan is choosing. Still waiting." — because
  without the breath, an ellipsis is the only cue that anything is live, and an ellipsis is not
  enough.
- Who Is More Likely adds a stated beam reading — "Beam: level" or "Beam: tipped toward Jordan" —
  since the rotation that conveyed it is gone.
- Outcome copy states both answers explicitly rather than describing the motion: "Jordan said
  early, you said late. The seam stays."

That last pattern is the general rule and worth adopting beyond these three: **in reduced motion,
copy inherits the job the motion was doing.** Where full motion can afford to be evocative,
reduced motion must be literal.

---

## 4. Chemistry

Four changes, all applied:

**Band renamed to "Different takes."** The earlier "Little in common here" contradicted the
mismatch philosophy on the one surface that *summarises* the mismatches — a product cannot refuse
to punish disagreement in the reveal and then grade it in the result. It is a neutral band, never
`state.danger`, never a downward glyph.

**All thresholds explicitly provisional.** Evidence minimums and numeric eligibility alike are
configuration values with a review-due marker tied to closed beta, never compiled into
application code, and explicitly not product commitments (TDD B21).

**No session-level numeral at MVP** unless a separately documented and validated rule is
approved. The API returns no numeric session value before then, so no client can render one.

**Fail-safe preserved verbatim:** no documented rule and sufficient relevant evidence means no
displayed result — never zero, never inferred, never interpolated, never fabricated.

---

## 5. Prompt catalogue model

`M4-Prompt-Catalogue-Model.md`, bound as FDD D1 / TDD B20.

A prompt is a **locale-independent source record carrying no text**: identity, version, game,
intensity, option structure, dimension relevance, safety class, status. Option slots carry stable
**option keys** — scoring compares keys, never rendered strings. Text lives only in
**renderings**, one per locale, each tied to a specific source version with its own review state.

Why it matters beyond tidiness: FDD A2.1 already requires both players to answer the same prompt
version. **Parallel English and French libraries would make that a convention; one source record
makes it a schema guarantee.** Two players in different locales answering different prompts
becomes structurally impossible.

And safety classification is assigned once on the source, with **every rendering cleared against
it independently** — because register differs between languages, and a prompt cleared as
suggestive in English whose French rendering lands harder is the exact drift parallel libraries
would hide.

Four rules with teeth: a rendering over its character budget cannot reach `reviewed`; a
`machine_draft` can never reach `reviewed` without a human; servability is checked at **round
construction**, not render time; and a retired source is hidden from serving while its answered
history stays interpretable.

**Honest cost:** an authoring tool is now required rather than optional, because the
relationships exceed a spreadsheet once relevance and per-locale review states exist. That is M10
scope (D-M4-20).

---

## 6. Decisions

`M4-Decision-Register.md` — D-M4-01 to D-M4-12 with options, recommendation, rationale, MVP
impact, reversibility and M5 blocking, plus D-M4-13 to D-M4-20 from this round.

**20 decisions. Nothing blocks M5. One blocks M7** — D-M4-12, the per-dimension scoring rules,
because the engine has nothing to compute without them, and the fail-safe means nothing displays
until they exist.

**Two are expensive to change late**, and both are worth settling deliberately rather than by
default, because prompt authoring is the next large piece of work:

- **D-M4-02** — authoring Would You Rather first against its 28-character French option budget.
  Cheap now; after hundreds of prompts exist, discovering that a third of the concepts do not fit
  is a rewrite.
- **D-M4-14** — the catalogue model. High cost once authoring is under way.

---

## 7. Exit criteria

| Criterion | Result |
|---|---|
| Unique composition, gesture, material, reveal — all five | **Met**, playable |
| Answer, opponent-waiting, opponent-presence states | **Met** |
| Match, mismatch, round transition | **Met** |
| Intensity treatment | **Met** |
| **Reduced-motion equivalent** | **Met — live toggle on WYR, Cards, Balance**, state verified legible |
| Haptic behaviour | **Specified; deferred to device implementation** per your instruction |
| Sound behaviour | **Specified; deferred to device implementation** per your instruction |
| Reconnect / resume | **Met** |
| Live and turn-based | **Met** |
| Complete emotional sequence, 14 steps | **Met** |
| Chemistry rule framework | **Met**, with scoring rules deliberately unauthored |
| **Prompt catalogue model** | **Met** — FDD D1 / TDD B20 |
| Distinction test, monochrome, no text | **Met — pass**, thinnest pair flagged |
| Actual visual and motion prototype evidence | **Met** — five playable, one polished |
| **≥1 fully polished playable renderer** | **Met — Chemistry Cards**, near-production material, nine beats |

**13 met, 2 explicitly deferred by your instruction.** The exit gate is now satisfied on its own
terms: one renderer is polished, playable and demonstrates the full sequence.

---

## 8. Unresolved

| # | Issue | Owner | Blocking M5? |
|---|---|---|---|
| 1 | **Prompt catalogue unwritten** — 5 games × 4 levels × 2 locales, 28-char French floor on WYR | M4 content | No — **blocks M7** |
| 2 | Per-dimension scoring rules and band boundaries unauthored | M4 content | No — **blocks M7**; fail-safe holds meanwhile |
| 3 | Session-level rule unauthored; **no session numeral at MVP** | Deferred | No |
| 4 | Four renderers remain at placeholder art | M4 production | No |
| 5 | Chemistry Cards has no illustration; paper is CSS not scanned stock | M4 production | No |
| 6 | Sound assets not recorded; haptics unverified on device | Deferred to device implementation | No |
| 7 | Prompt authoring tool | M10 | No |
| 8 | WYR / Guess Me silhouette similarity | M4 production | No, but watch it |
| 9 | Québécois review of the new chemistry band labels and card prompts | Translation vendor | No |

---

## 9. Recommendation

**M4 is ready for final approval, and I recommend freezing it.**

The exit gate asked for at least one fully polished playable renderer and now has one: Chemistry
Cards runs all nine beats with card stock, edge thickness, raking light and letterpress
typography, and both match and mismatch outcomes are reachable by playing it. Reduced Motion is a
working toggle on three renderers, not a specification — and building it surfaced something
useful, that copy has to inherit the job motion was doing.

The chemistry changes are the ones I would defend hardest. Renaming the band closed a real
contradiction between two surfaces, and the catalogue model turns prompt parity from a promise
into a constraint the schema enforces.

**Two things I would not want approved silently.**

**The prompt catalogue is now unambiguously the critical path to M7.** The renderers are ready,
the model is defined, and the content does not exist — against a 28-character French budget that
will reject a lot of otherwise good ideas. Nothing after M4 moves faster than that authoring.

**Four renderers remain at placeholder art**, by your instruction. That is the right call for
M4, but it means M7 cannot begin game implementation on four of the five without a further art
pass, and the schedule reforecast due at M4 exit (CR-006) should carry that explicitly rather
than assuming one polished renderer generalises.

M5 has not started.

---

## 11. Production-art status of the four remaining renderers

> **Recorded at M4 approval, explicitly, so it cannot be assumed away.**

Chemistry Cards is the approved near-production proof. **Its effort is not a basis for estimating
the other four.** Card stock was, by some distance, the most tractable of the five materials:
flat, planar, expressible in layered CSS gradients, and lit by a single rake. The remaining four
each need craft that the Cards pass did not exercise.

| Renderer | Material | Why it is not comparable to Cards |
|---|---|---|
| Would You Rather | Hard directional light | Two opposed sources with a hard seam. The scene art is *lighting*, which cannot be faked with gradients at production quality |
| Red / Green Flag | Fabric | Weight, fold and settle on a soft body. Needs real animation craft or a rigged asset — the hardest of the five |
| Guess Me | Glass and shadow | Reflective plane with a prediction trail, lit from behind on reveal. Depth and refraction, not flat stock |
| Who Is More Likely | Mass and inertia | Physical beam under load. Needs motion that reads as weight, which is tuning rather than drawing |

**Each requires its own production-art pass**, and the four are not interchangeable in effort.
Treated as a distinct workstream in `SCHEDULE-REFORECAST.md`, gating M7 game implementation.

## 10. Status

M4 deliverable 6 of 6. **M4 COMPLETE AND APPROVED, baseline frozen 2026-10-15.** Active milestone
advanced to M5 — Engineering / Backend Foundation, stopping at its architecture decision gate.
