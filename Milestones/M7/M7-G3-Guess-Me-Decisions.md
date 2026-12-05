# M7 · G3 — Guess Me: the five specification decisions

**Status: the five decisions APPROVED 2026-11-11. The RENDERER APPROVED as the fourth
production M7 renderer, 2026-11-12. Controlling. The as-built record is §As built.**

The approval preserves, explicitly: the authoritative single-subject-per-round model with
server-assigned deterministic alternation that a reconnect or retry cannot alter;
role-aware accuracy (`predictor key == subject truthful key`) rather than generic
option-key agreement; the mismatch posture — the truthful answer **beside** the
prediction, never beneath it as a correction, with no red, glyph, shake, sound or
negative score; the pre-reveal privacy model, including that nothing discloses whether
the counterparty has answered; the demonstrated failure/retry behaviour from **both**
roles; the non-drag accessible route on the same authoritative path; Reduced Motion's
upper/lower relationship without travel; full textual option parity (0030's
semantic-option scope does **not** cover Guess Me); and chemistry provenance only, with
**D-M4-12 still OPEN**.

M4 §3.3 froze the game's four axes and is unedited. Five questions it did not settle
blocked implementation; they were put as one decision table and answered, with
refinements. This records the answers and what they are binding on.

`M4-Game-Specifications.md` §3.3 remains the composition source. **Where this document
and a frozen M2/M4 baseline differ, this governs** — the baselines record what was
approved at the time and are not edited.

---

## 1 · Round subject — one authoritative subject per round, assigned by the server

Each Guess Me round has **one authoritative subject**. The subject gives their own
truthful answer; the other participant **predicts** the subject's answer. Across the
session the subject role **alternates**, so both participants experience both roles.

* `subject_user_id` is recorded on the authoritative round (`app.game_rounds`).
* The subject is assigned **server-side**, at round construction. The client never
  chooses the subject, who answers truthfully, or who predicts — there is no parameter
  through which it could.
* Assignment is **deterministic for an already-created round**: retries, reconnects and
  resume return the same subject and never reassign it. The column is immutable once
  written.
* Alternation is fair and deterministic across the session: the first subject is derived
  from the session itself (so it is neither always the inviter nor always the lower id),
  and each later round takes the participant who was **not** the previous subject.
* **One answer per user per round is preserved.** Participants are not expanded to two
  values each.

## 2 · Answer semantics — ordinary option keys, meaning from the round role

Both stored answers remain ordinary stable prompt `option_key` values. Their meaning is
determined by the authoritative round role:

| Role | The stored key is |
|---|---|
| **subject** | their truthful answer |
| **predictor** | their prediction of the subject |

### `prompt_option_slots.is_correct_for` is REMOVED

A renderer-required domain correction under rule 78. The column was a catalogue-level
"correct answer" pointer; Guess Me's truth is **participant-specific and per round** —
the subject's own answer — which a column on an option slot cannot express. A misleading
schema column is not retained merely because it already exists.

**Proof of non-use, taken before the drop (2026-11-11):** a search of
`Implementation/` for `is_correct_for` returns exactly two places — its definition and
comment in `0024_prompt_catalogue.sql`, and one explanatory comment in
`tests/hosted/wiml_prompts.sql`. No domain function, edge function, SQL suite, hosted
suite or Dart file reads or writes it. The drop is its own migration (rule 53), after
the expand migration that adds the subject model. `M4-Prompt-Catalogue-Model.md` still
mentions the column; it is a frozen baseline and is not edited — this document governs.

### Agreement is role-aware

Guess Me agreement is **prediction key == subject's truthful key**. It is not generic
pair-preference equality: the comparison is the same arithmetic, but what it *means* is
"the prediction was accurate", and it is only defined when the round has a subject. The
domain-aware reveal model (`Reveal.agreedIn`) is extended accordingly. Permanently
tested:

* predictor chooses the subject's truthful option → **accurate guess**;
* predictor chooses another option → **inaccurate guess**;
* reversing which participant is the subject does not change the semantics;
* retry / reconnect does not change the subject or the outcome.

**An inaccurate prediction is never framed as user failure.**

## 3 · Chemistry evidence — PROVENANCE only

| Contribution | May be used as |
|---|---|
| **Subject's truthful answer** | preference / dimension evidence, per that prompt's approved relevance metadata |
| **Predictor's answer** | a **prediction** — never the predictor's own preference |
| **Prediction accuracy** | may later contribute to the approved game-alignment / Guess Me evidence model |

This establishes **evidence provenance only**. It does **not** establish scoring
weights, compatibility percentages, numeric values, band thresholds or any session-level
chemistry formula. **D-M4-12 remains OPEN**; `app.chemistry_rules` and
`app.chemistry_dimension_bands` stay empty and the server presentation gate continues to
return `unavailable` (rule 77). Regression coverage proves a predictor's guess cannot
enter preference evidence as though it were their own answer, with paired positive
controls (rule 74).

## 4 · Mirror orientation — a HORIZONTAL axis

A horizontal mirror / dividing line with:

* **YOU — the prediction region — above**, lit;
* **THEM — the subject region — below**, held in shadow before reveal;
* the prediction gesture crossing **downward** through the mirror line.

No side-by-side vertical split. The asymmetric lighting is part of the composition, not
decoration.

**Four-axis distinction against Would You Rather** (the thinnest pair, flagged at M4):

| | Composition |
|---|---|
| **Would You Rather** | left / right opposing worlds, a **vertical** seam, symmetric light |
| **Guess Me** | upper / lower **asymmetric** mirror, a **horizontal** axis |

If the two silhouettes can be confused, Guess Me fails M7 regardless of whether its
prompts differ.

## 5 · Mismatch reveal — M4 governs; M2's "beneath" is SUPERSEDED for the mismatch state

On an inaccurate guess, the subject's truthful answer rises **beside** the prediction.
It does **not** appear beneath it in a way that reads as *wrong answer → corrected
answer*. `M2-Game-Visual-Language.md`'s earlier "beneath" wording is superseded for the
mismatch state by this decision; the M2 file is frozen and is not edited.

Non-punitive, as everywhere (rule 24): no red, no ✗, no error sound, no shake, no
"wrong" language, no correction framing, no negative score. The reveal says **"You
guessed one thing. They chose another."** — never "You were wrong."

For an accurate prediction, the two **converge onto one axis** per the approved M4 match
treatment.

---

## Privacy before reveal

Before the authoritative reveal:

* the predictor does not receive and cannot infer the subject's truthful answer;
* the subject does not receive and cannot infer the predictor's prediction;
* nothing exposes answer timestamps, progress state revealing who answered, the
  counterparty's option, accuracy, or a latent reveal state.

Both contributions become mutually interpretable only at the authoritative reveal
condition. **The role itself is not private** — both participants know who the subject
of a round is; that is the game.

## Option and localization parity

Guess Me uses **actual textual prompt options**, so the full option-rendering parity
requirement applies. **Migration 0030's participant-semantic exception for Who Is More
Likely does not apply to Guess Me.** A mixed-locale session may use a prompt only when
the prompt **and every option** rendering for both participants' locales is reviewed and
servable. No fallback.

## Accessibility

* An accessible equivalent to the cross-mirror drag exists and takes the **same
  authoritative submission path** (one `onAnswer` call site, counted).
* Screen readers communicate: whether the user is **subject or predictor**; the
  available options; the committed choice; the waiting state; the reveal outcome —
  without punitive accuracy language.
* Reduced Motion preserves the upper / lower mirror relationship and the reveal
  semantics without requiring travel animation; copy inherits the job motion was doing
  (rule 37).

## Renderer identity, as specified

| Axis | Guess Me |
|---|---|
| **Composition** | Horizontal asymmetric mirror — lit above, shadowed below |
| **Gesture** | The prediction crosses **downward** through the mirror line |
| **Material** | Glass, shadow and reflection — a darkened reflective plane, a faint trail |
| **Reveal** | Their side lights from behind and the subject's answer rises; accurate guesses converge, inaccurate ones resolve **beside** one another |

It reuses neither Would You Rather's environmental diptych nor Chemistry Cards'
physical-card vocabulary, and imports no other renderer (rule 79).

## Checkpoint

Work **stops at the Guess Me production visual/device checkpoint**. Android evidence is
required for at least: (1) predictor initial state; (2) subject initial state;
(3) prediction gesture; (4) committed prediction; (5) truthful subject answer;
(6) waiting; (7) accurate reveal; (8) inaccurate reveal; (9) reversed subject role on a
later round; (10) Icebreaker; (11) higher intensity; (12) Reduced Motion; (13) 180%
text; (14) fr-CA; (15) accessible non-drag interaction; (16) text-hidden monochrome
silhouette beside the Would You Rather silhouette.

**Red / Green Flag does not begin until Guess Me is approved. M8 does not begin.**

### Renderer status (supersedes the table in `M7-G5-Who-Is-More-Likely-Decisions.md`)

| Game | Status |
|---|---|
| Chemistry Cards | **approved** |
| Would You Rather | **approved** |
| Who Is More Likely | **approved** |
| Guess Me | **APPROVED** (2026-11-12) |
| Red / Green Flag | **next** — authorized for specification check |


---

# As built

What exists, where the evidence is, and what is still open. Written at the checkpoint, so
the product owner is reviewing the thing rather than a description of it.

## The domain, hosted

| | |
|---|---|
| `0031_round_subject_model.sql` | **Applied, DEV.** The expand step: `app.game_rounds.subject_user_id`, `app.game_round_models` (which games have a subject), server-side assignment and alternation in `app.construct_game_round()`, immutability enforced on the table as well as in the function, and `app.game_answer_provenance` (own answer vs prediction) |
| `0032_drop_is_correct_for.sql` | **Applied, DEV.** The contract step, alone in its own migration: `app.prompt_option_slots.is_correct_for` dropped. **Hosted proof: the column is gone (0 rows in `information_schema.columns`), and no function body mentions it** |
| `games-round` | **v5** — returns the round's `role` for the calling participant |
| `games-reveal` | **v4** — role-aware agreement |
| Catalogue | 11 `m7-guessme-fixture` prompt sources on DEV, approved for **verification only** (7 icebreaker, 2 romantic, 2 flirty). Rule 39's human review is not bypassed by a verification fixture |

**The client never chooses the subject**, and that is a property of the signatures rather
than a validation: no function takes a subject as a parameter. The first subject derives
from the session id — neither always the inviter nor always the lower user id — and each
later round takes whoever was *not* the previous round's **stored** subject, so a retry or
a resume cannot shift the alternation.

## The renderer

`app/lib/features/play/guess_me/` — `guess_me_stage.dart` (the stage, the phases, the
gesture, the accessible route) and `mirror.dart` (the geometry and the painter). It
imports no other renderer; `test/renderer_distinction_test.dart` fails if that changes.

| Axis | As built |
|---|---|
| **Composition** | A horizontal mirror. The prediction region lit above, the subject region in shadow below, the axis measured rather than assumed |
| **Gesture** | The prediction is carried **downward across the axis**; selection alone never commits, and the undo stays until it does |
| **Material** | Dark glass — a sheen that gathers toward the axis, a reflected pool, a flare at capture, a backlit presence on the far side |
| **Reveal** | The far side lights from behind and the subject's answer rises; an accurate prediction converges onto the axis, an inaccurate one resolves **beside** it |

**Non-punitive throughout** (rule 24, decision 5): no red, no ✗, no error sound, no shake,
no "wrong", no correction framing, no score. An inaccurate prediction reads as *you
guessed one thing, they chose another*.

## Two composition defects found ON A DEVICE, not by a test

Both were invisible in widget tests and obvious in a screenshot. Each is now covered by a
regression test that fails on the old geometry.

1. **The lit pool aimed at the wrong place.** The stage's pool was positioned from a
   constant while the options were laid out from a measurement, so on a real screen the
   light and the choices drifted apart. Fixed by aiming the pool from the same
   measurement the options use.
2. **The footer controls were drawn through the far-side figure** — "Next question"
   crossed its neck, and at 180% text the controls crossed its head. The figure was
   placed from the bottom of the screen, which is also where the footer is. It now stands
   between the resting guess and the footer, with its shoulders beginning where the footer
   does, so a control lies on its body and never across its face.

## The commit lifecycle defect, and what it was NOT

The first checkpoint capture stopped on a round where the stage, having committed, never
reached waiting. The product owner directed a full timing diagnosis before any patch:
**local action → HTTP request → status → authoritative server state → client
reconciliation → rendered state.**

**The root cause was the environment.** `C:` on the review machine reached 100% full (752
MB free of 400 GB). The emulator's `screencap` returned zero bytes, `logcat` came back
empty, `uiautomator` hung, and the emulator finally refused to start at all —
*"not enough disk space to run avd"*. The AVD was moved to `D:` at the product owner's
direction, freeing 56 GB, and the device has been healthy since.

`tests/hosted/commit_timeline.sh` then walked one commit end to end from **both** chairs
on the healthy device. Every boundary held: the stage reached "Waiting for Bob." on the
next read, the client logged `api.completed … status: 200` with its correlation id, and
the server held the answer. **The failure does not reproduce.** It is not claimed as
proven-environmental — the exact moment the disk filled cannot be established — but it
does not reproduce, and the correlation with the wedge is exact.

**What it did expose was real, and is fixed (CR-037).** A refused answer returned the
choice to merely *placed* in silence, because the only failure notice lived in the Play
lobby. A game stage now surfaces its own recoverable failure, `AnswerCommit` separates
*did this request succeed* from *does the server have their answer*, a `locked` answer
**reconciles forward** rather than asking the player to answer again, and retry re-enters
the single `onAnswer` call site so it can never send a different option. The shared fix
reaches all four renderers.

## Verification

| | |
|---|---|
| Local SQL | 32 migrations · 22 suites · **142 PASS**, 0 failures, on a clean throwaway Postgres |
| `tests/sql/220_guess_me_subject.sql` | 9 checks: assignment, alternation, immutability under retry, provenance, and the `is_correct_for` removal with its proof of non-use **before** the drop assertion |
| Hosted two-user E2E | `tests/hosted/guessme_e2e.py` — **96 checks, 0 failures** against the Canadian DEV project with real Auth JWTs |
| Flutter | **241 tests pass**, analyzer clean |
| CI gates | logging-rule · schema-qualification · firebase-allowlist · harness-integrity (18 checks) · migration-lint — **all PASS** |
| Rollback / recovery | **RUN AND PASSED**, in a throwaway `postgres:15` container with the repository mounted read-only: migration atomicity across all 32, logical dump and restore, the restored database still passing its invariants, and the audit ledger still append-only. Repeatable as `tests/ci/rollback_recovery_container.sh` |

### Destructive-migration authorization is per migration, not per job

Migration-lint used to pass only with a job-wide `MIGRATION_DESTRUCTIVE_APPROVED=yes` — a
flag that authorizes every destructive change landing after it, including one nobody
looked at. CI set no such flag, so **CI was in fact failing**. Authorization now lives in
`supabase/migrations/DESTRUCTIVE-APPROVALS.md`, naming each destructive migration, who
authorized it, when, and against which decision. The environment variable survives as an
escape hatch that **announces itself in the run output**. No applied migration was edited
(rule 53). Verified: unregistered → exit 1; registered → exit 0.

## Three harness defects fixed, because evidence is only evidence if it is of the right thing

Found while capturing, and all three could have produced a filed capture that proved
nothing:

1. **A session was created for the wrong game.** The invite tap lands on a list
   *position*, and the Play list shifts down when an invitation row appears above it. One
   run accepted a **Would You Rather** session and was filing it as Guess Me evidence. The
   harness now asks the server what game it actually created, and stops if it is not
   Guess Me.
2. **A stage that states no role no longer cascades.** One round opened without a role and
   every later step ran out of step against it. The harness now waits for the role, dumps
   the accessibility tree if it never arrives, and stops the run.
3. **An fr-CA check failed against a rendering that was correct.** `python -I` ignores
   `PYTHONIOENCODING`, so the French prompt was written out in the console code page and
   read back as a decode error. `tests/hosted/mgmt_sql.py` now sets UTF-8 itself.

New harness files: `tests/hosted/guessme_evidence.sh` (the 16-item capture),
`tests/hosted/mgmt_sql.py` (one statement against DEV) and
`tests/hosted/silhouette_pair.py`, which **refuses** an input carrying colour — a standard
frame placed beside a silhouette would look like a pass and prove nothing.

## Open, and deliberately not decided here

* **How a subject-model round counts toward a dimension's evidence minimum.**
  `app.pair_relevant_evidence` is unchanged; provenance is exposed and nothing consumes
  it. That is a **D-M4-12** question and D-M4-12 is **OPEN** — no rule, no band, no
  numeral, no percentage was invented to make the engine look finished (rule 77).
* **The 24 renderer fr-CA strings are unauthored pending human review** (rule 9, rule 39),
  so an fr-CA device falls back to English for them. The fixture prompts' French is
  likewise unreviewed. Deliberate, and not shippable as it stands.
* **Sound.** M4 §3.5's cue is deferred on the same footing as the other three renderers'.
* **A DEV review token expires after an hour** and the client falls back to sign-in, which
  would discard an active game context. Carried forward to the authentication/session-resume
  validation gate (rule 79), not expanded into here.
* **CR-036, the same day:** every game now has a **backdrop art slot**
  (`app/assets/backdrops/<game>.png`), and backgrounds are supplied rather than painted in
  code. All five slots ship empty, so this renderer looks exactly as captured. **When art
  is dropped into Guess Me's slot, its silhouette changes and item 16 must be re-captured**
  before the four-axis result stands.
