# M11-E — Beta environment and production integrations: scope and dependency check (2026-11-20)

**Status:** SCOPE CHECK ONLY — returned for approval. **Nothing is provisioned, no production credential exists or is
created, no external production integration is activated, and no real person's data may be collected.** CR-049 is a
**DRAFT — not approved, not activated**; rule 3 (DEV only) stays in force. M11 is OPEN; a real-user beta is
unauthorized. M11-B and M11-C engineering are complete; their legal decisions are with the product owner's counsel
outreach (`M11-Counsel-Handoff.md` — **not sent**).

**What M11-E must deliver** (`M11-Scope-Check.md` §3, row E): the beta-environment CR (CR-049) and its nine
preconditions; the Supabase DPA (C17); **operator SSO and admin hosting**; the production **keyless FCM sender** and
Google/FCM terms; the **LiveKit** tier, Canadian media pinning and its ten contractual questions; the **Google Places**
production project, keyless gateway and terms; a trusted-contact delivery provider **or** keeping it fail-closed for the
beta; the **CR-046** chat-delivery decision; the scheduled analytics rollup; a named on-call **safety lead** and
**legal contact**.

## 1. CR-049's nine preconditions — measured

| # | Precondition | State today | Gap |
|---|---|---|---|
| P1 | CR-047 enforcement live and hosted-proven **in the beta environment** | Built and hosted-proven on **DEV** (M11-A) | No beta environment exists to prove it in |
| P2 | C16 retention periods for every category | **0 of 28** (M11-B) | Counsel (R-1…R-28) |
| P3 | Privacy assessment incl. the Québec Law 25 PIA | Not started | Privacy leadership (Q-1) |
| P4 | L1 sufficiency per beta jurisdiction (ON, then QC) | Not started | Counsel (rule 70) |
| P5 | Privacy notice, terms, working data-rights flows | **No notice or terms exist**; deletion and export flows are **built and disabled** (M11-B) | Counsel; activation decisions |
| P6 | Supabase DPA; C17 current for every beta subprocessor | DPA **outstanding** (open M5 criterion); C17 X1–X17 current for DEV | Counsel (P-4) |
| P7 | **fr-CA human review** of every string a QC participant sees | fr-CA complete by **product-owner editorial approval** — not independent linguistic certification | **Decision: does the product owner's editorial approval satisfy P7?** |
| P8 | Named, staffed on-call Safety Lead and support coverage | Roles **unassigned** | Product owner |
| P9 | Operator SSO / separate IdP and its production hosting | Operators sign in on the Supabase issuer (configurable: `TWINNIN_OPERATOR_ISSUER`); admin served on loopback for DEV only | IdP choice and hosting — not built |

## 2. Production integrations — measured

| Integration | DEV today | For a beta | Blocking decisions |
|---|---|---|---|
| **Supabase (data, residency)** | Project in `ca-central-1`; functions pinned and guarded (placement not guaranteed — CR-053, refused out of region); platform logs carry no personal data (rule 50; X1 EU) | A **separate** `twinnin-beta` project (CR-049 §3.1); **7-day PITR verified** before the first participant (§3.6, a priced add-on) | DPA (P6); PITR cost; CR-053 (b) answer |
| **Production credentials** | **None exist** (rule 3). Guards: the app refuses production config (`assertNotProduction`); LiveKit refuses its dev key pair in production; the CR-044 release-build guard is direction-approved, implementation at its release-readiness gate | Separate secrets and service identities; no person holds the service key | CR-049 approval |
| **FCM (push)** | Real delivery proven on DEV via local keyless impersonation; **production keyless sender (Cloud Run, Montréal) not deployed** | Deploy the keyless sender; Google/FCM terms (X5) | Terms; hosting approval |
| **LiveKit (calls)** | **Self-hosted DEV server only; no account; no Scale tier**; E2EE, no recording | A LiveKit tier with **Canadian media pinning**; metadata residency is US/EU only — never claimed Canadian (X11) | The **ten contractual questions** (open, no written answers); tier and cost |
| **Google Places (venues)** | DEV key, area-scoped search, minimal fields | A **separate production project and a keyless three-operation gateway** (M9-B §3a) — **not built**; photo fetch exposes device IP (X12b) | Google data-processing terms; X12b decision |
| **Operator SSO / admin hosting** | Supabase-issuer operators; loopback admin | A separate IdP with MFA; hosted admin on its own origin | IdP choice (P9) — no vendor selected |
| **Trusted-contact delivery** | **Fails closed**; Twilio / SendGrid candidates only (X15, X16) | A provider with terms **or** keep it fail-closed for the beta | Provider decision |
| **Crashlytics / Analytics** | Not wired (X6, X7) | Optional for a beta | Whether to wire at all |
| **CR-046** chat delivery | Open decision | — | Product owner |
| **Analytics rollup** | Manual on DEV | Scheduled job | Schedule approval |
| **Operational readiness** | M10-D support runbooks exist; per-jurisdiction kill switch exists (release state → `internal` hides every account) | Incident runbook naming the Privacy Officer (CR-049 §3.5); on-call rota | Named roles (P8) |

## 3. Engineering that can proceed now (nothing provisioned, nothing activated)

| # | Work | Why it is safe now |
|---|---|---|
| E-1 | **Beta environment as a reviewed specification** — project settings, function pinning, secret inventory, service identities, admin origin — written down, **not created** | A document and a checklist |
| E-2 | **Release guards finished and tested on DEV** — CR-044 (a release build can never fall back to fixtures), no review-token path or dev fixture in a non-DEV build, every dev credential refused outside DEV | Refuses things; enables nothing |
| E-3 | **Kill-switch drill on DEV** — moving a jurisdiction to `internal` hides its accounts from everyone; restoring it brings them back | Synthetic DEV only |
| E-4 | **PITR restore runbook** — how the 7-day window is verified before the first participant | A procedure; no purchase |
| E-5 | **Incident runbook draft** (facts and steps; the Privacy Officer decides notification; counsel states the law) | Draft for owners |
| E-6 | **Integration readiness matrix** — per provider: contract status, residency, keyless identity design, cost, rollback | Facts for decisions; no vendor selected |
| E-7 | **Operator SSO options assessment** — requirements (MFA, separate issuer, deactivation, audit) and candidate shapes, **no selection** | No vendor engaged |

## 4. Decisions only owners can make (none is engineering's)

1. **CR-049 approval** — only once P1–P9 have named owners and dated evidence (its own §5).
2. **P7** — does product-owner editorial approval of fr-CA satisfy "fr-CA human review"?
3. LiveKit tier and the ten written answers; Google Places production terms and X12b; FCM terms and sender hosting.
4. Operator IdP; admin hosting.
5. Trusted-contact delivery: a provider, or fail-closed for the beta.
6. PITR and environment cost; CR-046; the analytics schedule.
7. Named on-call Safety Lead, legal contact and support coverage (P8).

## 5. Proposed order

E-2 and E-3 first (they prove refusals on DEV), then E-1, E-4, E-5 (specifications and runbooks for owners), then E-6 and
E-7 (decision inputs). **Provisioning the beta environment and activating any production integration are not in this
scope** — each needs CR-049's approval and its own recorded decision.

## 6. Decisions needed now (to start)

1. Approve this scope and order?
2. P7: does your editorial approval of fr-CA count as the "human review" CR-049 requires, or must an independent
   reviewer sign off for Québec participants?
3. Start E-2 and E-3 (DEV-only guards and the kill-switch drill) now?

## 7. Not authorized, and not started

No beta environment, no production project, no production credential, no external production integration, no real
participant, no vendor engagement · M11-G (closed beta) not started.
