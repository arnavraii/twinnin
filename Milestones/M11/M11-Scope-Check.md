# M11 — Security / QA / Closed Beta: scope check

**Status: SCOPE APPROVED (product owner, 2026-11-18).** Decisions: phases A–G approved, **A
first**; beta-environment CR — **drafting only** (CR-049, not activated; drafting authorizes no
real-user data); **free closed beta**, no subscriptions or purchases (entitlement infrastructure
kept, purchasing and paywalls disabled); **Ontario first, Québec second — review candidates, not
approved launch jurisdictions**, Québec with its additional privacy, French-language and
operational gates; Mac + Apple Developer Program needed for iOS, **purchase deferred to the iOS
build-readiness checkpoint** (an existing or rented Mac build environment may meet it); roles
approved but **Privacy Officer, Legal Counsel, On-Call Safety Lead, T&S Resource Verifier and
French Language Reviewer stay UNASSIGNED — unassigned is not staffed readiness.** QA: the game
suite is repaired by isolating its own prompt catalogue, never by changing the server's random
selection or option validation. **M11-A begun; B–G not started.**
*Earlier status:* SCOPE CHECK ONLY (2026-11-18). Nothing is implemented. Stops at the M11 scope approval
gate. M10 PASS / FROZEN (DEV scope), with CR-047 enforcement and monetization explicitly
outstanding.

## 1. What the controlling documents put in M11

| Source | M11 content |
|---|---|
| Milestones v2.4 table | **Load, security, device QA, policy/store review, closed beta.** Exit: **beta exit criteria met.** Estimate 2–4 wk (reforecast 5–7 wk — planning range only). |
| Amendment D2 (CR-025/027) | Per-jurisdiction **legal sufficiency** of the MVP age-eligibility combination (**L1**, rule 70) · platform policy: **Google Play Restrict Minor Access** for a dating app, **Child Safety Standards** self-certification, **Apple age rating** and any market-specific age verification · **retention periods populated** per jurisdiction × data category (C16) before real users. |
| M0-injected (tracker) | Per-jurisdiction **compliance-matrix testing; bilingual QA** (M0 7.3) · **metro-concentrated beta; cross-border tested pre-release** (M0 7.6, CR-005) · **first-wave jurisdiction list and order** (M0 13) · **latency validated separately for CA and US users**, incl. US users served from Canada (TDD E3/B6, D-M5-02). |
| v2.2 C4 / C5 | The **ten jurisdiction readiness gates** (each with a named owner and dated record) and **French-capable moderation staffing** (needed by M11; blocks gates 6 and 9 for Québec). |
| Product owner (2026-11-18) | **CR-047 enforcement is a mandatory pre-beta safety gate.** Pricing/packaging/storefront stays unimplemented pending a separate product decision. Unexecuted game, venue, calling and device suites are never passes. |
| CR-046 | A **required chat-delivery decision before M11 / public beta**, on measured polling latency, request volume, battery and background behaviour. |
| CR-023 | **iOS ships first** (Android follows, not cancelled). **A macOS machine and the Apple Developer Program** are prerequisites — none exists yet. |

## 2. The structural question that comes first

**Rule 3 prohibits production provisioning and real users.** A closed beta has real people, so
it cannot run on synthetic-only DEV. Before any beta work, a **CR is required** to authorize a
**beta environment** (production-grade Supabase in `ca-central-1` with **7-day PITR**, its own
keys, no DEV data) — and that environment cannot hold a real person's data until §3's privacy
and legal gates pass. Everything in M11 that touches real people sits behind that CR.

## 3. Proposed sub-phases — mandatory gates first

| # | Sub-phase | What | Depends on |
|---|---|---|---|
| **A** | **Pre-beta safety: CR-047 enforcement** (mandatory) | `app.account_restrictions` + resolver beside `is_interactive()` (rule 63 untouched); the approved 14-row matrix as policy data; incoming behaviour **A**; live call ended / open session abandoned on apply; SF-08/SF-09 notices (en + fr); in-app appeal routed to a safety lead who did not decide (M10-D cases); neutral reporter acknowledgement; audited apply/lift; hosted proof. **Not** the HMAC re-registration control. | Approved CR-047 — ready now |
| **B** | **Privacy and retention** (mandatory) | C16 periods per jurisdiction × category loaded into `policy.retention` (values from counsel — **never assumed**, rule 52) and the deletion jobs run against them · Québec Law 25 PIA and the privacy assessment · data-rights flows end-to-end · named **privacy officer**. HMAC re-registration only **after** C16 + assessment approve it. | Counsel; owner assignment |
| **C** | **Jurisdiction and legal readiness** (mandatory) | **First-wave list** · **L1** sufficiency per first-wave jurisdiction · the ten gates per jurisdiction in the release register · safety-resource verification (ON → QC → BC → AB …) · drinking-age row verification · Play RMA + CSS self-cert · Apple age rating · terms and privacy notice. | Counsel; T&S/Compliance owner |
| **D** | **Localization** (mandatory) | Human fr-CA review of the whole backlog (≈150 baseline + 63 M9-C + M10 admin/AC-13/templates) — never machine translation (rule 9) · bilingual QA · fr-CA prompt renderings for the beta catalogue · French-capable moderation and support coverage. | fr-CA reviewer; staffing |
| **E** | **Beta environment and production integrations** | The §2 CR, then: Supabase DPA (C17) · **operator SSO + admin hosting** · production keyless FCM sender + Google/FCM terms · LiveKit tier, Canadian media pinning, ten contractual questions · Google Places production project + keyless gateway + terms · trusted-contact delivery provider (Twilio eval → C17, consent design) or keep it fail-closed for beta · **CR-046** chat-delivery decision · scheduled analytics rollup · on-call **safety lead** and **legal contact** named. | CRs, vendor answers, owners |
| **F** | **Security and QA** | Security review / penetration test of the domain API, operator tool and storage · load test · **latency validated for CA and US users** · **iOS device QA (needs macOS + Apple Developer Program)** and Android device QA · accessibility (200% text, screen readers) · cross-border tests · **repair the hosted game-session suite's isolation** (it assumes it owns the WYR icebreaker catalogue — §6) · rerun the venue, calling and device suites. | Hardware/accounts; E for beta-env tests |
| **G** | **Closed beta** | Metro-concentrated, invite-only, free (see §4) · TestFlight / Play closed testing · **beta exit criteria** (to be approved: safety-incident handling, crash-free rate, latency SLOs, support targets met, no open P0) · store/policy review readiness. | A–F |

**Recommended order:** A (ready now, engineering-only) in parallel with the **owner/counsel
requests for B and C** (long lead) → E's environment CR → D, F → G.

## 4. Pricing / packaging / storefront

**Not opened, not assumed.** Recommendation: the **closed beta is free**, so monetization does not
gate M11. The separate pricing/packaging decision (CAD/USD SKUs, tax, banking for both
storefronts — M0 C12) is a precondition for **paid** launch (M12) and for any store-billing
integration; the `store` entitlement source stays locked until then.

## 5. Decisions needed to approve this scope

1. Approve sub-phases A–G and the order (A first)?
2. Authorize drafting the **beta-environment CR** (lifting rule 3 for a beta environment only, with PITR, after B/C gates)?
3. Closed beta **free** (pricing decision deferred to before paid launch)?
4. First-wave jurisdiction candidates to send to counsel (recommendation: start with **ON**, the verification order's first, then QC)?
5. iOS prerequisites: approve purchase of a **macOS machine** and the **Apple Developer Program** (CR-023)?
6. Name owners: privacy officer, legal contact, on-call safety lead, T&S/Compliance verifier, fr-CA reviewer.

## 6. Carried in, unchanged (not reopened)

The hosted **game-session suite is NOT passing**: after the authorized cleanup it runs past its
guard and setup (pagination fix), then stops at its first answer — **16 PASS · 1 FAIL**
(`invalid_option`), because DEV's would-you-rather icebreaker catalogue now also holds the M7
renderer fixtures (`m7-wyr-fixture` ×6, `m7-wyr-long` ×2, options `a`/`b`) and the suite assumes
only its own `early`/`late` prompts are servable; its parity scenario has the same assumption.
Proposed fix in F: scope the suite to its own fixtures without changing shared catalogue state.
Venue, calling and device suites: not rerun since M8-D/M9-B — never counted as passes.
