# M5 — Architecture Gate Resolution

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **GATE APPROVED 2026-10-15. All D-M5 decisions settled. Implementation authorized.** | 2026-10-15 | Product owner / Engineering |

> ## M5 ARCHITECTURE GATE — **APPROVED 2026-10-15. IMPLEMENTATION AUTHORIZED.**
>
> All recommended D-M5 decisions approved **except D-M5-07, which was modified**:
> ~3 km-equivalent cells are the **initial test configuration**; cell resolution must be
> **configurable, not encoded as a permanent schema or business-rule assumption**; raw
> cell identifiers are **never exposed to another user**; privacy/utility must be
> **validated before M6 exit**.
>
> **D-M5-03:** 7-day PITR for production, and **PITR retention is operational backup
> policy, kept distinct from application and legal retention policy.**
> **D-M5-08:** no persistent user location history.
> **D-M5-14:** provider-held artefacts preferred; dedicated isolated storage only where
> provider or legal requirements make it necessary; the primary application database
> remains **result-only**.
>
> **DEV PROVISIONING AUTHORIZED** — `ca-central-1`, synthetic fixtures only, no real
> users, no production personal data, no biometric/document data, no production
> credentials, lowest/free tier, no PITR. Staging only when integration testing requires
> it. **Production provisioning and age-assurance vendor selection remain prohibited.**
>
> Implementation status: `M5-Implementation-Progress.md`.
> Provisioning: `M5-Dev-Provisioning-Runbook.md` — **authorized, not yet executed.**
>
> ---
>
> **Earlier banner, retained as the record of the conditional stage:**
>
> **M5 ARCHITECTURE GATE — CONDITIONALLY APPROVED 2026-10-15.** Architecture direction approved.
> §13.2, §13.3, §13.6, §13.7 and §13.8 approved as recommended. **§13.5 modified** — data
> minimization first, per-purpose precision and retention, threat model before the first location
> migration. CR-006's 31–44 week range accepted as a **planning range, not a committed delivery
> date.**
>
> **Still withheld:** no production infrastructure provisioned, **no age-assurance vendor
> committed.**

This document closes the gate: the six TDD conflicts are formally resolved and written into the
specs, the D-M5 decision register is presented, and §7 answers whether implementation is ready to
begin.

| Deliverable | Where |
|---|---|
| The gate itself, 12 items | `M5-Architecture-Decision-Gate.md` |
| Canadian-region verification, 8 capabilities with evidence | `M5-Canadian-Region-Verification.md` |
| §13.5 as modified — minimization and threat model | `M5-Location-Data-Minimization.md` |
| Final proposed architecture | `M5-Final-Architecture.md` |
| Spec amendments | `FDD-v2.5-Amendments.md`, `TDD-v2.5-Amendments.md`, `Milestones-v2.3-Amendments.md` |
| Change requests | CR-018 (M7 exit gate), CR-019 (Amendment E) — both approved |

---

## 1. The six TDD conflicts — formally resolved

All six are resolved in the specifications, not in a design note. **Specs advanced to FDD v2.5 /
TDD v2.5 (Amendment E), approved as CR-019.** Milestones advanced to v2.3 (Amendment C5, CR-018).

| # | Conflict | Resolution | Spec |
|---|---|---|---|
| 13.2 | Server authority needed an API layer the TDD did not mandate | **Mandated.** An authenticated server-side domain layer is the only writer of authoritative state and validates every transition against the state machine. **RLS is defence in depth and never the sole control over an authoritative mutation.** No client write path exists to those tables | **FDD E1 · TDD E1** |
| 13.3 | Canadian residency vs US latency SLOs | **Canadian primary retained.** Latency measured for Canadian and US users separately from M5, segmented by country. **No replication of personal data outside Canada without an approved CR.** Mitigation is region-pinned execution, local optimistic feedback with server confirmation, and protocol efficiency | **FDD E6 · TDD E3** |
| 13.4 | Realtime as transport vs server-authoritative state | **Realtime is a transport for server-authored changes only.** Clients subscribe and read; a client never writes a row another client consumes as game state. Escalation responses are constant in shape and timing, **verified by test** | **TDD E2** |
| 13.5 | Geospatial precision vs location-inference privacy | **Modified as directed.** "Precise storage, coarse serving" is **not** the rule. Minimization first; precision and retention determined per purpose; threat model for stalking, account compromise, insider access and trilateration. **Outcome: no MVP purpose justifies a persistent exact user coordinate, and there is no location history table** | **FDD E2 · TDD E4** |
| 13.6 | Audit durability not satisfiable by log streams | **Audited events are durable database records**, written in the same transaction as the state change for the named sensitive classes — if the audit write fails, the change does not occur. Append-only. **Operational logs are not the audit ledger** | **FDD E3 · TDD E5** |
| 13.7 | Backup retention vs biometric destruction and deletion rights | **Assurance artefacts are excluded from the primary database and its ordinary backup set.** The application datastore holds only the minimum verification result and metadata approved policy requires, non-reversible to the artefact. Destruction is confirmable and evidenced | **FDD E5 · TDD E7** |
| 13.8 | Policy caching vs never-stale policy | **Every policy-derived decision records the policy identifier and version under which it was made.** Short bounded cache; every policy write advances a version token; the resolver returns the version and it is persisted on the decision | **FDD E4 · TDD E6** |

Traceability updated in `M1/M1-FDD-Traceability.md`.

### 1.1 What the region verification changed about these resolutions

Verifying the platform rather than assuming it moved two of them:

- **§13.3 is now confirmed by the platform's own limits, not only by preference.** Read replicas
  serve read-only REST traffic and **cannot serve auth, storage or realtime** — the three services
  interactive play depends on. A US replica would have taken the full privacy cost of exporting
  Canadian personal data and delivered almost none of the latency benefit it was proposed for.
- **§13.3's mitigation is weaker than the gate implied.** Functions deploy **globally by default**
  and must be **pinned** to `ca-central-1` for residency — and pinning is precisely what removes the
  benefit for a US user. Latency mitigation rests on protocol efficiency and the fact that no
  approved renderer rewards being faster than the other player, which the M4 design already
  guarantees.

And one assertion in the gate document was simply wrong: **§8 claimed operational logs must stay in
the Canadian region. They do not and cannot** — the platform ingests and stores logs outside the
region. It is a C17 register entry and it makes the no-personal-data-in-logs rule load-bearing
rather than hygienic. D-M5-04.

---

## 2. CR-018 — M7 exit gate (raised and approved)

**Raised and approved as directed.** M7 — Game Engine can no longer exit on function alone.

Revised M7 exit gate:

1. Two-user game end-to-end passes **for all five renderers**; **and**
2. **All five renderers carry implemented, approved production visual and material treatment**;
   **and**
3. The **four-axis distinction requirement passes per renderer** — composition, gesture, material,
   reveal path — under the monochrome, text-removed test.

**Placeholder or geometric art does not satisfy the gate.** This closes the exact failure the
reforecast flagged: M7's old gate was satisfiable with placeholder art, so an art slip would not
have surfaced until M11.

**It lengthens M7; it does not add scope.** The production treatment was already required by the
approved M2 and M4 baselines. The amendment makes the gate capable of detecting its absence.
Recorded in Milestones v2.3 Amendment C5.

---

## 3. Items accepted as recorded

| Item | Status |
|---|---|
| §13.2 API layer mandate; RLS as defence in depth | **Approved** → FDD E1 / TDD E1 |
| §13.3 Canadian primary; measure both countries; no US replication without CR | **Approved** → FDD E6 / TDD E3 |
| §13.6 audit ledger clarification | **Approved** → FDD E3 / TDD E5 |
| §13.7 assurance artefacts outside the primary DB and its backup set | **Approved** → FDD E5 / TDD E7 |
| §13.8 policy version recorded on every policy-derived decision | **Approved** → FDD E4 / TDD E6 |
| §13.5 | **Modified** → `M5-Location-Data-Minimization.md`, FDD E2 / TDD E4 |
| CR-006 31–44 week range | **Accepted as a planning range, explicitly not a committed delivery date**, dependent on engineering, content, art, localization and legal work proceeding in parallel |
| Canadian-region verification, eight capabilities, DB and backup residency separately | **Complete** — 6 PASS, 1 PARTIAL, 1 FAIL; **D-b satisfied, no CR required** |
| Prompt workstream continues in parallel, with an inter-reviewer agreement metric | **Applied** — `WORKSTREAM-Prompt-Catalogue.md` §7.1, W-01 |
| 400–600 prompts is **not** a launch KPI; readiness by coverage and quality; WYR tranche calibrates the final minimum | **Applied** — workstream §3 and §8, W-02 |

---

## 4. D-M5 decision register

> **ALL DECISIONS SETTLED 2026-10-15.** The eleven that were open are approved as
> recommended, **except D-M5-07, which was modified** — see the banner and
> `M5-Location-Data-Minimization.md`. D-M5-10 remains deferred to M6 as recorded.
> The table below is retained as the record of what was recommended and why.

**Eighteen decisions. Seven are already settled by your approvals above; eleven require your
approval.** Four of the eleven block specific first-migration work and are marked **BLOCKS**.

### 4.1 Settled by the gate approval — recorded, no action needed

| # | Decision | Outcome |
|---|---|---|
| D-M5-01 | Authenticated server-side domain layer is the sole writer of authoritative state; RLS is defence in depth | **Approved** (§13.2) |
| D-M5-02 | Canadian primary region; measure CA and US latency from M5; no US replication without a CR | **Approved** (§13.3) |
| D-M5-12 | Audit ledger in the primary database, transactional with the change for named sensitive classes, append-only | **Approved** (§13.6) |
| D-M5-13 | Policy identifier and version persisted on every policy-derived decision | **Approved** (§13.8) |
| D-M5-15 | Age-assurance abstraction built now; **no vendor selected**; non-biometric path mandatory; stub provider in non-production | **Approved** — M0 C3/C4 already require it |
| D-M5-17 | Realtime is transport only; escalation responses constant in shape and timing, verified by test | **Approved** (§13.4) |
| D-M5-18 | Six conflicts resolved in the specs before implementation; FDD/TDD v2.5, Milestones v2.3 | **Approved** — CR-018, CR-019 |

### 4.2 Requiring your approval

| # | Decision | Options | Recommendation | Why | Blocks? |
|---|---|---|---|---|---|
| **D-M5-03** | PITR retention window | 7 / 14 / 28 days (≈US$100 / $200 / $400 per month) | **7 days** | Cheapest **and** shortest deleted-data recoverability window. Longer windows cost more and weaken the C16 position for recovery capability this product does not need. The compliance-optimal choice is also the cheapest | **BLOCKS** backup design |
| **D-M5-04** | Operational log residency | a) Accept EU storage under the DPA/SCC basis with controls · b) Self-host logging in region · c) Minimise logging drastically | **(a)** — accept, with the **no-personal-data-in-logs rule enforced in review and CI**, and a C17 register entry | Self-hosting is disproportionate for diagnostics that must contain no personal data by rule. But the rule stops being advisory: a log line with an answer in it is now also an international transfer of intimate data | No |
| **D-M5-05** | CDN caching of personal media | Public cached / signed non-cached | **Signed, non-cached** for personal media; CDN for non-personal assets only | Profile photographs are personal data; a public cache places copies outside the region and outside deletion control | No |
| **D-M5-06** | Function region pinning | Pin / rely on default | **Pin every function touching personal data to `ca-central-1`**, and treat an unpinned one as a CI-detectable defect | The platform default is **global execution**. The unsafe option is the default, so this needs mechanical enforcement | No |
| **D-M5-07** | Coarsened location cell size | 2 km / 3 km / 5 km | **3 km** | A safety parameter, not a tuning constant: smaller improves radius accuracy at the edges, larger improves resistance to stalking. 3 km is the balance point | **BLOCKS** first location migration |
| **D-M5-08** | Location history table at MVP | None / retain history | **None.** Current value only, replaced on update | Removes pattern-of-life inference entirely — the difference between "roughly where they are" and "when they are usually there." No MVP feature needs it | **BLOCKS** first location migration |
| **D-M5-09** | Venue search position source | User-chosen area / current precise position | **User-chosen area preferred** | Better product design — people plan dates where they intend to be — and it removes the last purpose with an argument for a precise coordinate | No |
| **D-M5-11** | Environments and where PITR applies | 3 projects, PITR on production only / PITR everywhere / 2 projects | **Three projects; PITR on production only** | Staging must behave like production but holds no real personal data, so it needs no PITR. Saves ~US$100/month per environment avoided | No |
| **D-M5-14** | Where assurance artefacts live | a) Provider-held where the contract permits · b) Dedicated store with an independent lifecycle · c) Hybrid by method | **(a) preferred, (b) as the fallback**, decided per method once the vendor is known | Provider-held is strongest: the artefact never enters our estate, so destruction is the provider's contractual obligation and our backup set is clean by construction. Some methods will not support it | **BLOCKS** assurance schema |
| **D-M5-16** | Staging data policy | Anonymised fixtures / production clone | **Anonymised fixtures. Production cloning prohibited** | A production clone into staging is a privacy incident with extra steps, and it is the shortcut teams take under deadline. M0 C5–C7 and C16 |  No |
| **D-M5-19** | Dedicated secret manager at M5 | Defer / adopt now | **Defer.** CI secret store plus platform function secrets; revisit at M10/M11 | Adds a component and a bill before there is traffic to justify it. Recorded as a deferral to revisit, not a decision to forget | No |

### 4.3 Deferred by design

| # | Decision | Deferred to | Why |
|---|---|---|---|
| D-M5-10 | "Hide my distance entirely" user control | **M6** | Flagged as the residual-risk mitigation for stalking (§3.1 of the minimization doc). It is a product decision with discovery-quality implications, and M6 owns discovery |

---

## 5. Open items that do not block starting

| # | Item | Blocks | Action |
|---|---|---|---|
| O-1 | **Written vendor confirmation of database and backup residency, stated separately** (V-1) | A jurisdiction reaching `public` | Request under the DPA now; response time is not controllable |
| O-2 | Realtime capacity and failover routing confirmation (V-2) | Beta capacity sizing | Same request |
| O-3 | Current subprocessor list and processing locations | C17 register completeness | Same request |
| O-4 | **Counsel's biometric opinion (C3)** | **Age-assurance vendor selection and M5 exit** | **Engage within two weeks** — 4–8 weeks elapsed, and it is on the critical path to M5 exit |
| O-5 | Retention periods per jurisdiction and data category (C16) | Policy **rows**, not schema | The architecture holds them as data; a late answer changes data, not code |
| O-6 | US state AV matrix (C1) | Policy rows | As O-5 |

**O-4 is the one that becomes a schedule event if it waits.** Everything else is parallel.

---

## 6. Consistency check against the frozen baselines

| Baseline | Result |
|---|---|
| M0 scope and compliance register | **No conflict.** C8 satisfied; C17 gains the log-residency and subprocessor entries; C16 strengthened by FDD E5; C3/C4 unchanged and still blocking vendor selection |
| D-b standing condition | **Not triggered.** No required capability is unavailable in the Canadian region, so no workaround and no region change — nothing to raise |
| M1 UX baseline | **No conflict.** Progressive onboarding unaffected; endpoint-level enforcement of `verification_state` reinforced by FDD E1 |
| M2 / M3 visual baselines | **No conflict.** Amendment E touches no visual rule |
| M4 game baseline | **No conflict.** TDD E2 encodes the escalation privacy model M4 established; CR-018 strengthens the M7 gate in M4's favour |
| CLAUDE.md rules | Rules 6, 7, 13, 14, 31, 35, 36 all reinforced. Rule 3 and rule 40 updated for the gate's conditional approval |

One correction for the record: **the gate document's §8 claim that operational logs must remain in
the Canadian region was wrong**, and its §14 monthly cost estimate was low because PITR is a paid
add-on rather than a plan inclusion. Both are corrected in the verification document and in §4
above.

---

## 7. Is implementation ready to begin?

**Yes — conditionally, and the conditions are small and specific.**

The architecture is resolved. All six TDD conflicts are closed in the specs rather than in a note.
The Canadian region is verified with written evidence. Location handling is settled at a stronger
position than the gate proposed. Nothing in the frozen baselines conflicts.

**Two things stand between this document and the first line of code.**

**1. Eleven D-M5 decisions need your approval, and four of them block specific first work.**
D-M5-03 (PITR window) blocks backup design; **D-M5-07 (cell size) and D-M5-08 (no history table)
block the first location migration**; D-M5-14 (artefact location) blocks the assurance schema. The
other seven can be approved alongside without gating anything.

**2. Beginning implementation requires a non-production environment, which means provisioning
something — and I am not treating your instruction as covering that.** You withheld **production**
infrastructure and the age-assurance vendor. A `dev` project is neither, but rule 40 and rule 3
prohibit provisioning before approval, and I would rather ask than interpret. **Please confirm
explicitly that provisioning a non-production `dev` environment is authorised.** Nothing has been
created.

**What can then begin immediately, in order:**

| Order | Work | Gated on |
|---|---|---|
| 1 | Repository, CI verify stage, Firebase dependency allowlist, migration tooling | Nothing — no infrastructure needed |
| 2 | Domain-layer service skeleton, auth middleware, error contract | Nothing |
| 3 | Jurisdiction policy tables, resolver, per-pair intersection tests, version stamping | Nothing — **rows** await counsel, structure does not |
| 4 | Audit ledger tables and the transactional write path | Nothing |
| 5 | Identity, profile, `verification_state`, endpoint-level unverified enforcement | Nothing |
| 6 | Age-assurance abstraction with a stub provider | D-M5-14 for the artefact schema; **no vendor** |
| 7 | **First location migration** | **D-M5-07 and D-M5-08** |
| 8 | Backup and PITR configuration, recovery test | D-M5-03, and the `dev`/`staging` authorisation |

**What must not begin:** production provisioning, any paid plan, any vendor commitment, and the
age-assurance provider selection (blocked by C3 until counsel's opinion lands).

**Recommended sequence for you:** approve the eleven D-M5 decisions (or amend them), authorise the
non-production environment, and send the DPA request and the counsel engagement. Implementation
items 1–5 can start the same day; items 6–8 follow the decisions.
