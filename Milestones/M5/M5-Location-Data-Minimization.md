# M5 — Location Data Minimization and Threat Model

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED 2026-10-15, with D-M5-07 modified. Implemented in migration 0005.** | 2026-10-15 | Product owner / Engineering / Privacy / Safety |

Required by the **M5 gate conditional approval**, which **modified §13.5**: do not adopt "precise
storage, coarse serving" as the default rule. Apply **data minimization first**, define the minimum
precision and retention **independently per purpose**, and threat-model stalking, account
compromise, insider access and repeated-distance trilateration before freezing the first location
migration.

Implemented as **FDD E2** and **TDD E4** (v2.5).

> **The modification was right, and the reasoning is worth stating.** "Precise storage, coarse
> serving" closes exactly one threat — the client-side leak — and leaves the other three untouched.
> A precise coordinate that exists is a precise coordinate that can be subpoenaed, exfiltrated,
> queried by an insider, or exposed by a future feature written by someone who never read §13.5.
> **Minimization removes the asset; serving controls only guard it.**

---

## 1. The principle that replaces the default rule

**No purpose receives more location precision than it needs, and no precision is retained longer
than its purpose lives.** Precision is justified per purpose, in writing, or it is not stored.

**Persistent exact coordinates require a documented purpose that a coarsened representation cannot
serve.** As analysed below, **no purpose in the MVP requires persistent exact coordinates for a
user.** The product therefore stores none.

That is a stronger position than the gate proposed, and it is achievable because of something the
product's own design makes true: **Twinnin does not sort candidates by metres.** Discovery is
interest- and intensity-led with a distance constraint, not a proximity ranking. A dating product
that ranked strictly by distance would have a genuine argument for precision. This one does not.

---

## 2. Purpose-by-purpose determination

### 2.1 Jurisdiction determination

| | |
|---|---|
| **What it actually needs** | Which province, territory or state the user is in. Nothing finer |
| **Minimum precision** | **Jurisdiction identifier only. No coordinate retained** |
| **Retention** | Current value, plus an audited change history (a jurisdiction change alters policy, so it must be auditable per FDD E4) |
| **Resolution input** | A coordinate or a network signal may be used *transiently* to resolve the identifier, then discarded in the same request |

The whole jurisdiction engine consumes an identifier. Storing a coordinate to serve it would be
retaining a precise asset to answer a coarse question.

### 2.2 Discovery and distance display

| | |
|---|---|
| **What it actually needs** | "Is this candidate within the user's chosen radius", and a distance to display |
| **Minimum precision** | **A coarsened cell, approximately 2–5 km.** Served distance is **banded** |
| **Retention** | **Current value only, replaced on update.** No location history |
| **Never** | A counterparty coordinate, or an unbanded distance, reaches a client |

**On accuracy:** at a 2–5 km cell, a "within 25 km" filter is correct to within one cell. Candidate
quality is unaffected, because radius is a constraint rather than a sort key. The honest cost is
that "3.2 km away" becomes **"under 5 km away"** — and a banded distance is the correct product
answer anyway, since a precise figure invites exactly the repeated-measurement behaviour §3.4
describes.

**No location history is the load-bearing choice here.** A current-value-only column cannot be
mined for a pattern of life. A history table is the single most dangerous artefact this product
could accumulate, and it has no feature justification.

### 2.3 Game Now availability

| | |
|---|---|
| **What it actually needs** | Enough locality to populate a live pool, plus jurisdiction for the content ceiling |
| **Minimum precision** | The **same coarsened cell** as discovery. Never a separate, finer representation |
| **Retention** | **Ephemeral — session lifetime.** Availability is a transient state, not a stored attribute |

Game Now is the most likely place for someone to argue that finer precision improves matching. It
does not: the pool is bounded by who is online and by the ceiling intersection, and both are
coarser constraints than location.

### 2.4 Venue search and date planning

| | |
|---|---|
| **What it actually needs** | A precise-enough query point to search venues, at the moment of searching |
| **Minimum precision** | A **transient query coordinate** — or, better, a user-chosen area or neighbourhood |
| **Retention** | **Not persisted to the user record.** Not retained beyond the request and its audit entry |
| **Note** | The *selected venue* is persisted; it is the date's location, not the user's |

This is the one purpose with a real argument for precision, and it survives as a **transient**
rather than a stored value. A venue search is user-initiated and momentary. **Prefer letting the
user name an area** — which is also better product design, because people plan dates where they
intend to be, not where they happen to be standing.

### 2.5 Safety, fraud and abuse investigation

| | |
|---|---|
| **What it actually needs** | Only what an open report or investigation requires, when one exists |
| **Minimum precision** | **Only what the specific case requires**, captured at report time — not retained in advance against hypothetical future need |
| **Retention** | Case lifetime under the retention policy, then destroyed, with destruction evidenced |
| **Access** | Role-restricted, individually audited (§3.3) |

**The temptation here is the dangerous one:** safety is the argument that justifies retaining
everything. It should be resisted precisely because it is persuasive. Retaining precise location
history for all users to serve investigations of a few converts the entire user base into a
standing surveillance asset — and that asset is itself a safety risk for the users it claims to
protect, most of whom in this product are at risk from individuals rather than from strangers.

**Where a case requires precision, it is captured for that case**, with a documented basis and an
audit record.

---

## 3. Threat model

Four threats as directed. For each: what the attack is, what the above makes possible, and the
residual risk.

### 3.1 Stalking by a matched or former-matched user

**The primary safety threat in a dating product, and the attacker is not a stranger.** They have
legitimate access to the product, may have been matched, may have chatted, and may know the user's
name, workplace or routine. They do not need a breach — they need the product to tell them where
someone is.

| Control | Effect |
|---|---|
| Coarsened cell plus **banded** distance | Removes the fine-grained signal a stalker triangulates with |
| **No location history** | Removes pattern-of-life inference entirely — the difference between "roughly where they are" and "when they are usually there" |
| Rate-limited discovery, trilateration detection (§3.4) | Makes repeated measurement expensive and visible |
| No counterparty coordinate ever served | Removes the direct read |
| Blocking removes mutual discoverability | A blocked user cannot resume measuring |

**Residual risk, stated honestly:** a coarsened cell still narrows someone to a neighbourhood, and
for a user whose safety depends on an ex-partner not knowing their neighbourhood, that is not
nothing. **Mitigation is a product affordance, not a data control:** the ability to block before
matching, to appear only in a chosen area rather than a current one, and per-jurisdiction safety
resources (M0 C10) that are already in scope at M9. **A "hide my distance entirely" option should
be considered at M6** — recorded as an open recommendation, not a decision taken here.

### 3.2 Account compromise

The attacker holds a victim's credentials or session and reads whatever the account can read.

| Control | Effect |
|---|---|
| Minimization | **A compromised account cannot reveal what was never stored.** No history, no precise coordinate, no coordinate for other users |
| Server-side coarsening (TDD E4) | The compromised client gets the same banded values a legitimate one does; there is no privileged precise path to abuse |
| Rate limits apply per account, not per session | Compromise does not lift the trilateration limit |

**This is where minimization pays off most clearly.** Under "precise storage, coarse serving", a
compromised *account* still only sees coarse values — but a compromised **API key, service role or
backup** sees everything precise. Under minimization there is nothing precise to see.

**Residual risk:** the attacker learns the victim's own coarse cell and their candidates' banded
distances. Standard account-security controls (session management, re-authentication for sensitive
changes, breach notification under Law 25/PIPEDA/US state regimes) carry the rest.

### 3.3 Insider access

Staff, support, contractors and anyone with database or support-tool access.

| Control | Effect |
|---|---|
| Minimization | **The most effective insider control available**: an insider cannot browse precise locations that do not exist |
| Role-restricted access to safety case data, individually audited | The one place precision can exist is the one place every access is recorded |
| Audit records are append-only and transactional (FDD E3 / TDD E5) | An insider cannot quietly erase the record of their own access |
| No personal data in operational logs (TDD E5) | Closes the side channel — **and this matters more than it looks, because logs leave Canada** (see the region verification §2.7) |
| Support tooling shows banded values | Support does not need precision, so it does not receive it |

**Residual risk:** a database administrator can read coarse cells for all users. Accepted;
addressed by access minimization, audit, and the fact that the coarse value is of limited value.

### 3.4 Repeated-distance trilateration

The classic and well-documented attack on dating products: an attacker moves a declared position
(or uses several accounts), records the distance to a target each time, and intersects the circles.
With precise distances this locates someone to within metres, and it has been demonstrated
repeatedly against real products.

| Control | Effect |
|---|---|
| **Banded distance** rather than a figure | The intersection resolves to a band intersection, not a point. This is the control that actually defeats the attack |
| **Coarsened cell** as the stored value | The underlying truth is already cell-level, so no amount of measurement resolves below it |
| **Band boundaries quantised to fixed thresholds**, not computed from precise values | Prevents boundary-crossing from leaking fine position — otherwise an attacker binary-searches the boundary |
| **Rate limiting** on discovery per user | Bounds measurement count |
| **Detection:** repeated-query patterns are a safety signal, logged and reviewable | Turns a silent attack into a visible one |
| Self-reported position changes are themselves rate-limited and audited | Removes the cheap way to move the measuring point |

**The quantised-boundary point is the subtle one and is easy to get wrong.** Serving "under 5 km"
computed from a precise distance still leaks precision at the boundary: an attacker who can move
until the band flips has learned the 5 km circle to high accuracy. **Bands must be computed from the
coarsened cell, not from a precise distance** — recorded in TDD E4.

**Residual risk:** an attacker with many accounts and patience resolves a target to their cell. That
is the designed floor, and it is why the cell size is a safety parameter rather than a tuning
constant.

---

## 4. What this requires before the first location migration

The gate's instruction was that this be settled before the migration is frozen. Concretely:

| # | Requirement | Status |
|---|---|---|
| 1 | Per-purpose precision and retention table | **Defined** — §2, FDD E2 |
| 2 | No persistent exact user coordinate anywhere in the schema | **Decided** — no MVP purpose justifies one |
| 3 | **No location history table.** Current value only | **Decided** — §2.2 |
| 4 | Cell size as a named, documented safety parameter | **Open — D-M5-07.** Recommended 2–5 km; it is a safety/quality trade-off and yours to set |
| 5 | Band thresholds fixed and quantised, computed from the cell | **Defined** — §3.4, TDD E4 |
| 6 | Location columns carry purpose, retention class and lawful basis from migration one | **Defined** — TDD E4 |
| 7 | Discovery rate limits and trilateration detection | **Defined**; thresholds are tuning, set during M6 |
| 8 | Each purpose recorded in the retention policy per jurisdiction | **Depends on counsel's findings** for retention periods. The structure is defined; the periods are policy rows |

**Items 4 and 8 are the only ones not fully closed.** Item 4 needs your decision; item 8 needs
counsel, and it is a policy row rather than a schema change — the architecture holds it as data, so
a late answer does not change code.

---

## 5. What the product gives up

Stated plainly, because a minimization document that claims no cost is not credible.

| Lost | Assessment |
|---|---|
| Precise "1.2 km away" | **Not a loss.** A banded distance is the better product answer and the precise one is a vector |
| Distance-ranked discovery ordering | Would require precision. **Not how this product ranks**, and adopting it later would be a CR with a privacy assessment |
| "You were both at the same venue" style features | Genuinely foreclosed without a new purpose, new precision and a new assessment. Not in MVP scope |
| Retrospective safety investigation using location history | **Foreclosed by design**, and §2.5 explains why that is the right trade |
| Fine-grained Game Now locality | Unaffected in practice; the pool is bounded by who is online |

---

## 6. Decisions requiring approval

| # | Decision | Outcome 2026-10-15 |
|---|---|---|
| **D-M5-07** | Coarsened cell size | **APPROVED AS MODIFIED.** ~3 km-equivalent is the **initial test configuration**, not a fixed value. **Resolution must be configurable, never encoded as a permanent schema or business-rule assumption. Raw cell identifiers are never exposed to another user. Privacy/utility must be validated before M6 exit.** Implemented: `app.location_cell_configs` holds resolution as data with `validated_at` still null; `distance_band_between()` returns an i18n band key only; no policy grants another user's cell row |
| **D-M5-08** | No location history table at MVP | **APPROVED.** One row per user, replaced on update. Also, deliberately, **no audit trail of ordinary movement** — an audit of position changes would reconstruct exactly the history this decision removes |
| **D-M5-09** | Venue search uses a user-chosen area in preference to current position | **APPROVED** |
| **D-M5-10** | "Hide my distance entirely" user control | **Deferred to M6** as recorded |

### 6.1 How the modification changed the implementation

The modification is the reason three things in migration 0005 look the way they do, and
each would have been different under a fixed 3 km rule:

| Requirement | Consequence in code |
|---|---|
| Configurable, not a permanent assumption | Resolution is a **row** in `app.location_cell_configs`, and distance bands are keyed to a config id. No function, constraint or query hardcodes 3 km |
| Never expose raw cell identifiers | `distance_band_between()` returns a band **key**; there is no RLS policy granting any user another user's cell row; `location_cell_configs` is not client-readable at all, because resolution is itself attack-relevant |
| Validate before M6 exit | `validated_at` and `validation_note` exist and are **null**, with the requirement recorded on the table. An unvalidated configuration is permitted in dev only |

One consequence worth stating: **changing the active resolution cannot re-derive existing
cells**, because no precise coordinate is retained. `app.rederive_location_cells()` raises
an error saying so, rather than existing as a function somebody expects to work. Cells are
replaced as users next report position.

---

## 7. Status

Blocks the first location migration, per the gate instruction. **FDD E2 and TDD E4 record the
outcome in the specs.** D-M5-07 and D-M5-08 need approval before that migration is written;
D-M5-09 and D-M5-10 can follow in M6 and M9 respectively.
