# M7 — Game Engine: exit report

**Date: 2026-11-12. Status: APPROVED / COMPLETE. M7 BASELINE FROZEN 2026-11-12.**

Everything below was executed. Nothing is claimed that was not run.

---

## 1 · Red / Green Flag — final result

**Built, and at the production visual/device checkpoint with 18 of 18 evidence
items captured, FAILURES 0** across the main capture, the silhouette pass and
the targeted large-text pass. Evidence: `hosted-evidence/m7-rgf/`.

The fabric, after the refinement pass directed on 2026-11-12, models all four
required cues: a cubed hold at the attachment so the hoist cannot slide; a
tension front on its own controller travelling hoist→fly on every acceleration;
ring damping that falls off with distance from the attachment, so the fly
overshoots and settles after the hoist is still; and a dominant/secondary fold
hierarchy whose spacing opens with speed and tension, lit from the sampled
surface slope.

**The material judgement is the product owner's, not this report's.** On a
device at normal scale it reads as cloth hanging from a pole — constrained
hoist, drooping and lagging fly, fold structure that moves with the throw. It
reads as a somewhat **heavy** cloth, closer to felt than to light flag fabric.
It does not read as a warped polygon, so **no animation dependency is
proposed**.

## 2 · Five-game status

| Game | Hosted two-user E2E | Production visual/material | Four-axis | Status |
|---|---|---|---|---|
| Chemistry Cards | PASS | approved | PASS | **APPROVED** |
| Would You Rather | PASS | approved | PASS | **APPROVED** |
| Who Is More Likely | PASS | approved | PASS | **APPROVED** |
| Guess Me | PASS | approved | PASS | **APPROVED** |
| Red / Green Flag | PASS | approved | PASS | **APPROVED** |

## 3 · Four-axis distinction

**PASS for all five, and the comparison is a single artefact rather than an
argument**: `hosted-evidence/m7-rgf/18-five-renderer-silhouettes.png`, five
device captures in the silhouette build — greyscale, every text layer invisible
— placed side by side by a tool that **refuses any input carrying colour**, so a
standard frame cannot be slipped in among them.

| Game | Composition | Gesture | Material | Reveal |
|---|---|---|---|---|
| Chemistry Cards | centred deck and hand | flip and pass to centre | card stock | turning in place |
| Would You Rather | vertical seam, two worlds | select a half | hard directional light | inward, horizontal |
| Who Is More Likely | horizontal beam on a fulcrum | push weight along an axis | mass and inertia | tilting, rotational |
| Guess Me | horizontal mirror, lit above / shadowed below | cross the axis **downward** | glass and shadow | rising from behind |
| Red / Green Flag | a floor, with objects standing on it | throw **upward**, momentum plants | fabric | planting from opposite sides |

No two share a row. The pair M4 flagged as thinnest — Would You Rather and
Guess Me — is resolved on composition and lighting symmetry, visible in the
comparison. **The Chemistry Cards silhouette did not exist before today**; that
renderer predates the silhouette flag, so the capture was taken for this gate
(`hosted-evidence/m7-cards-silhouette/`).

## 4 · Multiplayer / E2E

**`tests/hosted/m7_exit_e2e.py` — 90 checks, 0 failures, 0 residency refusals**,
against the hosted Canadian DEV project as two separate authenticated synthetic
accounts. Per game, for **all five**: a round is served only once both are
ready; both participants receive the **same** source and version; before the
second answer the first answerer is sent nothing about the other; after it both
receive both keys; an identical retry is idempotent and a different one is
refused with 409; the session completes.

The privacy negative is **paired with its positive control** (rule 74) in every
game: "nothing was disclosed" is only worth something because the same endpoint
is shown disclosing once the server releases.

Deeper per-game suites remain: `game_session_e2e.py` (Would You Rather),
`guessme_e2e.py` (Guess Me, 96 checks).

## 5 · Accessibility and Reduced Motion

* **Every renderer has a non-gesture route on the same authoritative path.**
  One `onAnswer` call site per renderer, asserted by counting it, so an
  accessible route cannot become a shortcut around domain state.
* **Red / Green Flag is playable without colour, without throwing and without
  fabric animation.** The accessible labels name the **shapes** — "Red flag, a
  swallowtail" and "Green flag, a square banner" — so colour is never the sole
  accessible label, and the silhouette capture shows the two distinguishable
  with colour removed.
* **Reduced Motion** captured on device for Red / Green Flag through choosing,
  planted and reveal, and previously for the other four.
* `renderer_accessibility_test.dart`, `wiml_semantics_test.dart` and
  `renderer_copy_test.dart` run in the suite below.

## 6 · Final test totals — all executed today

| | |
|---|---|
| Flutter | **248 tests pass**, analyzer clean |
| SQL suites | **22 suites · 142 assertions · 0 failures**, 32 migrations on a clean containerised database (`tests/ci/sql_suites_container.sh`) |
| Hosted five-game E2E | **90 checks · 0 failures** |
| Hosted Guess Me E2E | 96 checks · 0 failures (2026-11-11) |
| Device evidence | Red / Green Flag **18/18**, Guess Me **18 items**, FAILURES 0 |
| CI gates | logging-rule · schema-qualification · firebase-allowlist · migration-lint · harness-integrity (18 checks) — **all PASS** |
| Rollback / recovery | **PASSED** in container: migration atomicity across all 32, logical dump and restore, invariants on the restored database, audit ledger still append-only |

## 7 · Unresolved blockers and change requests

1. **The Supabase DPA response (M5 criterion 10)** remains outstanding. It is
   **not complete, waived or N/A** (rule 69), and M5 stays administratively
   open on it.
2. **D-M4-12 is OPEN.** `app.chemistry_rules` and
   `app.chemistry_dimension_bands` ship **empty**; every dimension resolves to
   `unavailable`. No scoring formula, band or percentage was invented by any
   renderer decision.
3. **fr-CA renderer-owned strings are unauthored** pending human review (rules
   9 and 39), so an fr-CA device falls back to English for them. Fixture French
   is likewise unreviewed. Required before Quebec/public readiness, not before
   this gate.
4. **CR-036 backdrop slots ship empty.** When art is dropped into a game's slot
   its silhouette changes and **that game's four-axis capture must be re-taken**.
5. **A DEV review token expires after an hour** and the client falls back to
   sign-in, which cost two capture runs. Carried to the
   authentication/session-resume validation gate: production token expiry must
   not silently destroy a game in progress.
6. **Sound is deferred** for all five renderers. No audio dependency was added.
7. **Four renderers' prompt catalogues are DEV fixtures only.** Authoring is the
   parallel workstream's; fixture status never makes a prompt
   production-servable.

## 8 · Is M7 PASS?

**M7 PASSES. APPROVED and COMPLETE, baseline frozen 2026-11-12.**

All three conjunctive gates are satisfied for all five MVP games: hosted
two-user E2E, production visual/material treatment, four-axis renderer
distinction. Red / Green Flag's production treatment was approved on
2026-11-12; its heavier, felt-like cloth is accepted, and **no animation
dependency is to be added solely to lighten it**.

**The multiplayer game engine is implemented and verified.**

### What the approval preserves

Constrained hoist · lagging free fly · tension propagation · fold hierarchy ·
throw and plant behaviour · swallowtail red against square green · shape →
glyph → colour · dedicated game-material colours · greyscale playability · the
accessible route on the same authoritative answer path · Reduced Motion ·
hosted two-user behaviour.

### Game development is PAUSED

No further games, no redesign of the five approved renderers, no invented
chemistry scoring, no game-backend expansion, no filling of CR-036 slots, and no
visual polishing merely because improvement is possible. **Shared app changes
must continue to run the existing game regression suites.**

### The unresolved items stay at their own gates

The Supabase DPA response · D-M4-12 · human-reviewed fr-CA renderer strings ·
the production prompt catalogue · CR-036 artwork slots · production
auth/session-refresh behaviour · deferred sound. **None is closed by this
approval**, and none reopens M7 unless later work causes an actual M7
regression.

**M8 has not begun and is not authorized.**
