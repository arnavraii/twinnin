# M5 — Threat Model

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | For review | 2026-10-15 | Product owner / Engineering / Security |

M5 exit criterion 11. Product-specific, not a generic checklist — a generic checklist
would not have surfaced threats T1, T2 or T3, which are the three that shaped the
architecture.

Each threat states what the attack is, who the attacker is, what is implemented, **what is
verified by test**, and what residual risk remains. A control with no test is listed as
unverified, because that is what it is.

---

## 1. What is worth attacking here

This is an adults-only dating product whose core value is a **mutual, evidence-based
chemistry result** derived from intimate answers. Three assets follow:

| Asset | Why an attacker wants it |
|---|---|
| **Intimate content** — answers, prompts, messages, intensity choices | Directly embarrassing; coercive if linked to a real identity |
| **Location** | Physical access to a person. The highest-severity asset in the product |
| **Verification state** | It gates everything. Forging it is the cheapest route to reaching users |

And one asset that is not obvious: **the integrity of the chemistry result**. A forgeable
result does not expose anyone, but it destroys the product's only differentiator.

---

## 2. Threats

### T1 — A client forges authoritative state

**Attacker:** any user with a modified client, a stolen anon key, or a REST client.
Not a sophisticated adversary; the anon key is in every app bundle by design.

**Attack:** write directly to the tables holding game state, chemistry results, matching
state or `verification_state`, bypassing the domain layer entirely.

| Control | Implemented | Verified |
|---|---|---|
| No client write grant on any authoritative table | ✓ | **✓** suite 010 (grants), **070** (as the `authenticated` role) |
| No INSERT/UPDATE/DELETE policy on `app.users` | ✓ | **✓** 010, 070 |
| Domain functions revoked from client roles | ✓ | **✓** 070 — nine functions attempted and refused |
| Verification is a validated **state machine**, not a column | ✓ | **✓** 040 — four illegal transitions refused |
| Actor type enforced per edge: a user cannot verify themselves | ✓ | **✓** 040 |
| A job may never cause a transition **into** `verified` | ✓ | **✓** asserted at migration time, 0014 |

**Residual risk: low.** The remaining exposure is the four tables with legitimate direct
writes — profiles, preferences, interests, votes — where the rule genuinely is pure
ownership. A compromised client can vandalise its own profile, which is not an escalation.

**What changed because of this threat:** the whole domain-layer mandate (§13.2 of the
gate). The verification state machine was added mid-M5 after the authorization tests
showed `rejected → verified` was accepted — the column was authoritative while the
machine was not.

---

### T2 — Disclosure through response shape or timing

**Attacker:** a matched or former-matched user, probing. The most likely real attacker in
this product.

**Attack:** learn something the product deliberately withholds — whether an account
exists, whether an escalation was declined, whether a profile is real but hidden — from a
status code, a field, a payload length or a response duration.

M4 established the product reason: **the escalation beat has no pending state because a
visible wait leaks the private answer through its own duration.** The same leak exists in
the API.

| Control | Implemented | Verified |
|---|---|---|
| `forbidden` and `not_found` collapse to one external code | ✓ | **✓** `disclosure_test.ts` |
| Constant payload length across covered states | ✓ | **✓** byte-length equality asserted |
| One status code, one header set, `no-store` | ✓ | **✓** |
| Timing floor flattens branch cost | ✓ | **✓** two branches 2 ms and 90 ms made indistinguishable |
| A branch exceeding the floor is **surfaced**, not hidden | ✓ | **✓** — it is a defect to fix, not a floor to raise |
| RLS existence parity: foreign row and nonexistent row both return zero rows | ✓ | **✓** 070, across users, profiles and location |
| Distance band returns an identical `null` for unknown, absent and incomparable | ✓ | **✓** 070 |
| Assurance callback: unknown, consumed and expired refs are identical responses | ✓ | implemented; **not yet verified at HTTP level** |

**Residual risk: medium, and concentrated in M7.** The escalation surface itself does not
exist yet. The control lives here from M5 because retrofitting constant-shape responses
onto a leaking API means changing the contract.

**A real limit, stated plainly:** a timing floor set below the slowest branch does nothing.
`withTimingFloor` reports when a branch exceeds it so the floor is not silently useless —
but nothing yet *enforces* that the reported overrun is acted on. That is an M7 item.

---

### T3 — Location inference

**Attacker:** a stalker or abusive ex with a legitimate account. **This is the
highest-severity threat in the product**, and the attacker is not a stranger.

**Attack:** repeated distance measurement from moved positions (trilateration), or mining
location history for a pattern of life.

| Control | Implemented | Verified |
|---|---|---|
| **No persistent exact user coordinate anywhere** | ✓ | **✓** 020 asserts no coordinate column exists |
| **No location history table** | ✓ | **✓** 020 — a user who moves still has exactly one row |
| Coarsened cell, resolution configurable not hardcoded | ✓ | **✓** 070 |
| Served value is a **band key**, never a figure | ✓ | **✓** 020 asserts the key contains no decimal |
| Bands computed from the **cell**, not from a precise distance | ✓ | implemented; boundary-probe test outstanding |
| Band thresholds quantised (`lower_m % 1000 = 0`) | ✓ | schema constraint |
| Raw cell ids never exposed to another user | ✓ | **✓** 070 |
| Cell **configuration** not client-readable | ✓ | **✓** 070 — resolution is attack-relevant |
| Comparison across resolutions refuses rather than guessing | ✓ | **✓** 070 |

**Residual risk: medium, and honestly irreducible at this design point.** A coarsened cell
still narrows someone to a neighbourhood. For a user whose safety depends on an ex not
knowing their neighbourhood, that is not nothing.

**Not yet implemented, and both matter:** discovery **rate limiting** and
**trilateration-pattern detection** (TDD E4). Both are M6, because discovery is M6 — but
they are controls for a threat that exists the moment discovery ships, so they belong in
M6's exit criteria rather than its backlog.

**Outstanding decision already recorded:** D-M5-10, a "hide my distance entirely" control,
deferred to M6. §3.1 of the minimization document flags it as the residual-risk mitigation.

---

### T4 — Unverified or revoked account reaching gated surfaces

**Attacker:** someone who abandons assurance, fails it, or withdraws consent, and then
tries to interact anyway. Progressive onboarding means unverified accounts legitimately
exist and are numerous.

| Control | Implemented | Verified |
|---|---|---|
| `app.is_interactive()` as the single source of the rule | ✓ | **✓** 030, 080 |
| Gating is **opt-out by explicit flag** — a handler that forgets is gated, not open | ✓ | code-level default in `serve()` |
| Verification state read from the authoritative row, never from the client | ✓ | **✓** 070 |
| Date-plan votes require an interactive voter **in the RLS policy itself** | ✓ | **✓** 080 asserts the policy text |
| Consent withdrawal revokes verification where policy requires | ✓ | **✓** 050 — and the user is inert again |
| Expired attempts return the user to `unverified`, not limbo | ✓ | **✓** 090 |

**Residual risk: low for what exists; unquantified for what does not.** There is one
gated endpoint so far. The real test of this control is M6 and M7, when there are many.
**Every new endpoint needs a negative test** — that should be an M6 exit criterion, not a
convention.

---

### T5 — Intimate content leaking through a side channel

**Attacker:** opportunistic. Logs, backups, crash reports and analytics are four separate
exfiltration paths, and three of them leave the country.

| Path | Control | Verified |
|---|---|---|
| **Operational logs** | Deny-by-default scrubber on field names **and** value shapes; prose bounded at 200 chars; dev throws | **✓** 12 unit tests, one per prohibited category |
| Logs — bypass routes | CI blocks direct `console.*`, object spreading, raw error logging | **✓** `logging_rule.sh` |
| **Backups** | Assurance artefacts never enter the database, so they cannot be in its backup set | **✓** 030 scans the whole database for artefact-shaped columns |
| Backups — deleted data | 7-day PITR bounds recoverability (D-M5-03) | design; platform feature |
| **Crash reports** | Crashlytics carries no profile content or prompt text | **not yet wired** |
| **Analytics** | Aggregate guardrails only; no user id in any metric | **✓** 060 asserts no identifying column |
| Telemetry | Latency table carries **no** user reference at all | **✓** 060 |
| Provider errors | Destruction failures record a **code**, and a message is refused | **✓** 050 |

**This is load-bearing rather than hygienic because platform logs are stored outside
Canada** (region verification §2.7). A logged answer is also an international transfer of
intimate personal data.

**Residual risk: low–medium.** The gap is Crashlytics, which is not yet integrated. When
it is, the same discipline applies and needs its own assertion.

---

### T6 — Insider access

**Attacker:** staff, support, contractor, or anyone with database or support-tool access.

| Control | Implemented | Verified |
|---|---|---|
| **Minimization** — the most effective insider control available | ✓ | an insider cannot browse coordinates that do not exist |
| Append-only audit ledger, no application update or delete path | ✓ | **✓** 010 proves the triggers fire, and **survives recovery** |
| Operator-initiated sensitive events **require a reason** | ✓ | **✓** 040 |
| Revoking a verification requires a reason, recorded | ✓ | **✓** 040 |
| No personal data in logs | ✓ | **✓** §T5 |
| Overdue destruction visible as a number | ✓ | **✓** 050 |

**Residual risk: medium, and inherent.** A database administrator can read coarse cells
and profile content for all users. Minimization, audit and least privilege bound it; they
do not eliminate it. **Role-restricted support tooling is not built** — there is no
support surface yet, and when there is, it must receive banded values rather than precise
ones.

---

### T7 — Forged or replayed assurance outcome

**Attacker:** anyone who can reach the callback endpoint.

**Attack:** POST `outcome: passed` to the callback, or replay a captured callback.

| Control | Implemented | Verified |
|---|---|---|
| **The outcome is read back from the provider**, never taken from the request body | ✓ | code-level; HTTP test outstanding |
| The method class comes from the recorded attempt, not the body | ✓ | code-level |
| Shared-secret auth with a **constant-time** comparison | ✓ | a byte-at-a-time timing leak would surrender the secret |
| Provider reference is **server-held and never returned to the client** | ✓ | **✓** 090 — no grant, no policy |
| Attempt consumed **exactly once**, atomically | ✓ | **✓** 090 — duplicate delivery is inert |
| Unknown, consumed and expired refs are indistinguishable | ✓ | **✓** 090 |
| Biometric methods require a live prior consent | ✓ | **✓** 030 |
| A jurisdiction-prohibited method is refused even with consent | ✓ | **✓** 030 |

**What changed because of this threat:** the first callback draft resolved the user as
"the most recent pending user", because the provider reference was minted and discarded.
**Under concurrency that verifies the wrong person** — two users starting attempts in the
same window could have outcomes swapped. Migration 0013 replaced the guess with an exact
mapping. This was the most serious defect found in M5 and it was found by writing the
threat model, not by a test.

**Residual risk: low once the real provider is integrated; the stub path is sound.**
The callback is not yet exercised over HTTP in CI — listed as outstanding.

---

## 3. Baseline controls

| Control | Status |
|---|---|
| RLS on every table in `app`, `policy`, `audit` | ✓ verified, incl. after recovery |
| Service-role key never in a client bundle | ✓ by construction |
| TLS everywhere | platform |
| Rate limiting on auth, discovery and assurance endpoints | **not implemented** — M6 |
| Dependency scanning in CI | **not implemented** |
| Incident response path incl. Law 25 / PIPEDA / US state breach notification | **not written** |
| Migrations atomic; a failed apply leaves no trace | ✓ verified |

---

## 4. What this model says is missing

Ranked by how much it would cost to add later rather than now:

| # | Gap | When | Why it matters |
|---|---|---|---|
| 1 | **Discovery rate limiting and trilateration detection** | **M6, as an exit criterion** | T3's remaining exposure. Shipping discovery without them ships the attack |
| 2 | **A negative test per gated endpoint, as a standing rule** | M6 | T4's control is only as good as its coverage |
| 3 | HTTP-level tests for the callback and the constant-shape responses | M5 remainder / M6 | T2 and T7 are verified at the unit and data layers, not over the wire |
| 4 | Crashlytics content discipline | when wired | T5's open path |
| 5 | Escalation timing enforcement, not just reporting | M7 | T2's known limit |
| 6 | Incident response and breach notification runbook | M11 | Required before `public`; cheap to write, slow to need |
| 7 | Role-restricted support tooling with banded values | when support exists | T6 |
| 8 | Dependency scanning | M5 remainder | Routine |
| 9 | External penetration test | **M11**, against a working system | Nothing to test at M5 |

---

## 5. Honest summary

**Three threats are closed structurally** — T1 by the domain-layer mandate and the state
machine, T3's data-at-rest exposure by minimization, T7 by the attempt mapping. Those are
the ones that would have been expensive to retrofit, and they are the ones the
architecture was shaped around.

**T2 and T4 are architecturally sound but thinly exercised**, because there is one gated
endpoint and no escalation surface yet. They will be genuinely tested in M6 and M7.

**T3's residual risk is the one I would not describe as handled.** A coarsened cell is a
real mitigation and a neighbourhood is still a neighbourhood. The honest position is that
the data controls are as strong as the design allows, the *product* affordances that
address the rest — blocking before matching, a chosen area rather than a current one,
hiding distance entirely — are M6 decisions, and one of them (D-M5-10) is already on the
record as deferred.

**T6 is bounded, not solved**, and that is a property of having a database.
