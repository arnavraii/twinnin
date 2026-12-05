# M8-B — Chat: the checkpoint

**Status** Implemented and verified, hosted and on a device. **At the M8-B checkpoint,
awaiting approval.**
**M8-C (Notifications) has NOT begun. M8-D (Calling) has NOT begun** — no provider has been
compared, contacted or named, no SDK added, no C17 entry made. **M9 has not begun.**

---

## 1. What was built

### The conversation model (migration 0047)

`app.messages`, and four domain functions. The authoritative chain is unchanged:
**Flutter -> authenticated domain API -> domain functions -> PostgreSQL**. There is **no
client write path to a message**: `app` is not on the Data API, no function is executable by
`authenticated`, and RLS on the table has **no policy and no grant**. That matters more here
than almost anywhere else — a client that could insert a message could insert one *as
somebody else*.

**`app.conversation_send_eligibility` is the single authority** on whether a message may be
sent: a **persistent, open** conversation, the caller is a **participant**, an **active
connection**, **both** participants interaction-eligible, and the pair **not blocked**. Both
the send path and the header read use it, because two implementations of this rule would
drift — and the direction they drift is a composer the client leaves enabled after the server
has stopped accepting. It is re-evaluated **live on every call**: stored is not current
(rule 78), and eligibility can be removed between two messages.

**Every refusal that could identify the counterparty collapses to `unavailable`.** A blocked
pair and an ineligible counterparty produce the same word, for the same reason `closed` covers
four realities in `record_keep_talking`: a caller who could tell them apart would learn they
had been blocked, which is the one thing a block must not tell them.

**Ordering is a sequence, never a clock.** Two messages can share a `created_at` to the
microsecond, and ordering by a timestamp then depends on a random uuid tiebreak. `seq` is also
the pagination cursor, so a cursor cannot straddle a tie or be moved by a clock adjustment.

**Idempotence is enforced by the database**, on `(conversation, sender, client_token)`, not by
a read-then-write — a concurrent double-tap racing two transactions is exactly the case a
check-first implementation loses. An identical retry returns the original with
`deduped = true`; the **same token with a different body is refused**, because a token
identifies one message and accepting a second body under it would turn a retry into an edit,
which nothing has decided (rule 78's answer-lock precedent).

**Over-length is refused, never truncated.** Delivering half of what somebody wrote is worse
than asking them to shorten it.

### What is deliberately NOT in the schema

* **No read receipts and no typing indicator.** TDD permits them; the M8-B scope does not ask
  for them, and each is a disclosure about a person's attention that needs its own product
  decision. Adding a receipts table later is a new table, not a change to this one.
* **No audit row per message.** Rule 44 names the audited classes and a message is not one of
  them. A row per send would build a durable, append-only record of who talked to whom and
  when — which is the thing the audit ledger exists to make safe, not the thing it is for.
* **No deletion semantics.** The gate is explicit, and nothing here deletes, edits, redacts or
  unsends. `messages` is an existing `policy.retention` category; the period is policy data and
  a null period means the job refuses to run (rule 52).

### Endpoints — three, deployed and running in `ca-central-1`

`chat-header` · `chat-messages` · `chat-send`.

**`chat-header` carries `can_send` and a reason**, which is the point of it. A client that
decided for itself when to disable the composer would be deciding eligibility (rule 6), and
the case it would get wrong is the one that matters: a block, or lost eligibility, while the
screen is already open.

**`chat-messages` has two cursors and one query.** `before_seq` pages backward, newest-first —
what the surface scrolls. `after_seq` is the **resume read, oldest-first** — what a client asks
for after a reconnect, an auth refresh or being away. The resume takes the *oldest* above the
cursor on purpose: taking the newest looks identical in a two-message test and **silently drops
the middle of a conversation** the moment more than a page arrived while away.

**Nothing logs a body, its length or a hash of it.** Rule 50, and not as hygiene: platform logs
are stored outside Canada, so a logged message is an international transfer of the most private
content in the product. A length is close to content for a short message; a hash is a
confirmation oracle for a guessed one. The deny list now covers the whole `message` family by
name, with the **paired positive control** keeping `message_id`, `seq` and `deduped` loggable —
or the rule would make chat unsafe to *operate* rather than safe.

### The client

* **The conversation surface is M3 §2.10 and rule 32.** Class B Gallery, not a stage. Header
  subtitle is the originating game and the carried level, from the server. One quiet, centred,
  non-interactive opening line where the thread's history begins. **Position and the tail carry
  the speaker, never colour** — `ground.2` for theirs, `ground.3` for yours, asymmetric tail
  corners. No stage, no light pool, no game material, no score, no game chrome, no
  gamification.
* **A typed message is never lost.** The outbox holds it with its **original client token**
  through a timeout, an offline send, a refusal and an auth refresh, and the person can retry
  it. The composer clears only *because* the text is somewhere that survives the failure.
  Nothing drops an outbox entry on its own.
* **Delivery is a poll**, the same pattern a renderer uses to wait on a reveal (rule 79). Push
  is **CR-046** — see §4.
* **Attribution comes from the server's `counterparty_id`**, re-read on every poll, rather than
  from a user id threaded down from the session. A persistent conversation has exactly two
  participants, so "not theirs" is "mine", and the one fact it needs arrives on the same
  authoritative call that decides whether the composer may be used.
* **One restrained contextual action — Play again** — as a hairline pill in ink, never
  accented, present only when the server serves a live `match_id`. **Plan a date is absent, not
  disabled**: see §4.

### Rule 75's branded copy, now bound to its state

`SessionOutcomeScreen` is the screen the copy was being held for.

* **"You're both Twinnin!" renders only from the server's `mutual`.** The only switch in the
  file is over `KeepTalkingOutcome`, which is parsed from one word and has two values. There is
  no local condition — no "both looked positive", no count, no timer — that can reach it.
* **The approved brand artwork is drawn, not a glyph** (CR-034). A painter, so there is no
  codepoint that could leak into a string, a label or a notification; `ExcludeSemantics`, so a
  screen reader hears the sentence; and the sentence reads correctly with the mark absent,
  because the mark is never the sole carrier of meaning. No confetti, no casino treatment —
  there is no gamification layer here to reward.
* **"You've been buzzed off." is not in the feature and cannot render there.** The private
  non-mutual ending is **one surface for four realities** — they declined, both declined, the
  caller declined, or nobody has decided yet — with identical copy, treatment and timing, so
  that no UI difference becomes a side channel. Playful, never punitive: no red, no
  `state.danger`, no failure glyph, nothing that reads as a loss.
* **No waiting state and no progress indicator** while the decision is open. On a private
  consent decision the length of a wait is the answer (rule 29).

---

## 2. Evidence

| | |
|---|---|
| SQL suites | **241 assertions, 0 failures**, 47 migrations, clean database |
| `tests/sql/270_persistent_messaging.sql` | **9 assertion groups** — the ordinary path, idempotence, pagination and resume, rule 16, each prerequisite removed alone, the block, the body, no client write path, content containment |
| Flutter | **347 tests pass** (was 337 before M8-B's suites; +29 chat, +7 Keep Talking privacy), analyzer clean |
| Edge-function unit tests | **34 pass**, including the two new logging tests |
| `tests/hosted/chat_e2e.py` | **123 checks, 0 failures**, hosted, five accounts built from nothing |
| M8-A hosted regression | **67 checks, 0 failures** — unchanged |
| M7 hosted exit regression | **90 checks, 0 failures** — unchanged |
| CI gates | logging rule · migration lint · safety-never-paywalled · schema qualification · firebase allowlist · harness integrity — **all PASS** |
| Goldens | 5 new surfaces × 2 modes, `app/test/goldens/ch-0*.png`, `kt-0*.png` |
| Device | five frames, `hosted-evidence/m8b-chat/` |

**The hosted run proves what a local suite cannot.** A suite that calls a domain function
directly never crosses a JSON boundary and never sees a status code, so the 404 / 403 / 409
classification, the `app`-is-not-on-the-Data-API check and the bigint-on-the-wire defect below
exist only here (rule 60).

**The device run** goes Connections -> the connection -> Messages -> read the counterparty's
messages -> type -> send, with the reply **confirmed in the database** afterwards. A frame
showing a bubble proves a widget rendered; the database check proves the message exists on the
server, which is the only thing the other person will ever see.

### Three real defects found, and where each was found

1. **A tab- or newline-only message was accepted as non-empty.** `btrim(x)` with one argument
   strips *spaces only*. Found by the local suite (270 §G). Fixed with one shared
   `app.message_whitespace()` used by the table constraint **and** the send function, so the
   two can never disagree about what "empty" means.
2. **`seq` reached the client as a STRING.** It is a `bigint`, and the driver serialises one as
   a string because it does not fit a JS number safely. Unconverted, the Dart parse would have
   thrown and **every cursor comparison would have been a string comparison, where "9" > "10"**.
   Found by the hosted run — invisible locally, because a direct function call never crosses
   JSON. Fixed in all three endpoints, with tolerant parsing on the client so the same change
   on either side can never become a crash mid-conversation.
3. **The keyboard inset was applied twice.** `TwinninScreen` already insets the whole body;
   the composer added it again, so on a device with the keyboard up the composer sat under the
   header and the thread was squeezed to nothing. Found **on the device** and invisible in a
   widget test, where no IME ever appears. The surface was re-captured after the fix.

A fourth finding was **mine, not the app's**: the device harness asserted the composer's label
among `content-desc` nodes, and Flutter publishes a text field's label as the Android **hint**
— which is what a screen reader announces for an empty field. The composer was labelled all
along; the assertion was looking in the wrong place, and is corrected with the reason in the
script.

---

## 3. Two tests were changed, each with its reason written into the file (rule 58)

**`app/test/branded_outcome_copy_test.dart`** asserted that *both* branded strings were
referenced by no widget. That was right until this milestone: the copy was approved at M6 with
an explicit instruction not to build a screen early to use it.

`twinninMutualOutcome` is now rendered, so that half changed — **but to "referenced by exactly
one file", not to unchecked**, because a second render site is how a sentence bound to an
authoritative state ends up beside one that is not. The conditions the guard listed are
satisfied rather than waived, and each is named in the file.
**`buzzedOffDisclosedOutcome` is unchanged and still guarded.** Its condition was never a
milestone — it may render only where disclosure is intended, and no such state exists. Keeping
that half is the point: the guard that mattered is the one on the string that could disclose
something.

Both scans now **strip comments** before searching. Without that, a file that documents why it
must never render the disclosed string failed the check for saying so, and the only way to pass
would have been to delete the explanation. Same reasoning as `strip_prose` in
`safety_never_paywalled.sh`.

**`tests/ci/safety_never_paywalled.sh`** (M8-A's gate) was found by `harness_integrity.sh` to be
**never invoked by CI** and to exit with a counter rather than an explicit `exit 1`. Both fixed:
it is now a job in `verify.yml`, and it fails explicitly. A structural control that CI does not
run is a comment.

---

## 4. What is NOT done, and is not claimed

* **M8-C Notifications** — not begun.
* **M8-D Calling** — not begun. No provider compared, contacted or named; no SDK; no C17 entry.
  The eligibility boundary from M8-A is unchanged and still inert.
* **Realtime PUSH delivery — raised as CR-046, not built.** Delivery is a poll. Push needs
  either `app.messages` on the client-facing Data API (rule 73) or request-identity resolution
  that rule 76 says is approved in direction and **deliberately not built**. Both are
  access-path changes reserved to an approved CR, and doing either quietly inside a chat
  milestone is exactly the "side effect" rule 73 names. The CR carries three options and a
  recommendation.
* **Plan a date is absent from the chat surface.** M3 §2.10 names it beside Play again, and the
  date-plan domain layer **does not exist**: `0007` has the tables, and there are no functions,
  no endpoints and no surface. Building it is M8 scope but not in M8-B's enumerated
  deliverables, so the control is absent rather than dead — and the gap is recorded here rather
  than decorated over.
* **The chemistry presentation surface does not exist.** The Keep Talking decision now has a
  screen; the chemistry summary that would sit beside it does not. `D-M4-12 is OPEN` and every
  dimension resolves to `unavailable`, so there is nothing to render and nothing was invented.
* **Read receipts, typing indicators, message editing, unsending and deletion** — none exist,
  and none is implied by the schema.
* **The auth-refresh case is proven in the widget suite, not hosted.** Forcing a real token to
  expire mid-conversation against the hosted project would need an hour of waiting or a token
  this harness is not allowed to mint. The transport's refresh-and-retry-once path is M6's and
  unchanged; what M8-B adds is that the message survives it, which is what the client suite
  proves.
* **The 29 M8-A fr-CA strings and the 35 new M8-B ones are authored, not reviewed.** Never
  machine-translated. An M11 gate, as recorded at the M8-A approval.

---

## 5. Raised for decision

1. **The poll interval is 4 seconds, and whether that is felt as slow is a beta question.**
   CR-046 recommends measuring rather than assuming. Nothing is blocked either way.
2. **Plan a date needs the date-plan domain layer.** It is M8 scope and is not in M8-B's
   enumerated deliverables. It wants its own slice: plans, options, per-user votes, the
   both-voted-for-the-same-option confirmation (rule 17), venue reference and the
   venue-jurisdiction drinking-age gate.
3. **A blocked pair's history is retained but not served.** Nothing is deleted — the gate
   forbids inventing deletion semantics — but neither participant can read the conversation
   afterwards. Whether a person who blocked someone may still review what was said is a product
   decision nobody has taken, and it was not taken here.
