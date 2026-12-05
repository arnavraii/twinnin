# M5 — Architecture & Infrastructure Decision Gate

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **CONDITIONALLY APPROVED 2026-10-15 — see `M5-Gate-Resolution.md`** | 2026-10-15 | Product owner / Engineering |

M5 — Engineering / Backend Foundation begins here, at a decision gate, **not at code.**

> **NOTHING HAS BEEN PROVISIONED AND NO VENDOR HAS BEEN COMMITTED.**
>
> - No cloud project, database, storage bucket, CI runner or secret store exists.
> - No paid plan has been selected, no account upgraded, no contract signed.
> - No Flutter or application scaffolding exists. No migration has been written or run.
> - Every figure below is a published list price or a sized estimate, **not a quote.**
>
> This document presents **recommendations, alternatives, cost implications and conflicts with
> the approved TDD** for twelve items. Implementation proceeds only after it is reviewed.

**Six genuine conflicts with the approved TDD were found.** They are in §13 and four of them
require a decision — not a workaround — before implementation.

---

> ## GATE OUTCOME — CONDITIONALLY APPROVED 2026-10-15
>
> | Item | Outcome |
> |---|---|
> | §13.2 API layer mandate; RLS as defence in depth | **Approved** → FDD E1 / TDD E1 |
> | §13.3 Canadian primary; measure both countries; no US replication without a CR | **Approved** → FDD E6 / TDD E3 |
> | **§13.5 geospatial** | **MODIFIED — data minimization first, per purpose, with a threat model.** Superseded by `M5-Location-Data-Minimization.md` → FDD E2 / TDD E4 |
> | §13.6 audit ledger | **Approved** → FDD E3 / TDD E5 |
> | §13.7 assurance artefacts outside the primary DB and backup set | **Approved** → FDD E5 / TDD E7 |
> | §13.8 policy version on every decision | **Approved** → FDD E4 / TDD E6 |
>
> All six conflicts are now **resolved in the specs** — FDD/TDD **v2.5** (Amendment E, CR-019).
> M7's exit gate amended by **CR-018** (Milestones v2.3). Resolution, the D-M5 register and the
> implementation-readiness answer are in **`M5-Gate-Resolution.md`**.
>
> **Two statements in this document were corrected by the Canadian-region verification:**
>
> 1. **§8 was wrong** that operational logs must and can stay in the Canadian region. The
>    platform ingests and stores logs outside the region. It is a C17 register entry, and it makes
>    the no-personal-data-in-logs rule load-bearing. See the verification §2.7 and D-M5-04.
> 2. **§14 understated cost.** PITR is a **paid add-on at roughly US$100–400/month** plus a
>    required compute add-on, not a plan inclusion. The realistic production-inclusive figure is
>    **~US$250–400/month**, not "well under US$250/month".
>
> Also established: **a US read replica could not have served game traffic at all** — replicas
> serve read-only REST traffic and not auth, storage or realtime. §13.3's decision is confirmed by
> the platform's own limits.

---

## 1. Canadian primary-region capability verification

**Blocking.** M0 C8 / CR-004 / standing D-b condition.

### Recommendation

**Verify, then decide — and verify before anything else in M5.** Supabase offers a
Canada (Central) region, and it is the right default under D-b. But D-b is conditional on
*verified* TDD parity, and the parity question is not about whether the region exists. It is about
whether the managed features the TDD depends on are all available **in that specific region.**

The verification must produce a written answer for each of these, with evidence, not a vendor
marketing claim:

| Capability | TDD dependency | Why it is a parity risk |
|---|---|---|
| PostGIS extension availability and version | TDD 6 geospatial | Usually fine; confirm the version supports the index types used |
| Point-in-time recovery on the intended plan **in that region** | TDD backup/recovery | PITR is often plan-gated; the plan tier may differ by region |
| Read replicas, if the US latency strategy needs them | TDD B6 / §16 SLOs | **Highest risk item.** See §13.1 and §13.3 |
| Edge Function availability and cold-start behaviour from that region | TDD 8 | Regional function presence is not the same as regional *performance* |
| Realtime service capacity and regional routing | TDD 8 game transport | See §13.4 |
| Storage with a Canadian bucket location, not merely a Canadian control plane | M0 C8 | Data residency is about where bytes rest |
| Log and metric retention location | M0 C17 | Observability data is personal data; it must not silently leave |
| Backup *storage* location, separately from the database location | **M0 C8 + C16** | A Canadian database with backups resting elsewhere is not Canadian residency, and this is commonly overlooked |

### Alternatives

| Option | Assessment |
|---|---|
| **A. Supabase, Canada (Central) primary** | **Recommended, subject to verification.** Satisfies D-b directly; the whole TDD assumes managed Postgres |
| B. Supabase US primary with a documented cross-border transfer basis | **Contradicts D-b.** Would require a CR, and it weakens the Law 25 and PIPEDA position for no architectural gain |
| C. Self-managed Postgres on a Canadian IaaS region | Full control of residency and features; **adds an operations burden the project is not staffed for**, and discards the managed features the TDD assumes |
| D. Canadian primary with a US read replica for latency | Keeps residency for the system of record but **replicates personal data across the border** — a privacy question, not a performance one. See §13.3 |

### Cost implications

- Verification itself: **$0** — a free-tier project in the Canadian region is sufficient to test
  feature availability, and a free project is not "provisioning production infrastructure." It is
  still not created until this gate is reviewed.
- If PITR or read replicas force a higher plan tier: a materially higher monthly floor. Cannot be
  quoted honestly before the capability list is answered.
- Option C: no licence cost, substantial ongoing operations cost. Not recommended.

### TDD conflicts

**Potentially one, and it is the reason this item is first.** If read replicas or PITR are
unavailable on the intended plan in Canada (Central), the TDD's recovery and latency commitments
cannot be met as written. **Per the standing D-b condition: no workaround, no silent region
change — raise a CR.** §13.3 sets out what that CR would have to decide.

---

## 2. PostgreSQL / Supabase feasibility against the approved TDD

### Recommendation

**Proceed with Supabase-managed PostgreSQL as the system of record, with one explicit
architectural addition: a dedicated application API layer in front of the database for all
state-changing game and matching operations.**

The feasibility answer is yes, with a caveat the TDD does not currently resolve. PostgreSQL is
clearly right for this product: the data is relational (jurisdiction policy, pairings, sessions,
rounds, answers, prompt sources and renderings), the integrity requirements are real, and the
chemistry and servability logic are joins. Nothing here wants a document store — which is exactly
why Firestore was ruled out.

The caveat is **server-authoritative state** (CLAUDE.md rule 6). Supabase's default posture is
client-to-database with Row Level Security. That is entirely appropriate for profile reads,
discovery feeds and catalogue reads. It is **not** appropriate for game state: a client that can
write to `session_rounds` can write a round outcome, and RLS cannot express "this transition is
legal given the round's current beat and both players' answers."

| Operation class | Access path | Rationale |
|---|---|---|
| Profile, interests, settings, catalogue reads | Direct, RLS-enforced | Simple ownership rules RLS expresses well |
| Discovery feed | API layer | Eligibility is a computed ceiling intersection, not a row predicate |
| **All game state transitions** | **API layer only. No client write path exists** | Rule 6. The authority must be code, not a policy |
| **Chemistry results** | **API layer only** | The presentation gate (numeric / qualitative / unavailable) is server-decided, per CR-011 |
| **Age assurance and verification state** | **API layer only** | A client-writable `verification_state` is the single worst defect available here |
| Jurisdiction policy | Read-only to clients; writes are ops-only | Policy is configuration, never user-writable |

### Alternatives

| Option | Assessment |
|---|---|
| **A. Supabase Postgres + application API for state changes** | **Recommended.** Keeps the TDD's datastore; closes the authority gap explicitly |
| B. Supabase with RLS only, no API layer | Faster to build and **structurally unable to satisfy rule 6.** Not viable |
| C. Managed Postgres elsewhere (RDS/Cloud SQL) + custom API | More control, loses Auth, Realtime, Storage and PITR as managed services; **more build, no benefit the TDD asked for** |
| D. Firestore or another document store | **Ruled out by the TDD.** Would make the servability join and chemistry relevance queries pathological |

### Cost implications

- Supabase Pro-tier order of magnitude: roughly **US$25/month per project** plus usage, with
  compute add-ons for larger instances. Three environments (§4) multiply the floor; non-production
  environments can run smaller.
- The API layer is **build cost, not licence cost**: realistically **1–2 weeks of the M5 budget**
  for the service skeleton, auth middleware, error contract and deployment path. It is already
  inside the reforecast M5 range.
- Option C would add 1–2 weeks and a monthly bill with nothing gained.

### TDD conflicts

**Yes — one requiring a decision.** The TDD describes Supabase as the backend and PostgreSQL as
the system of record, but **does not mandate an application API layer** for state-changing
operations. Rule 6 requires server authority; the current text permits an implementation that
cannot deliver it. **This needs an explicit TDD mandate.** See §13.2.

---

## 3. Firebase role boundaries

### Recommendation

**Hold the line exactly where the TDD draws it, and make the boundary enforceable rather than
cultural.**

| Firebase service | Permitted | Notes |
|---|---|---|
| **FCM** | **Yes** — the only sanctioned push transport | Timezone-correct quiet hours (M0 C13) are computed server-side; FCM only delivers |
| **Crashlytics** | **Yes** | Crash reports must not carry profile content or prompt text |
| **Analytics** | **Yes**, with constraints | Jurisdiction- and locale-segmented (M0 6.1). **No analytics event is ever a source of truth** |
| **Firestore** | **No. Explicitly not the datastore** | Already a TDD prohibition |
| Firebase Auth | **No** | Supabase Auth is the identity system. Two identity systems is the classic split-brain defect |
| Remote Config | **No** | Jurisdiction policy is database configuration with an audit trail (§10). Remote Config has neither |
| Firebase Storage, Functions, Hosting | **No** | Supabase equivalents are in the TDD |

**Make it enforceable:** the Flutter app depends only on the FCM, Crashlytics and Analytics
packages. Any PR adding another `firebase_*` dependency fails CI on a dependency allowlist. That
is a one-hour CI rule which converts a documented boundary into a mechanical one.

### Alternatives

| Option | Assessment |
|---|---|
| **A. FCM + Crashlytics + Analytics only, CI-enforced** | **Recommended** |
| B. Same boundary, documented but unenforced | The boundary erodes under deadline pressure. Remote Config for a "quick toggle" is the predictable first breach |
| C. Drop Firebase entirely; APNs/FCM direct plus another crash reporter | Removes a vendor but **rebuilds push infrastructure for no benefit** |
| D. Widen Firebase's role | **Contradicts the TDD.** CR required, and would split identity or authority |

### Cost implications

- FCM: free. Crashlytics: free. Analytics: free at this scale.
- CI allowlist rule: negligible.
- Analytics privacy posture — jurisdiction segmentation and consent handling — is **compliance
  work inside M5**, not licence cost. It is the real cost in this item.

### TDD conflicts

**None.** This item confirms and tightens the TDD rather than amending it. The CI allowlist is an
implementation detail, not an architecture change.

---

## 4. Environment strategy

### Recommendation

**Three environments — `dev`, `staging`, `production` — as separate Supabase projects, with one
rule that is not negotiable: production personal data never leaves production.**

| Environment | Purpose | Data | Release states available |
|---|---|---|---|
| `dev` | Active development, migration authoring | Synthetic only | `dev` |
| `staging` | Integration, bilingual QA, compliance matrix testing, closed beta rehearsal | Synthetic plus **anonymised** fixtures. **Never a production clone** | `dev`, `internal`, `closed_beta` |
| `production` | Live | Real | all four, including `public` |

Separate projects rather than separate schemas: shared-instance separation fails exactly once and
the failure is a cross-environment data incident.

**The release-state machinery (`dev`/`internal`/`closed_beta`/`public`) is orthogonal to this.** A
jurisdiction's release state is data *within* an environment, not an environment. Conflating them
would make "promote Ontario to public" a deployment, which is precisely what the jurisdiction-as-
data design exists to avoid.

**Closed beta runs on production** with jurisdictions in the `closed_beta` state — not on staging.
Beta users are real users with real data and real deletion rights (M0 C16).

### Alternatives

| Option | Assessment |
|---|---|
| **A. Three projects: dev / staging / production** | **Recommended.** Clean isolation; matches the ten-gate release model |
| B. Two: dev / production | Cheaper; leaves nowhere to run the per-jurisdiction compliance matrix and bilingual QA that M11 requires. Not viable for a compliance-gated product |
| C. Four, adding per-developer ephemeral environments | Better developer experience; **premature at this team size** and multiplies the cost floor |
| D. Branch-based preview environments | Attractive once there is a team; **revisit at M10**, not now |

### Cost implications

- Three projects at roughly **US$25/month each** plus usage: a floor of about **US$75/month**,
  with production carrying most of the usage cost.
- `dev` may be able to sit on a free tier, but free tiers lack PITR and pause when idle — fine for
  `dev`, **never for `staging`**, which must behave like production.
- The real cost is discipline: anonymised staging fixtures are work that teams skip by cloning
  production. **That shortcut is prohibited here** (M0 C5–C7, C16).

### TDD conflicts

**None.** The TDD defines the four release states; it does not constrain environment topology.
This item adds the explicit statement that **release state and environment are different axes** —
worth recording in the TDD as a clarification, but not a conflict.

---

## 5. Secrets and configuration strategy

### Recommendation

**Three tiers, with the distinction between tier 2 and tier 3 treated as architecturally
significant rather than a matter of convenience.**

| Tier | Content | Where | Change requires |
|---|---|---|---|
| **1 — Secrets** | Service-role keys, age-assurance provider credentials, signing keys, DB passwords | CI/CD secret store plus the platform's function secrets. **Never in the repo, never in the client bundle** | An ops action, audited |
| **2 — Deploy configuration** | Project URLs, anon keys, feature flags, log levels | Environment variables per environment, committed as non-secret templates | A deployment |
| **3 — Jurisdiction and content policy** | Age floors, drinking ages, content ceilings, AV method requirements, release states, retention periods | **Database tables with an audit trail** (§10) | A **data** change, audited, **no deployment** |

**Tier 3 is the architectural point.** Jurisdiction-as-data exists so that a legal change in one
US state is a policy-row edit rather than a release. Putting any of it in tier 2 would quietly
undo that, and it is the most tempting shortcut on this list because tier 2 is easier to write.

**Non-negotiables:** the service-role key never reaches the client; the client holds only the anon
key and relies on RLS plus the API layer; no secret is ever logged, including in error paths; and
secret rotation is designed now rather than discovered during an incident.

### Alternatives

| Option | Assessment |
|---|---|
| **A. Three tiers as above** | **Recommended** |
| B. A dedicated secret manager (Vault, cloud KMS) from day one | Better rotation and audit; **adds a component and a bill before there is traffic to justify it.** Revisit at M10/M11 |
| C. Everything in CI secrets, two tiers | Collapses tier 3 into deployment and **breaks jurisdiction-as-data.** Not viable |
| D. Firebase Remote Config for policy | **Rejected in §3.** No audit trail, wrong authority model |

### Cost implications

- Tiers 1 and 2 use CI and platform features already paid for: **$0 incremental.**
- Tier 3 is schema and tooling work inside M5's budget — it is the jurisdiction policy engine,
  already a named M5 requirement.
- Option B: roughly **US$0–50/month** plus integration time. Deferring is the right call, and the
  deferral should be revisited rather than forgotten.

### TDD conflicts

**None.** This refines the TDD's jurisdiction-as-data model rather than contradicting it.

---

## 6. CI/CD

### Recommendation

**GitHub Actions, with migrations as a first-class deployment step and a hard stop before
production.**

| Stage | Trigger | Actions |
|---|---|---|
| Verify | Every PR | Lint, analyse, unit tests, **Firebase dependency allowlist (§3)**, migration lint, prompt-catalogue validation (workstream §6) |
| Integration | Merge to main | Migrations to `dev`, deploy, integration tests |
| Staging | Tag | Migrations to `staging`, deploy, E2E including the two-user flows and bilingual QA fixtures |
| **Production** | **Manual approval, named approver** | Migrations to `production`, deploy, smoke tests |
| Release-state change | Separate, ops-only | **Not a deployment.** A policy data change with a named approver (ten gates) |

Three things worth fixing now rather than later:

1. **Two-user E2E is a CI requirement, not an afterthought.** M6 and M7 exit gates are literally
   "two-user match E2E passes" and "two-user game E2E passes." Harnessing two concurrent
   authenticated sessions is awkward to retrofit and cheap to design in now.
2. **Bilingual tests from the start.** A French expansion defect found at M11 is a layout rework;
   found in CI it is a string change. The M3 work measured up to +163% on short strings.
3. **The production gate is a human.** This is a compliance-gated product; an auto-deploy to
   production is inconsistent with the ten-gate release model.

### Alternatives

| Option | Assessment |
|---|---|
| **A. GitHub Actions** | **Recommended.** Flutter and Supabase tooling is well supported; included minutes are adequate at this stage |
| B. Codemagic or Bitrise | Better mobile-build ergonomics, especially code signing; **a second vendor and bill.** Reconsider only if iOS signing proves painful |
| C. Self-hosted runners | Cheaper at volume, an operations burden now |
| D. Supabase branching for preview databases | Genuinely useful; **evaluate at M10**, not at M5 |

### Cost implications

- GitHub Actions: free tier is likely adequate initially; **macOS runners for iOS builds are the
  expensive minutes** and consume the allowance roughly ten times faster than Linux. Budget
  **US$0–100/month**, rising as build frequency rises.
- Apple Developer Program **US$99/year**; Google Play **US$25 one-time**. Both are required for
  M11 beta distribution, not for M5 — **and neither is purchased now.**
- Option B: roughly **US$50–100/month.**

### TDD conflicts

**None.** The TDD does not specify a CI provider. The *content* of the pipeline implements TDD
requirements rather than altering them.

---

## 7. Database migration strategy

### Recommendation

**Versioned, forward-only, source-controlled SQL migrations, applied by CI in every environment,
with four rules stated now because each is painful to introduce later.**

| Rule | Reason |
|---|---|
| Forward-only. A mistake is corrected by a new migration, never by editing an applied one | An edited migration means environments diverge silently |
| Every migration is reviewed as code | Schema is the most consequential code in a compliance-gated product |
| **Destructive changes are separated from deploys** — add, backfill, switch, then drop in a later migration | A drop in the same deploy as the code change has no rollback that preserves data |
| **Policy and catalogue data are seeded by migration, not by hand** | Jurisdiction policy must be reproducible across three environments, and an unreproducible policy table is an audit failure |

**Two schema decisions should be made at this gate rather than discovered**, because both are
expensive to change after rows exist:

- **Geospatial representation** — PostGIS `geography` versus a coarsened grid. See §13.5. This
  decision shapes the schema, the indexes and the privacy posture, and it must be made before the
  first migration touching location.
- **Audit and retention columns on personal-data tables** from the first migration — retention
  class, deletion basis, destruction timestamp. Retrofitting retention metadata across a
  populated schema is exactly the kind of work that produces incomplete deletion, and incomplete
  deletion is a C16 compliance failure, not a bug.

### Alternatives

| Option | Assessment |
|---|---|
| **A. Supabase CLI migrations, forward-only, CI-applied** | **Recommended.** Native to the platform, plain SQL, no ORM indirection over policy-critical tables |
| B. An ORM-managed migration tool | Comfortable in application code; **generated migrations obscure exactly the DDL that matters here** (RLS policies, constraints, indexes) |
| C. Hand-applied SQL via the dashboard | How environments diverge. **Prohibited** |
| D. Declarative schema diffing | Attractive; diff tools make poor decisions about destructive changes. Not for this product |

### Cost implications

- **$0** in licence. Tooling is included.
- The expand/contract discipline costs roughly **20–30% more migration work** for schema changes
  on populated tables, and buys the ability to roll back a deploy without losing data.
- Retrofitting retention columns later: **1–2 weeks plus an audit risk.** Doing it at the first
  migration is nearly free.

### TDD conflicts

**None directly** — but see §13.5. The TDD specifies geospatial matching without resolving the
precision-versus-privacy question, and the migration strategy forces that question to the front.

---

## 8. Observability

### Recommendation

**Three separate concerns, deliberately not merged into one pipeline**, because they have
different retention rules, different residency constraints and different authority.

| Concern | Mechanism | Retention | Residency |
|---|---|---|---|
| **Application logs and metrics** | Platform logs plus structured application logging | Short — 7–30 days | **Must stay in the Canadian region** (M0 C17) |
| **Crash reporting** | Crashlytics | Vendor default | Documented as a subprocessor; must carry no profile content or prompt text |
| **Audit log** | **Database tables, in the primary database** | **Long, per the retention policy** | Canadian, with the system of record |

**The third row is the important one.** TDD 12 requires audited state transitions — verification
state changes, release-state promotions, policy edits, deletion executions, consent changes. These
are **records**, not telemetry. An application log stream cannot satisfy them: logs expire, are
not transactional with the change they describe, and are not queryable as evidence. **See §13.6.**

Also required at M5, and genuinely cheap only if built now:

- **Jurisdiction- and locale-segmented metrics** (M0 6.1) — segmentation added later means the
  early data cannot answer the questions it was collected for.
- **The M0 §6.3 conversion guardrails** — verified-and-discoverable rate per signup, age-assurance
  completion rate by jurisdiction and method. The 33-tap onboarding baseline is monitored against
  these at M11, which requires the instrumentation to exist from M5.
- **Latency measurement segmented by user country** — the US-served-from-Canada SLO question
  (TDD B6) is an M11 validation that needs M5 instrumentation.
- **No personal data in logs.** Log user ids, never profile content, prompt text or answers. An
  answer in a log is a privacy incident in a product where answers are intimate.

### Alternatives

| Option | Assessment |
|---|---|
| **A. Platform logs + DB audit tables + Crashlytics** | **Recommended.** No new vendor, no residency question, audit records where they belong |
| B. Add a hosted observability vendor (Datadog, Grafana Cloud, Sentry) | Materially better debugging; **a new subprocessor with a residency question, and personal data in logs becomes a cross-border transfer.** Revisit at M10 with the C17 register in hand |
| C. Self-hosted stack in the Canadian region | Residency fully controlled; **operations burden** |
| D. Audit log into the log stream | **Fails TDD 12.** Not viable |

### Cost implications

- Option A: **$0–25/month** incremental; platform logs are included and audit tables are ordinary
  rows.
- Audit tables grow; the retention policy (§11) bounds them. Budget storage, not a service.
- Option B: **US$0–100/month** at this scale, plus a privacy assessment that is the real cost.
- Instrumenting segmentation at M5: **2–3 days.** Retrofitting it: weeks, plus a gap in the data
  that cannot be backfilled.

### TDD conflicts

**Yes — one.** TDD 12's audit requirements are not satisfiable by application logs, and the TDD
does not currently say where audit records live. **See §13.6.**

---

## 9. Backup and recovery

### Recommendation

**Point-in-time recovery on the primary database, backups resting in the Canadian region, and — the
item that needs a decision rather than a configuration — a documented reconciliation between
backup retention and the deletion and biometric-destruction schedules.**

| Component | Recommendation |
|---|---|
| Database | PITR, retention set to the shortest window that meets the recovery objective |
| Objects (profile photos, assurance artefacts) | Versioned storage with lifecycle rules matched to the retention policy |
| Backup residency | **Canadian region. Verified, not assumed** (§1) |
| Recovery testing | A restore exercised in `staging` during M5 and again at M11. **An untested backup is not a backup** |
| **Deletion reconciliation** | **See §13.7 — this is a conflict, not a setting** |

The conflict in one sentence: **a record destroyed to meet a legal destruction obligation must not
be resurrectable from a backup**, and a 30-day PITR window means for 30 days it is. Biometric data
under BIPA and CUBI carries destruction schedules; Law 25 and PIPEDA carry deletion rights.

The resolution is design, not policy language: **biometric and assurance artefacts should not live
in the primary database's backup set at all.** Store them separately, with their own short
lifecycle, retaining only a non-reversible verification *result* in the main database. Then
destruction is genuinely destruction, and the main backup set holds nothing that must be
destroyed on a schedule.

**That is an architectural decision this gate needs**, because it determines schema and storage
layout in the first M5 migration.

### Alternatives

| Option | Assessment |
|---|---|
| **A. PITR + separated assurance artefact store with its own short lifecycle** | **Recommended.** Resolves the conflict structurally rather than by promise |
| B. PITR with a documented "backups are exempt from deletion" position | Common industry practice and **weak under Law 25 and BIPA.** Needs counsel's view before being relied on |
| C. Short PITR window (e.g. 24h) to bound the exposure | Reduces the window; **weakens recovery** and does not resolve the principle |
| D. Backup redaction pipeline | Technically possible, operationally fragile, and expensive to verify |

### Cost implications

- PITR is **plan-gated** — this is the most likely driver of a higher Supabase tier, and §1 must
  confirm availability in Canada (Central).
- Separate assurance storage: small incremental storage cost, **1–2 days of schema and storage
  work.** Far cheaper than the alternative, which is discovering at M11 that deletion is
  incomplete.
- Recovery testing: **1 day per exercise**, and it is the cheapest insurance on this list.

### TDD conflicts

**Yes — one, and it is the most consequential in this document.** TDD B4 backup requirements and
M0 C3/C16 destruction obligations are in direct tension. **See §13.7.**

---

## 10. Jurisdiction policy configuration

### Recommendation

**Database-resident policy tables with versioning and an audit trail, read through
`JurisdictionResolver`, with a cache that has an explicit invalidation contract.**

| Table group | Content |
|---|---|
| Jurisdiction registry | Country, subdivision, identifiers, release state, gates passed, named approver, date |
| Age and content policy | Age floor, drinking age, content ceiling, **versioned with effective dates** |
| AV method policy | Which assurance methods are required, permitted or prohibited per jurisdiction |
| Retention policy | Retention class, period, legal basis per jurisdiction and data category |
| Audit | Every policy change: before, after, actor, timestamp, reason |

Four properties that must be designed in, not added:

1. **Effective-dated versions, not overwrites.** A law changes on a date. A session played last
   month was played under the policy in force then, and the audit position depends on being able
   to show that.
2. **`JurisdictionResolver` is the only reader.** Scattered policy lookups is how an endpoint ends
   up with a stale ceiling.
3. **Per-pair resolution takes the stricter of the two** —
   `effective level = min(ceiling(A), ceiling(B), mutually accepted)`. This belongs in the
   resolver, with tests, because it is the rule most likely to be reimplemented incorrectly
   somewhere else.
4. **A cache invalidation contract.** Policy must never be stale, and policy must not be read from
   disk on every request. **See §13.8** — the TDD requires both and reconciles neither.

**Seeded by migration** (§7), so all three environments hold reproducible policy.

### Alternatives

| Option | Assessment |
|---|---|
| **A. Versioned DB tables + resolver + explicit cache contract** | **Recommended** |
| B. Policy in application code or config files | Makes a legal change a deployment. **Defeats jurisdiction-as-data** |
| C. A third-party compliance-as-a-service product | Offloads the matrix; **a subprocessor holding the rules that gate the product.** Not at MVP |
| D. DB tables without versioning | Simpler; **cannot answer "what policy applied on that date"** — an audit failure |

### Cost implications

- **$0** licence; this is M5 build work already in scope (M0 7.4, 7.5).
- Realistically **1–1.5 weeks** for tables, resolver, cache contract and tests — the per-pair
  intersection tests are the bulk of it.
- Populating the US state AV matrix depends on counsel's findings (§3.6 of the reforecast). **The
  structure can be built now; the rows arrive later.** That is the architecture working as
  intended.

### TDD conflicts

**Yes — one.** The TDD requires both never-stale policy and cached resolution without specifying
an invalidation contract. **See §13.8.**

---

## 11. Age-assurance provider abstraction

### Recommendation

**Build the abstraction now. Select no provider.** M0 C3 is explicit: biometric evaluation
precedes vendor selection, and it is blocking.

The abstraction must express what the jurisdiction matrix requires, which is more than "verify
this person":

| Capability | Why it belongs in the interface |
|---|---|
| Multiple methods behind one interface — document, biometric estimation, credit-reference, and a **non-biometric** path | **M0 C4 requires a non-biometric method, and it is blocking.** Illinois and Texas make biometric-only unviable |
| Method availability driven by jurisdiction policy (§10) | Which methods are permitted is per-jurisdiction data |
| **Result without artefact retention** | The system of record keeps a verification *result* and an audit record. Raw biometric templates and document images are held by the provider or in the separated short-lifecycle store (§9), never in the primary database |
| Explicit biometric consent capture, separately recorded | BIPA and CUBI require notice and consent; Law 25 requires express consent for biometrics |
| Destruction confirmation as a first-class operation | A destruction schedule that cannot be confirmed cannot be evidenced |
| Provider-agnostic failure and retry semantics | A provider change must not change user-visible flow |
| **Zero-provider operation in `dev` and `staging`** | A stub provider so engineering is never blocked on procurement — and so M5 can complete without a vendor |

**Progressive onboarding (D-UX-02, CR-009) interacts here:** an unverified user exists, has a
profile, and is excluded from Discover, Like, Match, Game Now, stranger play, chat and calls. That
exclusion is enforced **at the endpoint level** on `users.verification_state` (FDD B1, TDD B13) —
not in the UI. The abstraction must therefore make verification state cheap to read on every
request, which argues for it living on the user record rather than being derived from provider
calls.

### Alternatives

| Option | Assessment |
|---|---|
| **A. Abstraction now, stub provider, selection after the biometric opinion** | **Recommended, and required by C3** |
| B. Select a provider now and integrate directly | **Violates C3.** Also risks selecting a biometric-only provider that Illinois and Texas make unusable |
| C. Abstraction plus an early non-biometric provider for one method | Tempting, and still a vendor commitment. Not before this gate is reviewed |
| D. Defer the abstraction to M11 | Verification state threads through identity, discovery and matching. Retrofitting it is a rework of M5 and M6 |

### Cost implications

- Abstraction plus stub: **3–5 days** inside M5.
- Provider cost, for sizing only and **not a selection**: identity verification typically prices
  **per successful verification**, commonly in the **US$0.50–3.00** range depending on method, with
  document-plus-liveness at the upper end and database or credit-reference checks lower. **At one
  verification per signup this is a direct per-user acquisition cost** and belongs in the unit
  economics, not just the infrastructure budget.
- The **biometric opinion is on the critical path to M5 exit** (reforecast §3.6). Counsel at 4–8
  weeks elapsed is the binding constraint, which is why engagement should start within two weeks.

### TDD conflicts

**None.** The TDD anticipates provider abstraction. This item makes the non-biometric path and
destruction confirmation explicit interface requirements rather than implied ones.

---

## 12. Security and threat-model baseline

### Recommendation

**A written threat model at M5, covering the threats specific to this product rather than a
generic checklist.** Five are specific enough to drive design decisions now:

| # | Threat | Why it is specific to this product | Control |
|---|---|---|---|
| 1 | **Client forges game state** — a win, an opponent's answer, a chemistry result | The product's core value is a mutual, evidence-based result. A forgeable result is worthless | Server authority, API layer only, no client write path to session state (§2 / §13.2) |
| 2 | **Escalation answer leaked by timing** | M4 established that the escalation beat has no pending state **because a visible wait leaks the private answer through its own duration.** The same leak exists in the API: response timing, payload size, or any per-decline difference discloses it | Constant-shape responses for escalation; no field, status or latency difference between "declined", "not yet answered" and "never offered". **This must be tested, not asserted** |
| 3 | **Location inference from discovery results** | Distance-based discovery leaks position through repeated queries, regardless of displayed precision | Coarsened or bucketed distance, server-side; rate limiting. **Ties directly to §13.5** |
| 4 | **Unverified user reaching gated surfaces** | Progressive onboarding means unverified accounts legitimately exist. The UI hiding a surface is not enforcement | Endpoint-level checks on `verification_state`; **negative tests for every gated endpoint** |
| 5 | **Intimate content in logs, backups, crash reports or analytics** | Answers, prompts and chat content are intimate by design. Each of the four is a different exfiltration path | No personal data in logs (§8); assurance artefacts out of the main backup set (§9); Crashlytics carries no content; analytics carries no answer payloads |

Plus the baseline that is table stakes: RLS on every table with personal data and no table without
a policy; rate limiting on auth, discovery and assurance endpoints; TLS everywhere; no secret in
any client bundle; dependency scanning in CI; a documented incident response path including
breach-notification obligations under Law 25, PIPEDA and the US state regimes.

**Threats 1, 2 and 3 are architectural** — they are decided at this gate and are expensive to
retrofit. Threats 4 and 5 are disciplines that CI can enforce.

### Alternatives

| Option | Assessment |
|---|---|
| **A. Written product-specific threat model at M5, reviewed at M11** | **Recommended** |
| B. Generic checklist only (OWASP MASVS) | Useful and would not have surfaced threats 1, 2 or 3 — the three that matter most here |
| C. External penetration test at M5 | Valuable at **M11**, against a working system. At M5 there is nothing to test |
| D. Defer the threat model to M11 | Threats 1–3 shape M5 and M6 design. Deferring means rework |

### Cost implications

- Written threat model: **3–4 days** inside M5.
- Timing-leak tests for threat 2: **1–2 days**, and they are the only way that control is real.
- External penetration test at M11: order of **US$5,000–20,000** depending on scope. **Budget it
  for M11; it is not an M5 cost and no vendor is approached now.**
- Dependency scanning: included with GitHub.

### TDD conflicts

**None**, though threat 2 implies an API-contract requirement — constant-shape escalation
responses — that the TDD does not currently state. Worth recording as a clarification; it is a
consequence of the already-approved M4 escalation privacy model rather than a new decision.

---

## 13. Conflicts with the approved TDD

Six. **Four require a decision before implementation; two are clarifications.** Nothing below has
been changed in the TDD — a conflict is raised, not resolved, by this document.

### 13.1 Summary

| # | Conflict | TDD ref | Severity | Decide at this gate? |
|---|---|---|---|---|
| 13.2 | Server authority requires an API layer the TDD does not mandate | TDD 8, rule 6 | **High** | **Yes** |
| 13.3 | Canadian residency vs US latency SLOs | TDD 6, B6, §16 | **High** | **Yes** — or accept a known risk |
| 13.4 | Realtime as transport vs server-authoritative canonical state | TDD 8 | Medium | **Yes** |
| 13.5 | PostGIS precision vs location-inference privacy | TDD 6 | **High** | **Yes** — it shapes the first migration |
| 13.6 | Audit log durability is not satisfiable by log streams | TDD 12 | Medium | Clarification |
| 13.7 | **Backup retention vs biometric destruction and deletion rights** | TDD B4, M0 C3/C16 | **High** | **Yes** |
| 13.8 | Policy caching vs never-stale policy | TDD 7 | Medium | Clarification |

### 13.2 Server authority requires an API layer

**Conflict.** The TDD names Supabase as the backend and PostgreSQL as the system of record but
does not mandate an application API layer for state-changing operations. The natural Supabase
pattern is client-to-database under RLS. CLAUDE.md rule 6 and the M4 game model require
server-authoritative state, and **RLS cannot express a legal state transition** — it can say who
may write a row, not whether this beat may follow that beat given both players' answers.

**Recommendation.** Amend the TDD to mandate: *all game-session, matching, chemistry and
verification-state transitions occur through the application API layer; no client write path to
these tables exists.* Direct RLS access remains correct for profile, settings and catalogue reads.

**Cost.** 1–2 weeks of M5, already inside the reforecast range. **If not decided now**, the first
implementer will take the direct-write path because it is the platform default, and unwinding it
later is an M7 rework.

### 13.3 Canadian residency versus US latency SLOs

**Conflict.** D-b and CR-004 require a Canadian primary region. TDD §16 sets latency SLOs, and
TDD B6 already flags latency validation for US users served from Canada as an M11 item. For a
real-time two-player game, a user in Texas or California served from Canada (Central) carries real
additional round-trip latency, and the product is nationwide from launch.

**Why it cannot simply be deferred to M11.** The mitigations are architectural. Deciding at M11
that a US read replica or regional function deployment is needed means revisiting the data model
and the privacy documentation at the worst possible moment.

**Alternatives.**

| Option | Assessment |
|---|---|
| **A. Canadian primary, measure in M5, mitigate without replicating personal data** — regional edge functions for read paths, aggressive client prediction for non-authoritative UI, optimistic local feedback with server confirmation | **Recommended.** M4 already designed the timing to tolerate this: the reveal is a deliberate beat, not a race, and both answers arrive together by design |
| B. Canadian primary with a US read replica | Best latency; **replicates personal data across the border**, which weakens the Law 25/PIPEDA position the primary region was chosen to strengthen. **A CR, not an optimisation** |
| C. US primary | Contradicts D-b. CR required |
| D. Accept the latency and adjust the SLOs for US users | Honest and simple; **changes an approved SLO, so it is a CR** |

**Recommendation in one line: option A, with latency measured per user country from M5 (§8), and a
CR raised at M11 only if the measurements fail the SLO.** The relevant point is that the M4 game
design is unusually tolerant of latency — no beat in any of the five renderers rewards being
faster than the other player.

### 13.4 Realtime as transport, authority in the API layer

**Conflict.** The TDD names Supabase Realtime for live game sessions. Realtime's common pattern —
clients subscribe to table changes and write their own — would make the database a message bus and
each client a partial author of session state. That contradicts server authority (§13.2).

**Recommendation.** Record explicitly in the TDD: **Realtime is a transport for
server-authored state changes only.** The API layer writes; clients subscribe and read. A client
never writes a row another client is subscribed to as game state.

**Cost.** None if decided now. If not, it produces exactly the forgeable-state defect in §12
threat 1 and a rework in M7.

### 13.5 PostGIS precision versus location-inference privacy

> **MODIFIED AT THE GATE, 2026-10-15.** "Precise storage, coarse serving" was **not** adopted as
> the default rule. Data minimization is applied first, with precision and retention determined
> **independently per purpose**, and a threat model for stalking, account compromise, insider
> access and repeated-distance trilateration completed before the first location migration.
> **Outcome: no MVP purpose justifies a persistent exact user coordinate, and there is no location
> history table.** See `M5-Location-Data-Minimization.md`, FDD E2 / TDD E4. The analysis below is
> retained as the record of what was proposed and why it was insufficient — it closed the
> client-side leak and left the other three threats untouched.

**Conflict.** TDD 6 specifies geospatial matching. §12 threat 3 is that distance-based discovery
leaks position through repeated queries even when displayed precision is coarse — a well-understood
trilateration problem in dating products specifically. The TDD does not resolve the precision
question, and the choice determines schema, index types and query shape.

**Why it must be decided now.** It is in the first migration that touches location. Changing
representation after rows exist is a data migration plus an index rebuild plus a rework of every
discovery query.

**Alternatives.**

| Option | Assessment |
|---|---|
| **A. Store precise `geography`; serve only coarsened, bucketed distances; rate-limit discovery** | **Recommended.** Keeps matching quality; the leak is closed at the serving boundary where it actually occurs |
| B. Store coarsened location only | Strongest privacy; **degrades matching quality permanently and irreversibly** — the precision cannot be recovered |
| C. Precise storage, precise distances served | Best experience, **and the trilateration exposure is real.** Not acceptable for this product |
| D. Geohash grid cells only | Simple and privacy-friendly; awkward for "within N km" and poor at cell boundaries |

**Option A requires that coarsening be server-side and non-bypassable**, which again depends on
§13.2. A client computing its own distance from precise coordinates has already received them.

### 13.6 Audit log durability

**Conflict.** TDD 12 requires audited state transitions. Application log streams expire, are not
transactional with the change they record, and are not queryable as evidence. The TDD does not say
where audit records live.

**Recommendation.** Clarify the TDD: **audit records are rows in the primary database, written in
the same transaction as the change they describe**, retained per the retention policy and
excluded from short log retention. Append-only, with no application update or delete path.

**Cost.** Schema plus write-path work inside §10's estimate. Storage grows and is bounded by the
retention policy.

### 13.7 Backup retention versus destruction obligations

**The most consequential conflict in this document.**

TDD B4 requires backups and point-in-time recovery. M0 C3 carries biometric destruction schedules
under BIPA and CUBI; M0 C16 requires a multi-regime retention and deletion policy honouring Law 25
and PIPEDA deletion rights and US state rights. **A 30-day PITR window means that for 30 days
after destruction, the destroyed record is recoverable.** Whether that constitutes failure to
destroy is a legal question, and the common industry answer — that backups are exempt — is weaker
under Law 25 and BIPA than under many other regimes.

**Recommendation — resolve it structurally, not with policy language.** Keep biometric templates,
document images and other assurance artefacts **out of the primary database and out of its backup
set.** Hold them in a separate store with its own short lifecycle, and keep only a non-reversible
verification *result* plus an audit record in the primary database. Then:

- Destruction of an artefact is genuine destruction, confirmable, and not undone by a restore.
- The primary backup set holds nothing subject to a destruction schedule.
- Deletion rights over profile data remain a PITR question, but profile data is not under a
  statutory destruction *schedule* in the way biometric data is — a materially smaller exposure.

**Alternatives.**

| Option | Assessment |
|---|---|
| **A. Separate assurance artefact store, short lifecycle, result-only in the primary DB** | **Recommended.** Removes the hardest category from the conflict entirely |
| B. Document a backup-exemption position | Industry-standard and the weakest option here. **Requires counsel's view before being relied upon** |
| C. Very short PITR window | Bounds exposure, weakens recovery, does not resolve the principle |
| D. Backup redaction | Fragile and expensive to verify |

**This decision must be made at this gate** because it determines the schema and storage layout of
the first M5 migration, and because retrofitting it means migrating exactly the data category that
is most sensitive to being moved. **Counsel's biometric opinion (C3) should inform it**, which is a
further reason to engage counsel within two weeks.

### 13.8 Policy caching versus never-stale policy

**Conflict.** TDD 7 requires jurisdiction policy to be authoritative and current, and policy is
read on effectively every request. Caching is necessary for latency; a stale cache means a user
served under the wrong age floor or content ceiling — a compliance failure, not a performance
blemish.

**Recommendation.** Clarify the TDD with an explicit invalidation contract: policy reads are
cached with a **short bounded TTL**; every policy write **bumps a version token** that invalidates
the cache; `JurisdictionResolver` carries the version it resolved against, and that version is
**recorded on any decision derived from it** — session level, discovery eligibility, release-state
check. That last part is what makes an audit answerable: not "what is the policy" but "what policy
did this decision use."

**Cost.** Inside §10's 1–1.5 week estimate. Retrofitting the version token onto decision records
later means the early decisions cannot be explained.

---

## 14. Cost summary

**Nothing is purchased. All figures are published list prices or sized estimates for budgeting.**

| Item | Recurring | One-time / build |
|---|---|---|
| Supabase, three projects | **~US$75/month** floor, plus usage | — |
| **PITR — VERIFIED: a paid add-on, not a plan inclusion** | **~US$100 (7d) / $200 (14d) / $400 (28d) per month**, plus a required >=Small compute add-on. Production only (D-M5-11) | — |
| Firebase (FCM, Crashlytics, Analytics) | $0 at this scale | — |
| GitHub Actions | $0–100/month (macOS runners dominate) | — |
| Observability (option A) | $0–25/month | — |
| Secret management (deferred option B) | $0 now | — |
| Apple Developer Program | US$99/year — **M11, not now** | — |
| Google Play | — | US$25 — **M11, not now** |
| Age-assurance provider | **~US$0.50–3.00 per verification** — a per-user acquisition cost, **no provider selected** | — |
| External counsel | — | **Not quoted. Engage within 2 weeks** (reforecast §3.6) |
| Penetration test | — | US$5,000–20,000 — **M11 budget** |
| **M5 build effort** | — | API layer 1–2 wk · policy engine 1–1.5 wk · assurance abstraction 3–5 d · threat model 3–4 d · CI/CD and migrations ~1 wk |

**CORRECTED AFTER VERIFICATION: the realistic production-inclusive floor is ~US$250–400/month**,
not "well under US$250/month" as first estimated, because PITR is a priced add-on rather than a
plan inclusion. **7-day PITR is both the cheapest option and the most defensible one**, since the
window also bounds how long deleted personal data stays recoverable (D-M5-03).

The remaining figure that can move materially is per-verification age-assurance pricing, which is a
unit-economics question rather than an infrastructure one and should be modelled against the M0
§6.3 conversion guardrails.

---

## 15. What is recommended, in one table

| # | Item | Recommendation | Needs a decision now? |
|---|---|---|---|
| 1 | Canadian region | Supabase Canada (Central), **verify eight capabilities first** | **Yes — do this first** |
| 2 | Postgres/Supabase feasibility | Feasible, **plus a mandated API layer** | **Yes** (§13.2) |
| 3 | Firebase boundary | FCM + Crashlytics + Analytics only, CI-enforced | No — confirms the TDD |
| 4 | Environments | Three projects; release state is data, not an environment | No |
| 5 | Secrets/config | Three tiers; **policy is tier 3, in the database** | No |
| 6 | CI/CD | GitHub Actions; two-user and bilingual tests from the start; human gate to production | No |
| 7 | Migrations | Forward-only SQL, expand/contract, **retention columns from migration one** | **Yes** — with §13.5 |
| 8 | Observability | Platform logs + **DB audit tables** + Crashlytics; segmented metrics from M5 | Clarification (§13.6) |
| 9 | Backup/recovery | PITR + **separated assurance artefact store** | **Yes** (§13.7) |
| 10 | Jurisdiction policy | Versioned DB tables + resolver + **version-token invalidation** | Clarification (§13.8) |
| 11 | Age assurance | **Abstraction now, stub provider, no vendor** — C3 blocking | No — C3 already decides it |
| 12 | Security baseline | Product-specific threat model; threats 1–3 are architectural | No |

**Four decisions are genuinely blocking implementation:** the API-layer mandate (§13.2), the
latency/residency approach (§13.3), the geospatial representation (§13.5) and the backup/
destruction separation (§13.7). The other eight items can proceed on the recommendations above
once this gate is reviewed.

---

## 16. Status

**M5 is ACTIVE and STOPPED AT THIS GATE**, as instructed.

- **No production infrastructure has been provisioned.** No project, database, bucket, runner or
  secret store exists.
- **No production vendor has been committed.** No plan selected, no account upgraded, nothing
  purchased, no contract signed, and neither counsel nor the translation provider approached.
- **No application code, no Flutter scaffolding, no migration** has been written.
- Six TDD conflicts are **raised, not resolved.** Any TDD amendment arising from them is a change
  request requiring approval, per CLAUDE.md rule 2.

Implementation proceeds only after this gate is reviewed.
