# M7 · G5 — Who Is More Likely: the five specification decisions

**Status: APPROVED by the product owner, 2026-11-10. Implemented and evidenced.**

M4 §3.5 froze the game's four axes and is unedited. Five questions it did not settle
blocked implementation; they were put as one decision table and answered. This records
the answers, what they are binding on, and the two consequences found while building.

`M4-Game-Specifications.md` §3.5 remains the composition source. **Where this document
and a frozen M4/M1/M3 baseline differ, this governs** — the baselines record what was
approved at the time and are not edited.

---

## 1 · Participant representation — token-driven, non-photographic

Each participant is a **physically weighted token**: a turned piece with an elliptical
face, a visible side wall, a lit rim and a contact shadow, carrying a minimal identity
treatment (an incised initial).

**They are game pieces with mass, not circular profile avatars placed on a beam.** The
production treatment communicates weight, contact, inertia, physical presence and
participant distinction. No profile media, no profile-photo schema, no photo
verification and no media workflow was added — photo verification is not in MVP
(rule 64), and `test/renderer_distinction_test.dart` fails if the renderer reaches for
`photoUrl`, `avatarUrl` or `imageUrl`.

If richer profile media arrives in a later milestone it goes **on the face of the
token**; the mechanic does not change.

## 2 · `avatar_pick` semantics — `self` and `counterparty`

Two stable, locale-independent keys. **No participant user ids as answer keys, and no
participant names in the prompt catalogue.** Names are presentation only, resolved by
the renderer from authoritative session state, so a later display-name change cannot
alter the meaning of a historical answer.

The keys are never logged. Rule 50's deny list already covers the semantic families —
choice, selection, vote, consent, decision — and an option key *is* the answer (rule 78).

### Consequence found while building: agreement is INVERTED for this game

`self` and `counterparty` are relative to **whoever answered**, so two people who name
the same person answer with *different* keys:

| Alice | Bob | both named | agree? | keys equal? |
|---|---|---|---|---|
| `self` | `counterparty` | Alice | **yes** | no |
| `counterparty` | `self` | Bob | **yes** | no |
| `self` | `self` | each other's opposite | no | yes |
| `counterparty` | `counterparty` | **each other** | no | yes |

`Reveal.matched` was `ownOptionKey == otherOptionKey` and would have been **exactly
backwards** here: celebrating disagreement, levelling the beam on agreement, and
announcing the opposite to a screen-reader user. It is now `Reveal.agreedIn(GameType)`,
which **requires** the game and has no second form that can be called without it. The
last row is M4's named case — "the right picture for two people who each named the
other" — and is the one a naive comparison would have called a match.

## 3 · Counterparty presence — present, static, neutral until reveal

The counterparty token is visibly on the stage before the reveal, as M4 requires. It
discloses nothing: not whether they answered, not when, not which option, not the
direction or magnitude of their push. No backend state was added to animate them.

## 4 · Play model — turn-based, and the beam holds the LOCAL tilt

M4's "the beam holds your tilt until they push" means the beam holds **the local
participant's own committed tilt** while waiting. The counterparty's push does not
become visible when they answer. Both contributions resolve together on the server's
reveal, and the level return for opposing pushes is a **reveal outcome** that must not
be inferable before it.

### The shared-object privacy invariant

> **Before the authoritative reveal, every non-neutral movement or state change visible
> to a participant is derivable solely from that participant's own action.**

This is the only renderer that needs it, because it is the only one whose central
object is shared. **It is enforced by the physics, not by remembering it:** a weight
exerts torque only while *resting on the beam*, and the counterparty's weight does not
rest on the beam until the reveal — until then it hovers above their end, casting a
wider, fainter shadow. A hovering weight cannot tilt a beam, so no code path exists by
which their answer reaches the screen early.

Regression coverage: `renderer_distinction_test.dart` → "THE SHARED-OBJECT INVARIANT",
plus `wiml_semantics_test.dart` → "before an answer, nothing on screen is about the
other player".

## 5 · Sound — deferred, recorded rather than dropped

The audio layer is **not** introduced for this renderer. M7 stays haptic and visual for
all five unless a later decision changes that consistently.

**M4 §3.5's `settle` = low weighted landing is DEFERRED**, on the same footing as
Chemistry Cards' and Would You Rather's sound requirements, which are equally
unimplemented. The weight of the landing is carried by motion, inertia, the contact
shadow closing and the approved medium haptic.

---

## Renderer identity, as built

| Axis | Who Is More Likely |
|---|---|
| **Composition** | One shared horizontal beam on a fulcrum, weights at opposing extremes |
| **Gesture** | Push your own weight along the beam, then set it down — two separate acts |
| **Material** | Mass: turned weights, a plank with a lit arris, contact shadows |
| **Reveal** | Rotational — both weights land together and the beam resolves, or returns level |

Identifiable with text and colour removed: `hosted-evidence/m7-wiml/14-silhouette.png`.

## Accessibility

Two named participant buttons, each a 540 × 886 px region, reaching the **same**
`onAnswer` call site as the gesture — one call site per renderer, asserted by counting
it. Screen-reader output names the participants while the stored answer stays `self` or
`counterparty`. Reduced motion preserves the committed choice, the wait, the
simultaneous resolution and the final beam state; the stated beam reading carries the
outcome in words, because an angle cannot be heard (rule 37).

### Shared-stage change, identified rather than slipped in

`GameStage` now sets **`explicitChildNodes: true`**. Without it the entire stage
collapsed into three accessibility nodes — two of which were Leave and Safety — so the
accessible route could not exist at all. Verified on a device. It affects all three
renderers, changes nothing visual, and is an improvement for the other two on the same
grounds: each control is reachable instead of being read out inside a paragraph.

Two smaller findings from the same pass, both fixed:

* **`TwinninText` asserts a `SurfaceScope`** that a Class A Theatre stage deliberately
  does not declare. The assertion threw during build and the beam reading silently never
  rendered — the game's only stated outcome, missing in plain sight. Stage-native `Text`
  with the same tokens is used instead.
* **An awaited haptic gated a state change.** `HapticFeedback` never completes in the
  widget-test environment, so placing a weight parked for ever — and the accessible route
  was untestable while looking correct on a device. Haptics are feedback, not a
  precondition, and are no longer awaited in this renderer. Would You Rather and
  Chemistry Cards share the pattern; recorded, not changed.

## Backend

**One defect repaired, under rule 78's "only as a renderer requires it".**
`0030_option_parity_where_options_exist.sql`: `servable_prompt_sources()` demanded a
reviewed option label for every slot in every locale, while `enforce_rendering_budget()`
refuses an option label for a game whose `option_budget` is null — and its own comment
named the two affected games. **Neither Who Is More Likely nor Red/Green Flag could ever
have served a round.** Option-label parity now binds where the options carry text; prompt
parity is untouched and still absolute for every game. Covered by
`tests/sql/210_participant_pick_servability.sql`, with paired positive controls.

`games-round` now returns `options: []` rather than SQL null for a participant-pick
prompt, because a null is a different response shape and one client had already guessed
wrong about it.

## Catalogue

`tests/hosted/wiml_prompts.sql` loads **ten DEV FIXTURE prompts**, labelled
`m7-wiml-fixture` in `approved_by` and `reviewed_by` exactly as the existing Would You
Rather and Chemistry Cards fixtures are. **The real catalogue for this game remains
unauthored** and belongs to `WORKSTREAM-Prompt-Catalogue.md`; its readiness is coverage
and quality, never a count (rule 49), and rule 39's human review is not bypassed by a
verification fixture. The fixtures carry **no option labels at all** — the slots carry
the two keys and nothing else.

---

## APPROVED AND FROZEN — product owner, 2026-11-10

Who Is More Likely is the **third production-approved M7 renderer**. The implementation,
migration 0030, the device evidence and these decisions are accepted.

### Renderer status

| Game | Status |
|---|---|
| Chemistry Cards | **approved** |
| Would You Rather | **approved** (current final approval state) |
| Who Is More Likely | **approved** |
| Guess Me | **next** |
| Red / Green Flag | not started |

### Binding on everything that follows

* **The physics/privacy model is preserved as approved.** Both weights may be visible;
  the local committed weight may exert torque before reveal; the counterparty's weight
  stays hovering and neutral, exerts no torque and communicates no answer or progress;
  on reveal it descends and both torques resolve **simultaneously**; same-person
  agreement tips decisively; opposing choices cancel and return the beam level.
* **`Reveal.agreedIn(GameType)` is the only definition of agreement.** Generic
  option-key equality is not restored. The four rows are permanently tested in
  `test/who_is_more_likely_test.dart`, and
  `test/renderer_distinction_test.dart` → "no renderer decides agreement for itself"
  stops a renderer reinventing it locally.
* **0030 is not a general exception.** Option-rendering parity is relaxed only because
  this game's choices are stable semantic participant keys resolved to names at runtime.
  It does **not** permit untranslated textual catalogue options for any game. Recorded
  in the migration itself; §C of `tests/sql/210` is the control.
* **Accessibility is an M7 requirement, not a polish item.** A visually correct renderer
  with no playable accessibility route does not satisfy M7.
  `test/renderer_accessibility_test.dart` covers all three approved renderers and was
  verified to FAIL for all three when `explicitChildNodes` is reverted.
* **The beam reading is core outcome information** and stays available both visually and
  through accessibility semantics. Theatre-surface assumptions must not silently suppress
  renderer-owned outcome copy — that is exactly what the `SurfaceScope` assertion did.
* **Haptics never gate state progression**, across all M7 renderers. Chemistry Cards and
  Would You Rather were brought into line in this pass;
  `renderer_distinction_test.dart` → "a haptic never gates a state change" holds it.
* **Outcome announcements are complete localized messages.** No sentence is built from
  translated fragments where grammar depends on participant or reference context — which
  is why the agreed-on-you reading is its own key rather than a label substitution.
* **The ten `m7-wiml-fixture` prompts are DEV verification only.** They are distinct from
  the human-reviewed production catalogue and must not become production-servable through
  fixture status alone.
* **fr-CA.** The mixed-language DEV evidence is accepted as verification of prompt
  localization. Renderer-owned fr-CA strings remain explicitly pending human review, and
  **Who Is More Likely is not to be represented as Quebec- or public-ready until they
  are reviewed.**
