# M8-A — Connection + Safety: the checkpoint

**Status** Implemented and verified. **At the M8-A checkpoint, awaiting approval.**
**M8-B (Chat) has NOT begun**, per the gate instruction to stop here.
**M8-D (Calling) has NOT begun** and no provider has been evaluated or named.

Built in the dependency order the gate specified: **connection creation -> block/report ->
persistent conversation** (the conversation is created by the connection, so it arrives with
it rather than after it).

---

## 1. What was built

### Backend — four migrations, 0043 to 0046

**0043 — a mutual Keep Talking creates the connection.** Rule 78 ended at the decision; this
is the M8 step it named. `app.create_connection_for_pair` inserts a **new** persistent
conversation, adds both participants, creates the connection, and writes the audit row — all
inside `app.record_keep_talking`, in the same transaction as the decision. If the connection
write fails, the decision does not stand: a user told "mutual" by a transaction that produced
no connection would have no way to reach the other person.

**The return shape did not change.** One word, two possible values, no connection id, no
counterparty field, no timestamp. What a caller may learn about the other participant is
exactly what it was.

**A spicy session raises rather than silently downgrading its level.** Spicy is unauthored and
unservable at launch, so such a session cannot legitimately exist; if one ever does, quietly
changing what two people agreed to play at is the accommodation rule 61 forbids.

**0044 — block and report.** `app.user_blocks` and `app.user_reports`, both personal-data
tables with purpose and retention stated on them, both RLS-enabled with **no policy and no
grant**. `app.block_user` blocks, ends the live connection, closes its persistent
conversation and ends the live match **in one transaction**, and audits it. `app.report_user`
records a report and optionally blocks. `app.pair_discoverable` gains the block check, which
returns the **same false** as every other reason (TDD E2 disclosure parity).

A **blocked pair reaching mutual gets `closed`**, like every other non-connecting reality.
`mutual` is not merely "both said yes" — rule 75 binds the branded copy to it, and "You're
both Twinnin!" shown to a pair who cannot reach each other would be a lie told to whichever
of them is still looking. The recorded decisions are **not** rewritten; the block changes what
they produce, never what was decided.

**0045 — the reads.** `app.list_connections`, and `app.list_matches`'s `connected` flag stops
being a hardcoded `false`. 0020 wrote that constant deliberately and predicted this migration
would change it; the change is made here, in the open, rather than as a side effect of
something else.

**0046 — M8-D's eligibility boundary, provider-independent and inert.**
`app.call_eligibility` answers **active connection + persistent conversation + both
interaction-eligible**, decided server-side every time it is asked. It mints nothing, names no
provider, and returns no room, URL or credential — a function that answered "yes, and here is
how to join" would be provider-specific by construction, and would be the thing to revoke if
the sub-gate picks a different vendor. Every negative that could identify the counterparty's
state collapses to `unavailable`.

### Endpoints — three, deployed and pinned to `ca-central-1`

`connections-list` · `safety-block` · `safety-report`.

**No entitlement check exists on the safety path**, in the functions, the domain functions, the
client or the controller — and `tests/ci/safety_never_paywalled.sh` now fails the build if
paywall vocabulary reaches any of the seven files that carry it. That check has its own paired
positive control: each file must exist and still contain its safety call, so a check that went
blind because the code moved fails rather than passes.

### Client — the Connections tab, the connection surface, report and block

* **The list carries both kinds of row** (CN-03): connections at full weight, each opening its
  own surface; then the matches that are not connections, with the Play pill. A pair that is
  both is listed **once**.
* **A failed list is not an empty list.** "Nothing here yet" after a network failure tells
  someone their connections are gone, so the two are separate surfaces.
* **The connection surface** shows the quiet context line — the game it came from, from the
  server — and the two safety rows, **named**, so a mis-tap on a list is obvious before it is
  confirmed. **No disabled message box and no "coming soon" line:** chat is M8-B, and a control
  that does nothing is worse than a surface that does not claim it.
* **Block asks once**, through the approved blocking-interstitial family at **severity 2**.
  Severity 2 and not 3: it ends a relationship and deserves an explicit acknowledgement, but
  severity 3 is for states the product imposes on someone, and treating a person's own safety
  decision that way would read as a warning against making it. The confirmation says the other
  person **is not told**, because fear of retaliation is a reason people hesitate.
* **Report** is an editorial list of ruled rows: eight stable reason keys, an **optional**
  narrative, and a block toggle that defaults to off. The wire value is the **key**, never the
  rendered label.
* **Nothing is decided locally.** After a block the list is **re-read from the server**, because
  a client that removed the row itself would be asserting an outcome it did not witness.

### The logging rule, extended by meaning rather than by name

Rule 78's lesson applied before the field exists: the deny list now covers the **pairing** and
the **reason**, not only the narrative — `blocked_user_id`, `blocker_id`, `report_reason`,
`reported_by` and their families. "A blocked B" and "A reported B for harassment" are claims
about two named people, and platform logs are stored outside Canada. The **paired positive
control** keeps `report_id` and `connection_ended` loggable, or the rule would make the safety
path undiagnosable instead of safe.

---

## 2. Evidence

| | |
|---|---|
| SQL suites | **232 assertions, 0 failures**, 46 migrations, clean database |
| `tests/sql/260_connection_and_safety.sql` | **10 assertion groups** — the connection, idempotence, the lists, rule 16, call eligibility, block, disclosure parity, report, the blocked-mutual case, and no client write path |
| Flutter | **301 tests pass**, analyzer clean |
| Edge-function unit tests | **32 pass**, including the two new logging tests |
| `tests/hosted/connection_safety_e2e.py` | **67 checks, 0 failures**, hosted, two accounts built from nothing |
| M7 hosted exit regression | **90 checks, 0 failures** — unchanged by this work |
| CI gates | logging rule · migration lint · safety-never-paywalled — all PASS |
| Device | six frames, `hosted-evidence/m8a-connection/` |

**The device checkpoint**, on a real connected pair on the Canadian DEV project: the
Connections tab showing the connection with its context line; the connection surface with the
two named safety rows; the report screen with its eight reasons and optional narrative; a
reason chosen; the block confirmation; and the list after the block. The **cancel path was
exercised first and proved to write nothing**, then the block was made through the UI and
confirmed server-side — one block row, one connection ended with reason `blocked`, one
persistent conversation closed.

**One visual defect was found on the device and fixed:** the two ruled rows ended at the width
of their own text, so the hairlines were different lengths and read as decoration rather than
as the edges between list items (AP-2 permits a hairline only where a real edge exists). The
surface was re-captured after the fix.

---

## 3. Two tests were changed, each with its reason written into the file (rule 58)

`tests/sql/190_session_lifecycle.sql` and `tests/hosted/game_session_e2e.py` both asserted that
a mutual outcome created **no** connection. That was correct at M7 and is wrong now — not
because the implementation outgrew it, but because M8-A was authorized and 0043 makes the
mutual branch create one.

Both assertions are **inverted rather than deleted**, and the hosted one is **narrowed to its
own pair** because a global count is meaningless on a shared DEV project. A mutual outcome that
quietly stopped creating a connection would otherwise pass both suites in silence, and the two
people it concerns would be told they are connected with no way to reach each other.

---

## 4. What is NOT done, and is not claimed

* **M8-B Chat** — not begun. No messages table, no composer, no conversation surface.
* **M8-C Notifications** — not begun.
* **M8-D Calling** — not begun. **No provider has been compared, contacted or named**, no SDK
  added, no C17 entry made. Only the eligibility boundary exists, and it is inert.
* **Rule 75's branded copy is still bound to no widget.** `test/branded_outcome_copy_test.dart`
  still passes, because the Keep Talking outcome surface is M8-B's to build. The server state
  it must render from now exists; the screen does not.
* **Unblocking does not exist.** A block is final in this implementation. That is a product
  decision nobody has taken — raised in §5.
* **The reviewer workflow does not exist.** `app.user_reports.reviewed_at` is written by
  nothing; triage is M10 Operations. The column exists so that adding the workflow is not a
  schema change to a table holding personal data.

---

## 5. Raised for decision

1. **Unblocking.** A mis-tap on "Block" is currently permanent. The confirmation step makes
   that unlikely rather than impossible. Adding `app.unblock_user` is small, and it must
   **never** restore the match or the connection — only stop suppressing future discovery.
   Not built, because it was not in the authorized M8-A scope.
2. **`tests/hosted/e2e_game_session.sh` is blocked by its own DEV guard**, and has been since
   before this work. It refuses to run because four accounts on the project are not on
   `.invalid`: two with no email (phone-only, from test-OTP probes on 2026-11-04 and
   2026-11-11) and two `@twinnin-dev.test` sign-in probes. They are synthetic, but the guard is
   right to refuse, and **the guard was not weakened and the accounts were not deleted**. The
   M7 hosted regression that did run (`m7_exit_e2e.py`, 90 checks) does not cover Keep Talking;
   the new M8-A hosted suite does, and the local suite 190 covers it in full. A decision is
   needed on whether those four accounts are retired.
3. **fr-CA.** Twenty-nine new strings are authored in French and **need human review for tone**
   (rule 9, rule 39). They are in `app_fr.arb` and are not machine translation, but they are not
   a reviewed translation either.
