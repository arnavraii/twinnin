# M11-C — Jurisdiction & Legal Readiness: scope and dependency check (2026-11-20)

**Status:** SCOPE CHECK — returned for approval. **Nothing in M11-C is implemented.** Ontario (`CA-ON`) and
Québec (`CA-QC`) are prioritised as **first-wave CANDIDATES — not approved launch jurisdictions**. No release
gate is passed, no jurisdiction is released, no legal opinion is claimed, no real-user environment exists.

**What M11-C must deliver** (`M11-Scope-Check.md` §3, row C; M0 C5/C10/C16; rules 68, 70): the **first-wave
list**; **L1** — the non-biometric sufficiency opinion per first-wave jurisdiction (rule 70, never conflated with
D1); the **ten release gates** per jurisdiction in the release register; **safety-resource verification** (ON → QC
→ BC → AB …); **drinking-age verification**; **Google Play** Restrict Minor Access + Child Safety Standards
self-certification and **Apple** age rating (rule 68: platform requirement, statute and our policy are three
things); **terms of service and privacy notice**.
**Carried in from M11-D (mandatory, unchanged):** the Canadian **9-8-8 official French name** and **official
crisis-resource source verification** (pre-beta gate); **Indigenous terminology** (`identityTwoSpirit`) and the
**privacy/legal review of the six trusted-contact / check-in texts** (before a public jurisdiction).

## 1. What exists today — measured on DEV

* **Release machinery exists; nothing has passed it.** All **64** jurisdictions are `dev` with **0 of 10 gates**
  recorded (`policy.jurisdiction_release`, `policy.jurisdiction_gate_status` — each gate pass carries an approver
  and an evidence reference). `registration_open` is true everywhere on DEV (synthetic only).
* **Policy in force:** only **CA-ON** has a policy version (a DEV fixture). **CA-QC has none** — no Québec account
  can become age-eligible on DEV (`no_policy_in_force`, seen in M11-D). A real Québec policy version needs
  owner/counsel values (age floor, content ceiling, required locales); none is invented here.
* **Safety resources:** 4 national rows (CA 9-1-1, CA 9-8-8, US 911, US 988), all **`cited_unverified`**; the
  Canadian 9-8-8 French name is **empty** (M11-D carry). **No Ontario- or Québec-specific resource exists.**
* **Drinking age:** 64 rows, **all `dev_fixture`**, none verified against an authoritative source.
* **Locales:** fr-CA complete by **product-owner editorial approval** (M11-D) — not linguistic certification.
* **Legal documents:** **no terms of service and no privacy notice** exist anywhere in the repository.
* **Store compliance:** Play RMA / Child Safety Standards self-certification and the Apple age rating are **not
  started**; Apple/Mac work is deferred.
* **Privacy gates depend on M11-B's open decisions:** retention periods (C16), the Law 25 PIA, DPAs.

## 2. The ten gates, for the two candidates

| Gate | Ontario (CA-ON) | Québec (CA-QC) | Who clears it |
|---|---|---|---|
| `av_method` (non-biometric path) | Declared DOB + platform signals built; **L1 opinion needed** | Same; **L1 opinion needed** | Counsel (L1) |
| `content_ceiling` | Fixture value configured | **No policy version** | Owner + counsel values, loaded as policy |
| `legal_review` | Not started | Not started | Counsel |
| `locale_complete` | en-CA + fr-CA complete (editorial) | French obligations for Québec to be confirmed by counsel; fr-CA complete (editorial) | Owner; counsel on obligations |
| `privacy_assessment` | Not started | **Law 25 PIA** not started (M11-B Q-1) | Privacy counsel |
| `retention_policy` | Empty (C16) | Empty (C16) | Counsel (M11-B R-1…R-28) |
| `safety_resources` | National rows only, unverified; no provincial | Same; 9-8-8 French name empty | Trust & Safety / Compliance owner |
| `support_readiness` | Help & support built; staffing unassigned | Also **French-capable** support (M11-D carry) | Owner — staffing |
| `compliance_testing` | No per-jurisdiction matrix run | No policy to test | Engineering, after values exist |
| `operational_signoff` | No named approver | No named approver | Owner — a named approver |

## 3. Engineering that can proceed now (no legal values, nothing released)

| # | Work | Why it is safe now |
|---|---|---|
| C-E1 | **Release-readiness report**: per jurisdiction, each of the 10 gates with its evidence state, computed from the register — read-only | States facts; passes nothing |
| C-E2 | **Gate integrity tests**: a gate can be recorded only with an approver and evidence; a jurisdiction cannot be released with any gate missing; a release reverts nothing silently | Proves the controls; records no pass |
| C-E3 | **Verification workflows** for safety resources and drinking-age rows: append-only new versions that move a row to verified **only** with a named verifier, an authoritative source and a check date — refused otherwise | No row is verified by engineering |
| C-E4 | **Per-jurisdiction compliance-matrix harness** (ON/QC parameterised), ready to run once policy values exist | Runs nothing against invented values |
| C-E5 | **Data-practice fact sheet** for counsel drafting the terms and privacy notice (from the M11-B inventory and C17) | Facts only; no legal text drafted |
| C-E6 | **Store-compliance fact sheets**: what the app does, for Play RMA / Child Safety Standards and the Apple age rating | Facts only; nothing submitted |

## 4. Decisions only named owners / counsel can make

1. **First wave:** confirm ON and QC as candidates (and in which order) — product owner.
2. **L1** sufficiency opinion for each (counsel; rule 70).
3. **Québec policy values** — age floor, content ceiling, required locales — and Ontario's real values (counsel + owner).
4. **Trust & Safety / Compliance owner** to verify crisis resources — national and provincial, incl. the **9-8-8 French name**.
5. **Drinking-age verification owner** (authoritative statute per province).
6. **Terms of service and privacy notice** — counsel drafts; Québec French obligations confirmed by counsel.
7. **Store accounts and self-certifications** — Play Console; Apple Developer (deferred with Mac work).
8. **Named approvers** for gate passage and operational sign-off; **French-capable support** staffing.
9. **Indigenous terminology** consultation; **trusted-contact texts** privacy/legal review.

## 5. Proposed order

C-E1 + C-E2 first (see the gates honestly, prove they cannot be skipped) → C-E3 (verification workflows) → C-E5 +
C-E6 (fact sheets for counsel and the stores) → C-E4 once values exist. **No gate is recorded as passed by
engineering.** M11-C cannot close until the owners in §4 decide; engineering completeness never substitutes for a
legal opinion (rule 62).

## 6. Decisions needed now (to start)

1. Approve this scope and order?
2. Confirm **Ontario and Québec** as the first-wave candidates — order ON → QC, or QC first?
3. Start C-E1, C-E2 and C-E3 now?
4. Who is the **Trust & Safety / Compliance owner** for crisis-resource verification — or engage one with counsel?

## 7. Carried, unchanged

M11-B open decisions (C16, dispositions, export lifetimes, DPAs, Law 25 PIA — counsel package ready) · M11-D
carried checks (above) · CR-049 (draft, not activated) · CR-053 (b) · beta-readiness gates (physical Android, iOS,
soak, production-sized environment, independent pen test).
