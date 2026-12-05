# M5 — Final Proposed Architecture

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | For approval — **the architecture implementation will follow** | 2026-10-15 | Product owner / Engineering |

The architecture as it stands **after** resolving the six TDD conflicts (Amendment E) and
completing the Canadian-region verification. This is the document an implementer builds from.

> Nothing here is provisioned. **No production infrastructure, no paid plan, no vendor.**

---

## 1. Shape

```
                      iOS / Android - one Flutter codebase
                                     |
            +------------------------+------------------------+
            |                        |                        |
      direct reads             domain layer              realtime
      (RLS, read-only)      (authenticated, the         (subscribe only)
      profile, settings,     ONLY writer of                   |
      interests, catalogue   authoritative state)             |
            |                        |                        |
            +------------------------+------------------------+
                                     |
                       PostgreSQL - Canada (Central)
                       system of record, RLS on every
                       personal-data table
                                     |
      +--------------+---------------+---------------+--------------+
      |              |               |               |              |
  policy tables  audit ledger   game / session   catalogue    coarsened
  (effective-     (append-only,   state           (sources +   location
   dated,          transactional)                  renderings)  (cell only)
   versioned)
                                     |
                  +------------------+------------------+
                  |                                     |
        assurance artefacts                    FCM / Crashlytics
        OUTSIDE this database                  / Analytics only
        and its backup set                     (no Firestore, no
        (provider-held preferred)               Firebase Auth,
                                                no Remote Config)
```

**One Flutter codebase, one backend, one primary region.** No per-country deployment.

---

## 2. The five rules that define this architecture

Everything else follows from these. Each traces to an approved decision.

| # | Rule | Source |
|---|---|---|
| 1 | **The domain layer is the only writer of authoritative state.** RLS is defence in depth and never the sole control over an authoritative mutation | FDD E1 / TDD E1 |
| 2 | **Realtime is a transport for server-authored changes.** No client writes a row another client consumes as game state | TDD E2 |
| 3 | **Minimum precision, minimum retention, per purpose.** No persistent exact user coordinate; no location history | FDD E2 / TDD E4 |
| 4 | **Audited events are durable records, transactional with the change.** Operational logs are not the ledger | FDD E3 / TDD E5 |
| 5 | **Every policy-derived decision names its policy version.** Nothing decided from unprovable policy | FDD E4 / TDD E6 |

A design that violates any of the five is wrong even where it is convenient, and all five are
cheap now and expensive to retrofit.

---

## 3. Access paths

| Operation class | Path | Why |
|---|---|---|
| Profile, settings, interests, catalogue reads | Direct client read under RLS | Ownership predicates RLS expresses correctly |
| Discovery results | **Domain layer** | Eligibility is a computed ceiling intersection, and distance banding must be server-side |
| Game session, round, answer, reveal | **Domain layer only; no client write path** | Transition legality is not a row predicate |
| Chemistry results | **Domain layer only** | The server decides numeric / qualitative / unavailable |
| Verification state, consent, entitlement | **Domain layer only** | A client-writable `verification_state` is the worst defect available |
| Jurisdiction policy | Read-only to clients; ops-only writes, audited | Policy is configuration, never user-writable |
| Live session updates | Realtime subscribe; **writes go through the domain layer** | Rule 2 |

The service-role key never leaves the server. Clients hold the anonymous key only.

---

## 4. Data, by sensitivity

| Store | Contents | Residency | Backup |
|---|---|---|---|
| **Primary PostgreSQL**, `ca-central-1` | Identity, profile, interests, pairings, sessions, rounds, answers, catalogue, policy, audit, **coarsened location**, verification **results** | In region, verified | PITR, window per D-M5-03 (**7 days recommended**) |
| **Assurance artefact store** | Biometric templates, document images, liveness captures | **Provider-held preferred** (D-M5-14); fallback is a dedicated store with an independent lifecycle | **Excluded from the primary backup set by design** |
| Object storage | Profile media | In region | Versioned, lifecycle matched to retention |
| Operational logs | Diagnostics, **no personal data** | **Outside the region** — platform behaviour, C17 register entry | Short retention |
| Crash reports | Stack traces, **no profile content or prompt text** | Vendor, documented subprocessor | Vendor default |

**The second row is the one that resolves §13.7.** Because artefacts never enter the primary
database, destruction is genuine and cannot be undone by a restore. The primary backup set holds
nothing under a statutory destruction *schedule*.

**The fourth row is why "no personal data in logs" is a hard rule** rather than hygiene: these logs
leave Canada.

---

## 5. Location, concretely

| Purpose | Stored | Retention |
|---|---|---|
| Jurisdiction | Identifier only, **no coordinate** | Current value + audited history |
| Discovery / distance | Coarsened cell (**3 km recommended**), **banded** distance served | Current value only |
| Game Now | Same cell as discovery | Ephemeral, session lifetime |
| Venue search | Transient query point, **user-chosen area preferred** | Not persisted to the user record |
| Safety / fraud | Only what an open case requires | Case lifetime, then destroyed |

**No persistent exact user coordinate exists anywhere in the schema, and there is no location
history table.** Distance bands are computed from the cell, not from a precise distance — otherwise
the band boundary leaks precision to anyone willing to search it.

---

## 6. Platform configuration that follows from verification

| Setting | Value | Reason |
|---|---|---|
| Region | `ca-central-1` | D-b |
| PITR | **Enabled on production only**, shortest viable window | D-M5-03, D-M5-11. Add-on at ~US$100/month for 7 days, plus ≥Small compute |
| Functions | **Pinned to `ca-central-1`** wherever personal data is touched | **Default is global execution** — the unsafe option is the default |
| Read replicas | **None** | They serve read-only REST only, not auth/storage/realtime, so they cannot help interactive play — and a US replica would export personal data for nearly no benefit |
| Personal media delivery | Signed, **non-cached** | D-M5-05 |
| Logging | **No personal data**, enforced in review and CI | Logs leave the region |
| Environments | Three projects: `dev`, `staging`, `production`; **anonymised fixtures only in staging** | D-M5-11, D-M5-16 |
| Firebase | FCM, Crashlytics, Analytics **only**, CI dependency allowlist | TDD boundary; no Firestore, no Firebase Auth, no Remote Config |

---

## 7. What M5 builds, in dependency order

| # | Component | Blocked on |
|---|---|---|
| 1 | Repository, CI verify stage, Firebase allowlist, migration tooling | — |
| 2 | Domain-layer skeleton: auth middleware, error contract, deployment path | — |
| 3 | **Jurisdiction policy** tables (effective-dated, versioned), resolver, per-pair stricter-of-two intersection, version stamping, cache invalidation contract | Policy **rows** await counsel; structure does not |
| 4 | **Audit ledger** tables, transactional write path, append-only enforcement | — |
| 5 | Identity, profile, interests; `users.verification_state`; **endpoint-level** unverified enforcement; policy-driven abandoned-account deletion job | — |
| 6 | Age-assurance **abstraction** with a stub provider and a mandatory non-biometric path | D-M5-14 for schema; **no vendor** (C3) |
| 7 | Three immutable conversation scopes; `date_plan_options` + votes + `selected_option_id` | — |
| 8 | **First location migration** | **D-M5-07, D-M5-08** |
| 9 | Release-state machinery and the jurisdiction release register | — |
| 10 | Backup, PITR, recovery test in `staging` | D-M5-03 |
| 11 | Observability: segmented metrics, M0 §6.3 conversion guardrails, latency by user country | — |
| 12 | Written threat model; timing-leak tests for the escalation beat | — |

Items 1–5, 7, 9, 11 and 12 are unblocked by anything except the environment authorisation.

---

## 8. M5 exit criteria

| # | Criterion |
|---|---|
| 1 | Integration environment stable; two-user authenticated fixtures running in CI |
| 2 | Domain layer is demonstrably the only write path to authoritative tables — **verified by a negative test per table**, not by inspection |
| 3 | Jurisdiction resolver passes per-pair stricter-of-two tests; every decision record carries its policy version |
| 4 | Audit ledger append-only and transactional; an induced audit-write failure aborts the state change |
| 5 | Unverified accounts are inert and invisible — **negative test on every gated endpoint** |
| 6 | Age-assurance abstraction operating on the stub, with a non-biometric path |
| 7 | No persistent exact user coordinate and no location history in the schema |
| 8 | Recovery exercised from backup in a non-production environment |
| 9 | **Counsel's biometric opinion received (C3)** and the retention/deletion policy (C16) populated |
| 10 | C17 register complete, including log residency and the subprocessor list |
| 11 | Written threat model; escalation timing-leak test passing |
| 12 | Still no production vendor committed unless separately approved |

**Criterion 9 is the one most likely to be the long pole**, which is why counsel should be engaged
within two weeks.

---

## 9. Known risks carried into implementation

| # | Risk | Severity | Posture |
|---|---|---|---|
| 1 | **US latency against the SLOs** | Medium–high | Measured from M5, segmented by country. Replication is **not** the remedy; if the SLO fails, it is a CR |
| 2 | Counsel's biometric opinion arriving late | **High** | Blocks vendor selection and M5 exit. Engage within two weeks |
| 3 | Realtime capacity unknown (V-2) | Medium | Written vendor question outstanding; sizing before beta |
| 4 | Domain-layer discipline eroding under deadline | Medium | Negative tests per table (exit criterion 2) make erosion fail CI rather than ship |
| 5 | Personal data reaching logs | Medium | Now also an international transfer. Review and CI controls |
| 6 | Cell size too coarse for sparse rural areas | Low–medium | A quality complaint, not a safety one. Revisit with M6 data rather than pre-emptively loosening a safety parameter |

---

## 10. Status

**The architecture is resolved.** Implementation readiness, the eleven open D-M5 decisions and the
environment-authorisation question are in `M5-Gate-Resolution.md` §7.
