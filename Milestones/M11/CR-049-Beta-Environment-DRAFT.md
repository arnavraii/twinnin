# CR-049 — A closed-beta environment (DRAFT — NOT APPROVED, NOT ACTIVATED)

**Status: DRAFT for review (2026-11-18).** Drafting was authorized (M11 scope, decision 2).
**This document authorizes nothing.** No environment is created, no key is issued, and **no
real-user data may be collected** until this CR is approved **and** its preconditions (§2) pass.
Rule 3 stays in force until then.

## 1. Problem

Rule 3 permits only the DEV project: synthetic fixtures, no real users, no production
credentials. A closed beta (M11-G) has real people. Running it in DEV would mix real personal
data with test fixtures, test operators and test keys; running it in a production project
before the privacy and legal gates would collect data with no approved basis, retention or
assessment.

## 2. Preconditions — all must be met before the environment may hold a real person's data

| # | Precondition | Owner (role — **unassigned**) | Source |
|---|---|---|---|
| P1 | **CR-047 enforcement** live and hosted-proven in the beta environment | Engineering | M11-A |
| P2 | **C16 retention** periods for every personal-data category in `policy.retention`, from counsel — never assumed (rule 52) | Privacy Officer, Legal Counsel | M11-B |
| P3 | **Privacy assessment**, including the Québec Law 25 PIA for any QC participant | Privacy Officer | M11-B, M0 C8a |
| P4 | **L1 legal sufficiency** of the age-eligibility combination for each beta jurisdiction (ON first; QC second, with its additional gates) | Legal Counsel | M11-C, rule 70 |
| P5 | Privacy notice, terms and **working data-rights flows** (access, correction, export, deletion, consent withdrawal) | Privacy Officer | M11-B |
| P6 | **Supabase DPA** in hand and the C17 register current for every subprocessor the beta uses | Legal Counsel | rule 62, C17 |
| P7 | **fr-CA review** of every string a QC participant can see — **AMENDED 2026-11-20 (product owner):** satisfied for the closed beta by the **product-owner editorial approval** recorded in M11-D. This is **not** independent linguistic certification, and it does **not** override any applicable Québec legal requirement (counsel, M11-C). The official 9-8-8 French name, crisis-resource verification and the other specialist checks remain **separate mandatory gates** | Product owner (editorial approval recorded); counsel for legal obligations | rule 9, M11-D, M11-C |
| P8 | **Named, staffed** on-call Safety Lead and support coverage during beta hours (unassigned roles are not readiness) | Product owner | M10-D runbooks |
| P9 | Operator SSO / separate IdP for the admin tool, and its production hosting | Engineering | M10-B carried |

## 3. Proposed environment

### 3.1 Data isolation
- A **separate Supabase project** (`twinnin-beta`), never DEV with real users added. No DEV
  dump, fixture, synthetic account, test operator or test key is ever copied into it.
- **No production data ever flows back to DEV**, including for debugging; diagnosis uses the
  privacy-safe support diagnostics and opaque ids (rule 50).
- Separate secrets, separate service identities, separate admin origin; the DEV `review_token`
  path and dev fixtures cannot be enabled there (CR-044's release guard).

### 3.2 Canadian hosting
- Primary region **`ca-central-1`**; every edge function **pinned** to it (rule 47); no read
  replica outside Canada.
- Platform logs that leave Canada carry **no personal data** (rule 50, M5 C17 entry) — already
  enforced by `logging_rule.sh`.
- **Never claimed:** that Canadian storage removes a privacy assessment (rule 13, C8a).

### 3.3 Access control
- **No standing human database access.** Schema changes by reviewed migration only; data access
  only through the domain API and the operator tool, whose permissions are server-checked and
  audited (M10-B/D).
- Operators on the **separate IdP** with MFA (P9); least-privilege roles as built; quarterly
  access review; deactivation same day as departure.
- The service key held only by the server runtime; never by a person's machine, never printed.

### 3.4 Deletion and retention
- The deletion jobs run against the approved C16 periods (P2); a category **without** a period
  stops the job rather than assuming one (rule 52).
- Account deletion cascades as built; the audit ledger is kept under its own approved period.
- **Beta exit:** every beta account is offered export, then deleted or migrated only with the
  person's consent and an approved basis — the beta does not silently become production.

### 3.5 Incident response
- A written incident runbook naming the **Privacy Officer** as decision-maker on notification
  (PIPEDA breach reporting; Law 25 confidentiality incidents for QC residents) — what must be
  reported, to whom and when is counsel's to state.
- Severity levels; first-response targets; evidence preservation in the tool, not in chat or
  email; post-incident review.
- Safety incidents follow the M10-D runbook (emergency services first; independent safety lead).

### 3.6 Rollback
- **7-day PITR** enabled and **verified** before the first participant (M12's control brought
  forward for real data; Amendment D3).
- Forward-only migrations with the existing rollback/recovery gate run against a beta-shaped
  copy before each release.
- A **kill switch** per jurisdiction: release state back to `internal` hides every account in
  it from everyone (policy data, rule 7) — moving a jurisdiction backward is an operation, not an
  incident (v2.2 C4). **CORRECTION (M11-E drill, 2026-11-20): this is NOT what the platform does.**
  `internal` still permits discovery, no release state hides a jurisdiction, existing connections keep
  interacting whatever the state, and registration is a separate switch (`registration_open`). Closing
  registration works; hiding and stopping interactions do not. Raised as **CR-055**; this precondition
  is not met until CR-055 is decided, built and drilled.
  **UPDATE (2026-11-20): CR-055 approved and built on DEV.** The kill switch is the `suspended` release state:
  registration refused, the jurisdiction's people hidden, every non-protected interaction refused for both
  participants, live calls ended, unfinished games abandoned, pending invitations withdrawn, history and evidence
  kept, safety/support/appeals/data rights available; reopening needs a stated reason and restores capability only.
  Drilled on DEV (suite 480 65/65; gateway drill 32/32). It still has to be drilled **in the beta environment**
  before the first participant.
- Client builds pinned to the beta backend; a force-update path (SY-04) for a defective build.

## 4. What this CR does not do

It does not choose the beta's size, cities or dates (M11-G); does not name people to the roles;
does not approve any jurisdiction for launch (ON and QC are **review candidates**); does not
enable purchasing or paywalls (the beta is free); and does not lift rule 3 for anything except
this one environment, once approved.

## 5. Decision requested (later, not now)

Approve CR-049 — **only** once P1–P9 have named owners and dated evidence.
