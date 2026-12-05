# M11-G — Closed beta: scope and dependency review (2026-11-24)

**Status: SCOPE APPROVED (product owner, 2026-11-24) — G-0 to G-6 for CONTROLLED PREPARATION ONLY.**

| # | Decision (2026-11-24) |
|---|---|
| 1 | M11-G scope approved. |
| 2 | Invite-only access enforced **server-side**: single-use, expiring, account-bound invitations with revocation and replay protection → **CR-057**. |
| 3 | Evidence-based `closed_beta` gates, **distinct from public gates**, preserving the mandatory legal, privacy, age and safety requirements → **CR-058**. |
| 4 | Initial beta: **calls OFF**; **clearly labelled sample venues**; **trusted-contact external delivery OFF**. Safety and check-in functions preserved. Calls reassessed before public launch. |
| 5 | Crash data from the Apple and Google store consoles initially; **no new SDK**. |
| 6 | The product owner coordinates counsel outreach. Privacy Officer, Legal Contact, Safety Lead and gate approvers stay **UNASSIGNED** until actually appointed. |
| 7 | **Android internal technical testing first**; iOS remains the first **public-release** target (CR-023). |
| 8 | SF-09 corrected: the person may **REQUEST** access to, export or deletion of their data, in consistent en-CA / fr-CA wording. |

Still prohibited: a real-user beta environment, production integrations, billing, onboarding real participants.

*Earlier status:* SCOPE CHECK ONLY — at the M11-G scope approval gate. Nothing in this document is built, created, purchased,
requested or activated. No beta environment, no production integration, no billing and no real user. Rule 3 stays in
force. CR-049 stays a DRAFT.

**What this is.** A measured account of what a closed beta needs, what already exists, what is missing in
engineering, and what only named owners, counsel and vendors can supply. It ends with the decisions needed to approve
the scope.

## 1. What M11-G is

From the approved M11 scope (`M11-Scope-Check.md` §3, row G) and the Milestones v2.4 table:

* a **metro-concentrated, invite-only, free** closed beta (M0 7.6; free by decision 2026-11-18);
* distributed through **TestFlight and Google Play closed testing**;
* measured against **beta exit criteria**, which are still to be approved (§5);
* with **store and platform policy review readiness**.

Its dependency is **A–F**. M11-A, D and F engineering are done. **B, C and E are engineering-complete but OPEN** for
counsel, owners and vendors. Nothing in M11-G that touches a real person can start before CR-049 is approved, and
CR-049 cannot be approved until P1–P9 have named owners and dated evidence.

## 2. Dependencies, as they stand today (measured 2026-11-24)

### 2.1 CR-049 preconditions (the beta environment)

| # | Precondition | Status | Owner |
|---|---|---|---|
| P1 | CR-047 enforcement in the beta environment | Proven on DEV; no beta environment exists | Engineering, after CR-049 |
| P2 | C16 retention periods | **0 of 28** | Counsel, Privacy Officer |
| P3 | Privacy assessment / Law 25 PIA | Not started | Privacy Officer |
| P4 | L1 sufficiency, per beta jurisdiction | Not started | Counsel |
| P5 | Privacy notice, terms, data-rights flows | No notice or terms; flows built and **disabled** | Privacy Officer, counsel |
| P6 | Supabase DPA; C17 current | **DPA outstanding** (open M5 criterion, never waived); C17 X1–X17 current | Counsel |
| P7 | fr-CA review | **Satisfied for the closed beta** by product-owner editorial approval (amended); specialist checks separate | Product owner |
| P8 | Named on-call Safety Lead and support | **Unassigned** | Product owner |
| P9 | Operator SSO / IdP and admin hosting | Requirements written; **not built, no IdP chosen** | Product owner (B8), engineering |

### 2.2 Release gates for the two candidates

`policy.jurisdiction_readiness`: **CA-ON 0/10 and CA-QC 0/10 valid gates.** Québec also has **no policy version in
force**, so no account there can become eligible. Neither is an approved launch jurisdiction.

### 2.3 Providers and agreements

| Provider | What the beta needs | Status |
|---|---|---|
| Supabase | DPA; CR-053 (b) answer; beta project with PITR | Outstanding; not asked; not created |
| Google FCM | Production terms; keyless sender in Montréal | Outstanding; not deployed |
| LiveKit | Tier, Canadian media pinning, the ten contractual questions | No account; no answers. **Option: calls OFF for the beta** |
| Google Places | Terms; X12b; production gateway | Outstanding; not built. **Option: fixture venues only for the beta** |
| Trusted-contact delivery | Provider, or stay fail-closed | **Option: stay fail-closed for the beta** |
| Operator IdP | Choice, DPA, C17 entry | Not chosen |
| Pen-test vendor | Engagement, NDA, C17 X13 | Not contacted |
| Counsel | Engagement letter | **Not engaged; handoff ready, not sent** |

### 2.4 Distribution and devices

* **iOS ships first (CR-023).** It needs a macOS build environment and the Apple Developer Program. **Neither exists,
  and the purchase was deferred to the iOS build-readiness checkpoint.** No iOS build has ever been compiled.
* Google Play closed testing needs a **Play Console account** (B4), the Restrict Minor Access declaration and the
  Child Safety Standards self-certification. Not opened.
* Carried from M11-F, all **NOT RUN**:
  * physical Android device;
  * iOS;
  * independent penetration test;
  * release-mode APK review;
  * production-sized load;
  * `places_e2e`;
  * CR-053 (b);
  * beta security settings S1–S5.

### 2.5 Decisions carried in

* **CR-046:** a chat-delivery decision is required before beta. Polling stands for MVP; its four measurements
  (perceived latency, request volume, battery and network, background behaviour) need a device, and the first two
  can be taken on DEV.
* **Monetization:** the beta is free. The pricing gate is not opened and is not touched by M11-G.

## 3. Engineering gaps this review found (measured; nothing built)

**G-E1 — "invite-only" is not enforced anywhere.** The `closed_beta` release state permits registration and discovery
(`policy.release_state_capabilities`), and its note says "discovery within the cohort". No invitation, allowlist or
cohort exists in the schema or the functions. Today a `closed_beta` jurisdiction is open to anyone who resolves to it
and has the build.

* **Option A:** distribution alone (TestFlight and Play closed-testing lists). It is cheap, but a build or account can
  be passed on, and the server cannot tell.
* **Option B:** a server-side invitation check at account provisioning: single-use, expiring, audited, revocable,
  policy data. It stores nothing beyond what an invitation needs, so it needs a C16 category.
* **Recommendation: B, with A as well.** It adds an onboarding step, so it **needs a CR** (rule 19) and an M3-style
  screen decision.

**G-E2 — moving a jurisdiction to `closed_beta` needs no evidence.** `policy.set_release_state` requires ten valid
gates for `public` only. Nothing stops a jurisdiction being set to `closed_beta` before CR-049 is approved.

* **Recommendation:** make the requirement **policy data**: a table of required gates per release state, checked in
  `set_release_state`.
* Which gates a closed beta needs is an **owner and counsel decision**. Engineering proposes none.
* This **needs a CR**, because it changes the release-state contract.

**G-E3 — beta exit criteria cannot yet be measured.**

* **Crash-free rate:** no crash reporting is wired (X6 undecided). Store consoles (Play vitals, TestFlight) give it
  without adding an in-app subprocessor. **Recommendation: store consoles, no SDK.**
* **Latency:** the load harness and SLO definitions exist on DEV only.
* **Safety incidents and support:** these come from M10-D cases. The counts can be derived without anything new.

**G-E4 — feedback channel.** Help & support (M10-D) already exists, is never gated and is audited. **Recommendation:
use it, with a `beta_feedback` category.** This is a data change, not a new tool.

**G-E5 — metro density.** A small cohort in a 3 km-cell feed can see an empty Discover tab (D-M5-07 study). A minimum
cohort size per metro needs deciding, and **the 20-candidate feed limit is not changed** for it. Toronto is the
natural first metro because Ontario comes first.

**G-E6 — beta-environment verification, before the first participant.** Every hosted suite must be re-run against
the beta project, not DEV:

* authorization;
* the security probe;
* the kill-switch drill;
* the game, matching, calling (if on), notification and venue suites;
* S1–S5 validation;
* the CR-044 release guard against a real beta build.

## 4. Proposed sequence

| Step | What | May start | Needs |
|---|---|---|---|
| **G-0** | Owners named; counsel engaged and the handoff sent; beta exit criteria and thresholds approved; metro, cohort size and feature set (calls, venues, contacts on or off) decided | On approval of this scope | Product owner |
| **G-1** | DEV-only engineering for G-E1, G-E2, G-E3 and G-E4, each behind its own approved CR; CR-046 measurements | When each CR is approved | CRs |
| **G-2** | CR-049 approval, **then** creation of the beta project: its own decision, cost and approval | When P1–P9 have named owners and dated evidence | Counsel, vendors, owners |
| **G-3** | Beta-environment verification (G-E6); store accounts; TestFlight and Play closed-testing builds; the independent pen test if required before participants | After G-2 | Hardware, accounts, vendor |
| **G-4** | Release gates recorded by appointed approvers; jurisdiction set to `closed_beta` | After G-3 | Approvers |
| **G-5** | Invite-only onboarding of the first cohort, operated against the exit criteria, with the kill switch ready | After G-4 | Safety Lead on call |
| **G-6** | Beta exit report | Exit criteria met | — |

**The critical path is not engineering.** G-2 waits on counsel, who is not engaged, and on the Supabase DPA, which is
outstanding. Engineering work in G-1 can run in parallel and does not shorten that path.

## 5. Beta exit criteria — proposed categories (thresholds are the owner's)

| Criterion | Measured from | Threshold |
|---|---|---|
| No open P0 or safety defect | Defect log, M10-D cases | Owner to set (a P0 definition is needed) |
| Safety incidents handled within the runbook targets | M10-D escalations | Owner to set |
| Support response targets met | M10-D cases | Owner to set |
| Crash-free sessions | Store consoles | Owner to set |
| Latency SLOs, measured from CA **and** US participants | Load harness and production logs (ids only) | Owner to set (M11-F gives the DEV baseline only) |
| Kill switch re-drilled in the beta environment | `kill_switch_e2e.py` | PASS |
| Data-rights requests handled | Privacy switches and cases | Per counsel (P5) |
| Store and policy review readiness | Play and Apple declarations | Accepted |

**No threshold is proposed here.** A threshold copied from another product would be a fabricated target.

## 6. What M11-G does NOT do

* It does not create a beta or production project, buy anything, or open a store account without its own approval.
* It does not activate billing or open the pricing gate.
* It does not enable a production integration: FCM sender, LiveKit tier, Places gateway or contact delivery.
* It does not record a release gate, verify a resource or drinking age, appoint an approver or reviewer, or invent a
  legal value, retention period or threshold.
* It does not onboard a real person before CR-049 and the gates above.

## 7. Decisions needed to approve this scope

1. Approve M11-G's scope and the G-0 to G-6 sequence?
2. **G-E1:** enforce invite-only on the server (option B, as a CR) — or distribution only?
3. **G-E2:** raise a CR making the gates required for `closed_beta` policy data?
4. **Beta feature set:** calls OFF, fixture venues only and trusted-contact delivery fail-closed for the beta, to
   remove three provider dependencies from the critical path — or keep any of them?
5. **Crash data:** store consoles only, with no in-app SDK?
6. **G-0 owners:** Privacy Officer, Legal Contact, Safety Lead, release-gate approvers, and the counsel engagement.
   Who, and when?
7. **iOS:** keep "iOS first" (CR-023), which makes the Mac and Apple Developer Program purchase part of G-3 — or let
   Android closed testing lead the beta?
