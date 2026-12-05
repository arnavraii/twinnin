# M4 — Exit Report

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | Superseded by `M4-Final-Exit-Report.md` | 2026-10-15 | Product owner |

M4 — Game Experience Prototype.

**Playable prototypes: https://claude.ai/artifact/JcFznmS9qmXBhPeSisKzHm** — 16 boards, five of
them genuinely playable. Private; nobody else can open it until shared from the page's Share menu.

**M5 has not started. No production Flutter or application scaffolding, no production backend, no
infrastructure.**

---

## 1. Prototype evidence, not prose

The brief was explicit: prove the game experience is **genuinely interactive and visually
differentiated** rather than questions on attractive screens, and provide **actual visual and
motion prototype evidence** at the gate.

**All five renderers are playable.** Press Play on any of `G1`–`G5`, make a choice, and the real
sequence runs: press feedback at 90 ms, lock with the chosen side holding light and the other
dimming, the opponent-waiting breath at 2,400 ms, then the reveal at 480 ms with both answers
arriving together. Each has its own timers, its own state machine, and its own transform axis.

| Board | Gesture that works | Motion you can see |
|---|---|---|
| `G1` Would You Rather | Tap either half | Seam holds on mismatch, dissolves on match; unchosen half dims to 44% |
| `G2` Red / Green Flag | Tap a flag to throw it | Flag lifts 96 px and plants on a settle curve; the other drops to 34% |
| `G3` Guess Me | Tap a guess | Guess crosses the mirror line downward and scales to 0.84; their side lights from behind on reveal |
| `G4` Chemistry Cards | Tap the card | Real 3D flip on Y over 560 ms, then both answers in the centre |
| `G5` Who Is More Likely | Push either avatar | Avatar travels the beam and the beam tilts; on a mismatch it returns **level** |

Five different gestures, five different transform axes, five different reveal paths — and you can
feel the difference rather than read about it.

---

## 2. The distinction test

Run as specified: **all text removed, pure monochrome.** Board `Distinction`.

**Result: pass.** Five silhouettes that cannot be mistaken for one another — a vertical split, a
spotlight with objects grounded at the base, a horizontal mirror with one side dark, a centred
overlapping deck, and an off-level beam. None of them reads as a settings screen.

**One honest qualification.** The weakest pair is **Would You Rather and Guess Me**: both are
two-zone compositions with a dividing line and a circle on each side. They separate on **axis**
(vertical vs horizontal) and on **lighting symmetry** (Guess Me keeps one side dark until the
reveal). That is a real distinction, but a thinner one than the other three. I have flagged it on
the board rather than claiming a clean sweep, and it is worth watching in production — if Guess Me
drifts toward a symmetric layout, it collapses into Would You Rather.

---

## 3. Sixteen aspects × five games

All defined in `M4-Game-Specifications.md` §3, and visible on the `States` board as an 11-state
matrix across all five.

The split that makes it work: **composition, gesture, material and reveal path are unique; every
other aspect is shared.** Waiting behaviour, beat timing, intensity system, round transition and
mismatch posture are identical in all five, which is what stops five renderers becoming five
products.

Worth surfacing three specifics:

- **Opponent presence differs meaningfully per game.** In Guess Me their silhouette *is* the
  presence cue; in Who Is More Likely their avatar is already on the beam at 60% — the most
  present of the five. That is composition doing work, not decoration.
- **Reduced motion removes movement, never the state change.** Every game has a specified
  reduced form, and every state remains distinguishable without motion — which is also what makes
  the games work for a screen-reader user.
- **Backgrounding never forfeits.** Only an explicit foreground dismissal does, and the
  confirmation states what the other player will see. Turn-based has no forfeit at all, which is
  why it is the correct fallback when a live session breaks.

---

## 4. The complete emotional sequence

All fourteen steps, across `Seq1`–`Seq4`:

invitation → lobby → ready → entrance → question → choice → waiting → reveal → reaction → next
round → escalation consent → final result → chemistry → Keep Talking → outcome.

Four moments carry the sequence, and each is annotated on its board:

**The ready check** is the only point in the product where two people commit to the same thing at
the same instant. It is what makes the entrance feel like a curtain rather than a screen load.
Starting on a timer would save seconds and cost the whole effect.

**Both answers arrive together at the reveal** — in every game. Staggering would imply one
mattered more, which is the wrong statement in a mutual-discovery product.

**The escalation has no pending state.** The light simply holds, and a decline is
indistinguishable from a level never offered. It is the one beat the product deliberately does
*not* animate, because a visible wait leaks the private answer through its own duration.

**The non-mutual outcome is one screen for every decline combination** — yours, theirs, or both.
Any difference, including which screen appears, is itself the disclosure.

---

## 5. Chemistry rule framework

`M4-Chemistry-Rule-Framework.md`, and the `Chemistry` board.

Five dimensions, a **per-prompt** relevance model, provisional minimum-evidence thresholds, and
four ordered presentation bands.

**The reading that matters:** run down the Would You Rather column of the relevance table. Five
rounds of it produce evidence for humour and game alignment, a little for how you talk, and
**nothing at all** for lifestyle or dating intent. That is exactly why the M3 screen showing them
as 66 and 62 was inventing data — and the framework now makes the unavailable outcome structural
rather than a matter of discipline.

**What I did not do, per your instruction:** I have not invented numerical precision to make the
prototype look finished. Three things are explicitly **not authored**: the per-dimension scoring
rules, the band boundaries that depend on them, and the session-level rule.

**The honest consequence: there is no session-level numeral at MVP.** The big gold number does not
come back until a documented rule and sufficient evidence both exist. Until a dimension has both a
rule and a minimum, it displays nothing at all — absent rules mean an absent dimension, not a
guessed one.

---

## 6. M4 exit criteria

| Criterion | Result |
|---|---|
| Unique composition, gesture, material, reveal — all five | **Met**, and playable |
| Answer state, opponent waiting, opponent presence | **Met** — specified and running |
| Match reveal, mismatch reveal, round transition | **Met** |
| Intensity treatment | **Met** — `Intensity` board, four levels |
| Reduced-motion equivalent | **Specified** per game; not demonstrated live |
| Haptic behaviour | **Specified** per game; cannot be demonstrated in a web prototype |
| Sound behaviour | **Specified** per game; no assets recorded |
| Reconnect / resume | **Met** — `Resume` board |
| Live and turn-based | **Met** — side-by-side comparison |
| Complete emotional sequence, 14 steps | **Met** — `Seq1`–`Seq4` |
| Chemistry rule framework | **Met**, with three pieces explicitly unauthored |
| Distinction test, monochrome, no text | **Met — pass**, with one thin pair flagged |
| Actual visual/motion prototype evidence | **Met** — five playable renderers |
| **Exit gate: ≥1 fully polished playable prototype** | **Five playable.** Whether any is *fully polished* is your call |

**11 met, 3 specified-but-not-demonstrable.** Haptics and sound cannot be shown in a web
prototype at all; reduced motion could be shown but would need a toggle I have not built.

---

## 7. Unresolved

| # | Issue | Owner | Blocking M5? |
|---|---|---|---|
| 1 | **Per-dimension scoring rules and band boundaries not authored** | M4 content | No — fail-safe means nothing displays until they exist |
| 2 | Session-level rule not authored; **no session numeral at MVP** | M4 content | No |
| 3 | Per-prompt relevance tags for the real catalogue | M4 content, as prompts are written | No |
| 4 | **The prompt catalogue itself is not written** — and it is bilingual | M4 content | **Yes, for M7** — the engine has nothing to serve without it |
| 5 | Sound assets not recorded | M4 | No |
| 6 | Haptics unverified on device | M5 onward | No |
| 7 | Reduced-motion forms not demonstrated | M4 production | No |
| 8 | WYR / Guess Me silhouette similarity | M4 production | No, but watch it |
| 9 | Game art is geometric placeholder, not final illustration | M4 production | No |

**Item 4 is the real one.** The renderers work; the catalogue they render does not exist. Five
games × four intensity levels × two languages, with a 28-character French option budget on the
tightest game, is the largest remaining content task in the project and it is on the critical path
to M7.

---

## 8. Recommendation

**M4 is ready for approval on the differentiation question, and I would approve it on that
basis.** The five renderers are genuinely interactive, genuinely different, and pass the
monochrome distinction test. The emotional sequence is complete. The chemistry framework is honest
about its own gaps.

**Two things I would not want approved silently.**

The exit gate asks for **at least one fully polished playable prototype**. I have delivered five
*playable* prototypes with placeholder geometric art. The interaction, motion, timing and state
logic are real; the illustration is not. If "fully polished" means final art, **none of the five
meets it yet** and M4 is not complete. If it means the experience is proven and differentiated,
all five do. That is your judgement, not mine, and I would rather ask than assume.

And **the prompt catalogue is the project's largest remaining content risk.** The renderers are
ready for prompts that have not been written, in two languages, against a 28-character budget that
will reject a lot of otherwise good ideas.

M5 has not started.

---

## 9. Status

M4 deliverable 3 of 3. **Stopped at the M4 approval gate as instructed** — M5 has not started, no
production Flutter or application scaffolding exists, no production backend, no infrastructure.
