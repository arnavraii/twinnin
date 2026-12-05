# M7 · G2 — Red / Green Flag: the five specification decisions

**Status: APPROVED. The five decisions and the production renderer were both
approved by the product owner on 2026-11-12; 18/18 device evidence items,
FAILURES 0. Controlling, and frozen with the M7 baseline.**

M4 §3.2 froze the game's four axes and is unedited; it is unusually complete for this
renderer. Five questions it did not settle blocked implementation. They were put as one
decision table and answered, with clarifications. This records the answers and what they
bind.

`M4-Game-Specifications.md` §3.2 remains the composition source. **Where this document and
a frozen M2/M4 baseline differ, this governs** — the baselines record what was approved at
the time and are not edited.

---

## 1 · Option semantics — two fixed semantic keys

The two flags are **stable game objects**, not per-prompt text. Stored answers are the
locale-independent keys `red_flag` and `green_flag`, and the prompt catalogue supplies the
**scenario** only.

* No prompt-specific textual option slots. `option_budget = null` for `red_green_flag`
  (migration 0024) is correct and stays.
* Migration 0030's parity behaviour continues to follow the **schema configuration**
  (`option_budget is not null`), never a game name in a predicate (rule 7). Prompt-text
  parity is untouched and still absolute.
* Human-readable and accessibility labels for the flags are **renderer-owned localized
  strings**, like Who Is More Likely's participant labels.

### Agreement is ordinary semantic-key equality

| This participant | The other | Outcome |
|---|---|---|
| `red_flag` | `red_flag` | agreement |
| `green_flag` | `green_flag` | agreement |
| `red_flag` | `green_flag` | disagreement |
| `green_flag` | `red_flag` | disagreement |

**No role-aware comparison and no inversion.** Guess Me needs roles because one
participant is the subject; Who Is More Likely inverts because its keys are relative to
the answerer. This game is symmetric and its keys are absolute, so the plain comparison is
the correct one and anything cleverer would be wrong.

## 2 · Scenario perspective — general scenarios, never the person you are playing with

Prompts describe **general relationship and dating scenarios**. The shape is:

> "They regularly take three days to reply but expect an immediate response from you."

The game asks **"is this behaviour a red flag or a green flag to you?"** It does **not**
ask "is the person you are playing with a red flag?" A scenario must not implicitly
describe the counterparty currently playing.

This is a product boundary, not a style note: the second reading turns the renderer into
interpersonal rating of a live participant, which is a different product. **Prompt
authoring must preserve the distinction**, and it is part of what human review checks
(rule 39).

## 3 · Flag colour — dedicated game-material tokens, and colour is third

The flags carry **material colours**: the colour of a physical object, defined as
game-material tokens of their own.

**Never `state.danger`, never `state.success`**, and never error or validation-success
styling. Rule 36 is binding: disagreement on a game surface is not an error, and a flag is
not a verdict. These tokens authorize no other accent anywhere on the screen (rule 22).

### The meaning hierarchy — D-M4-03 / D-M2-18, mandatory

1. **Shape**
2. **Glyph**
3. **Colour** — supplementary

Red and green is the worst possible pair for colour-vision deficiency, so the two flags
must be **distinguishable by silhouette alone**. Two identical rectangles differing only in
fill is a failure, not a shortcut. The glyph stays secondary to the shape.

**The game must be fully playable in greyscale.** If removing colour makes the two choices
indistinguishable, the renderer fails M7.

## 4 · Opponent presence — an abstract figure, and it says nothing

An abstract participant presence cue at the approved ~40% treatment, beside the scenario.
**No profile photography and no profile-media infrastructure.**

It says *another person is here with you* and nothing else. Before the authoritative
reveal it is **neutral** and must not disclose whether they answered, when, which flag
they chose, or any progress toward answering.

It reuses the established abstract-presence language where that helps, but **this renderer
must not collapse visually into Guess Me** — there the silhouette *is* the subject of the
round, in shadow across a mirror axis; here it stands beside a lit scenario and is not
what the round is about.

## 5 · Fabric — Flutter-native, and the quality bar does not move

Implemented with Flutter-native rendering (`CustomPainter`). **No Rive, no Lottie, no
other animation runtime** at this stage, and CR-036 backdrop artwork is **not** a
substitute: the flag is the interactive object, not the background.

> **"No new dependency" is not permission to lower the production-art requirement.**

At the checkpoint the flag must convincingly read as **fabric** — not a coloured
rectangle, a rounded panel, a button, a flat polygon with a wave transform, or a static
illustration being translated across the screen.

**If Flutter-native rendering cannot meet M4's production quality, stop and surface that
evidence** rather than substituting a weaker treatment. An implementation-technique
decision may then be considered.

### What the material has to communicate

Cloth weight · leading and trailing edge difference · folds · tension · inertia · drag ·
settling · light interacting with folds · attachment to its physical structure.

**Motion follows the gesture**, never a canned animation played alongside it.

---

## The gesture

M4 §3.2's primary gesture is preserved: **drag a flag up onto the scenario and release**;
it travels with momentum and plants. **Not a tap on one of two coloured buttons.**

It must stay distinct from Chemistry Cards' pass-to-centre, Would You Rather's
half-selection, Who Is More Likely's weighted beam push, and Guess Me's mirror-crossing
prediction.

## Accessibility

A **fully playable non-gesture path**: a screen-reader, keyboard or switch-access user
chooses **Red flag** or **Green flag** through the **same authoritative answer path** —
one `onAnswer` call site, counted (rule 79).

Shape and glyph semantics are represented accessibly. **Colour is never the sole
accessible label.**

## Waiting and privacy

After local commitment the approved waiting posture holds, and nothing about the
counterparty is shown: no moving opponent flag, no counterparty flag colour, no progress
bar, no timer, no answer timestamp, no "Bob has chosen". **The authoritative reveal is the
first point at which both choices become mutually visible.**

## Reveal

On agreement both choices resolve together per M4. On disagreement **both are presented
with equal weight** and neither participant is graded as correct: no red error treatment,
no ✗, no failure language, no negative score, no shake, no punitive haptic (rule 24).

**Choosing "red flag" is content, not an application error.**

## Intensity

Intensity affects the Theatre atmosphere and the content level. It must **not** make the
red flag progressively more "dangerous" or the green flag more "correct" — the flags stay
neutral answer objects.

## Reduced Motion

An intentional equivalent, preserving **scenario → choice → commitment → waiting →
authoritative reveal** without relying on cloth travel, flutter or physics to carry state.
Copy inherits the job motion was doing (rule 37). It must not look like a broken or static
version of the normal renderer.

## Haptics and sound

M4's haptic behaviour where supported; **haptics never gate a state change**. Sound stays
deferred, consistently with the other four. **No audio dependency is added for the fifth
renderer.**

## Localization

The scenario is catalogue-localized under the existing prompt-parity rules. Flag labels
and renderer-owned instructions and announcements live in the localization bundle.
**fr-CA shipping copy is never machine-authored** (rule 9, rule 39). Accessibility and
outcome messages are **complete localized sentences**, never concatenated fragments.

## Renderer identity, as specified

| Axis | Red / Green Flag |
|---|---|
| **Composition** | A single spotlit scenario in the upper two-thirds; two flags resting at the base |
| **Gesture** | Drag a flag **up** onto the scenario and release; it travels with momentum and plants |
| **Material** | **Fabric** — weight, fold, tension, settle |
| **Reveal** | Both flags plant into the scenario **from opposite sides**; fabric settles |

## Checkpoint

Work **stops at the Red / Green Flag production visual/device checkpoint**. Android
evidence is required for at least: (1) initial scenario; (2) red-flag choice;
(3) green-flag choice; (4) a flag actively being thrown; (5) commitment; (6) waiting;
(7) red/red agreement; (8) green/green agreement; (9) disagreement; (10) opponent
presence and privacy; (11) Icebreaker; (12) higher intensity; (13) Reduced Motion;
(14) 180% text; (15) fr-CA; (16) the accessible non-gesture route; (17) the
greyscale/text-hidden silhouette; (18) a direct **five-renderer** silhouette comparison.

## M7 exit is conjunctive, and this renderer does not close it

Approving the fifth renderer does **not** close M7. The complete exit validation then runs
across all five — Chemistry Cards, Would You Rather, Who Is More Likely, Guess Me, Red /
Green Flag — against all three gates:

1. hosted two-user E2E for all five;
2. production visual/material treatment for all five;
3. four-axis distinction pass for all five.

**D-M4-12 remains OPEN. M8 has not begun and is not authorized.**

### Renderer status (supersedes the table in `M7-G3-Guess-Me-Decisions.md`)

| Game | Status |
|---|---|
| Chemistry Cards | **approved** |
| Would You Rather | **approved** |
| Who Is More Likely | **approved** |
| Guess Me | **approved** |
| Red / Green Flag | **APPROVED** |


---

# As built (in progress)

## The fabric, after the refinement pass

The first device pass read as a weighted waving banner; the product owner held
the checkpoint open on the hoist/fly distinction and the resulting tension, and
directed four cues. All four are in `red_green_flag/cloth.dart`.

| Cue | How it is modelled |
|---|---|
| **1 · Hoist constraint** | The free-to-move fraction is `t³`, so the first third of the sheet is almost still and the attachment contributes exactly **zero** displacement at the pole. The cloth cannot appear to slide along the pole however hard it is thrown |
| **2 · Tension propagation** | A `_tension` controller, deliberately **not** the flight controller, fires on every acceleration of the pole — pickup, release, plant — and drives a narrow crest that travels hoist→fly. The sheet bulges where the force has arrived and nowhere else yet |
| **3 · Leading / trailing** | Behind the front the cloth rings, damped by `exp(-since × (7.0 − 4.2t))`. Damping falls off with distance from the attachment, so the hoist is already still while the fly is still overshooting and settling |
| **4 · Fold hierarchy** | Two dominant folds — one on the ambient crest, one riding the tension front while it travels — with three secondaries answering around them at a fraction of the depth. Spacing opens with speed and tension; highlights follow the sampled surface slope |

**A defect in the first version of this pass, found on the device:** fold depth
used an unnormalised difference rather than a derivative, so every fold drew at
its floor value and the sheet looked smooth at normal size. Dividing by the span
it was measured over fixed it. The derivative, the travelling front, the
distance-dependent damping, the cubed hold and the dominant/secondary split are
each asserted in `test/renderer_distinction_test.dart`.

**The assessment offered to the product owner, not claimed as a pass:** on the
device at normal scale it reads as cloth hanging from a pole — constrained
hoist, drooping and lagging fly, fold structure that moves with the throw. It
reads as a somewhat **heavy** cloth, closer to felt or a thick banner than to
light flag fabric. It does not read as a warped polygon, so **no dependency is
proposed**.

## Composition defects found on the device, and fixed

1. **The flags were drawn through their own labels.** The floor was derived from
   the stage band; it is now **measured** from the base row, like every other
   geometry fact in this renderer.
2. **The green flag covered the presence cue.** The three objects are spaced so
   none is drawn through another.
3. **The reading line sat in the flight path** — a thrown flag passed straight
   through the sentence describing the throw. It now sits directly under the
   scenario, and the air the flags occupy is reserved rather than assumed.
4. **"Your Red flag is planted."** capitalised mid-sentence. The flags now have
   separate inline strings, because how a noun is capitalised mid-sentence is a
   property of the language and fr-CA does not follow English's rule.

## The domain, hosted

No migration was needed. `red_green_flag` was already registered symmetric
(`has_subject = false`, 0031) with a 140-character prompt budget and a **null**
`option_budget` (0024), and 0030 already scopes option parity by that
configuration rather than by game name — so the game's two slots carry keys and
no option text, and the parity check is satisfied rather than relaxed.

`tests/hosted/rgf_prompts.sql` adds **11 `m7-rgf-fixture` scenarios** to the
Canadian DEV project (7 icebreaker, 2 romantic, 2 flirty), **7 servable at
Icebreaker**. Each describes a general situation and nobody in the room.

## Verification

| | |
|---|---|
| Flutter | **247 tests pass**, analyzer clean |
| `test/renderer_distinction_test.dart` | Five new assertions closing the four-axis table at all five games |
| CI gates | logging-rule · schema-qualification · firebase-allowlist · harness-integrity · migration-lint — **PASS**; rollback/recovery passes in its container |

## Harness defects found while capturing, and what each cost

None of these was a product defect, and all three were initially indistinguishable
from one:

1. **The partner's answers were refused with `invalid_option`.** A game with no
   option strings returns **no option list** from `games-round` — correct, and
   the same for Who Is More Likely — so the harness's index form had nothing to
   index and fell back to sending the literal string `"0"`. The two keys are
   stable game objects the renderer owns, so the harness names them, exactly as
   the Who Is More Likely harness already did.
2. **A fixed sleep after the commit turned a slow send into a wrong capture.**
   The first full run recorded eighteen failures that all descend from one: the
   commit assertion fired before the stage reached waiting, the round therefore
   never advanced, and every later round replayed on top of round 1 — which is
   why a capture of round 1 showed the *other* flag planted. `commit` and `next`
   now **verify the transition** rather than timing it, and `next` stops the run
   when a round fails to advance instead of letting it cascade. The same lesson
   had already been learned on Guess Me and should have been carried across when
   this harness was written.
3. **Waiting is a state this stage can pass THROUGH.** When the counterparty has
   already answered, committing completes the round and the server reveals at
   once, so a harness that waits only for "Waiting for Bob." misses a perfectly
   good commit. It now accepts the reveal as a committed answer too.

### The review token expired mid-run — for the second time

Section 5 of one run failed with **"Sign in again to play."** on every item. A DEV
review token lives one hour; a full eighteen-item capture plus two silhouette
passes does not fit inside one reliably. This is the **same observation carried
forward from Guess Me** (rule 79): in production, token expiry during a game must
not silently destroy the session. It is recorded here a second time because it
has now cost two runs, and it belongs to the authentication/session-resume
validation gate rather than to this renderer.

**Status: APPROVED, 2026-11-12.** The heavier, felt-like character of the cloth
is accepted; **no animation dependency is to be added solely to lighten it**. **D-M4-12 remains OPEN. M8 has not begun.**
