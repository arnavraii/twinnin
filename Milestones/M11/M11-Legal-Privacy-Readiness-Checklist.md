# Twinnin — legal and privacy readiness: action checklist (2026-11-20)

**For the product owner, to sort and assign.** One line per action, built from the existing counsel documents
(`M11-Counsel-Handoff.md`, `M11B-Counsel-Engagement-Package.md`, `M11B-Counsel-Fact-Pack.md`, `M11C-Fact-Sheets.md`,
`M11E-Provider-Readiness.md`). It **records no legal approval, retention period or release decision, and states no
legal value.** Ontario first, Québec second: both are candidates, not approved jurisdictions. Today: release gates
0/10 for each; both provinces **not compliant**; counsel handoff **ready, not sent**.

Four buckets, by who can close the item:
- **A:** can be **gathered** from an official online source, but becomes a value only when an appointed person
  verifies it.
- **B:** a **business decision** (product owner).
- **C:** needs **legal or privacy review**.
- **D:** needs an **external provider agreement**.

## A. Official sources to gather (candidate evidence only)

Engineering or the product owner can collect each source and its link now. **Nothing collected here is entered as
verified**: `policy.verify_drinking_age` and `policy.verify_safety_resource` need an appointed reviewer, and a policy
version is `authoritative` only with an authority reference.

| # | Item | Official source to read | Who verifies |
|---|---|---|---|
| A1 | Ontario drinking age: statute, section, effective date | Ontario e-Laws (`ontario.ca/laws`) | Appointed statute reviewer (C-track) |
| A2 | Québec drinking age: statute, section, effective date | LégisQuébec (`legisquebec.gouv.qc.ca`) | Same |
| A3 | Official French name and wording of 9-8-8 | The operator's own published page (`988.ca`) | Trust & Safety reviewer. Blocked once by bot verification; never invented. |
| A4 | Ontario and Québec crisis and support resources to list | Each operator's or the province's own published pages | Trust & Safety reviewer decides which to list (C) |
| A5 | Breach-reporting duties and guidance (federal) | Office of the Privacy Commissioner of Canada (`priv.gc.ca`) | Counsel / Privacy Officer |
| A6 | Law 25: PIA, confidentiality-incident and privacy-officer guidance | Commission d'accès à l'information (`cai.gouv.qc.ca`) | Counsel / Privacy Officer |
| A7 | French-language obligations (Charter of the French language) | OQLF (`oqlf.gouv.qc.ca`) and LégisQuébec | Counsel |
| A8 | Dating-app store requirements: Restrict Minor Access, Child Safety Standards, age rating | Google Play Console policy centre; Apple App Review Guidelines | Product owner (store declarations, B4) |
| A9 | Platform age signals: terms, and limits on storing age data | Google Play Age Signals and Apple Declared Age Range developer docs | Counsel (rule 66: a policy input, never compliance) |
| A10 | Processor terms as published (DPA, sub-processors, data location) | Each provider's own legal pages: Supabase, Google Cloud/Firebase, Google Maps Platform, LiveKit | Becomes binding only through D |

## B. Business decisions (product owner)

| # | Decision | Unblocks |
|---|---|---|
| B1 | Appoint a **Privacy Officer** and **Legal Contact** (Q-2) | Every privacy sign-off |
| B2 | Engage counsel (one combined engagement, already approved), then **send** the handoff | Every C item |
| B3 | Appoint **named approvers** for each of the 10 release gates, and the **operational approver** (gate 10) | Any gate pass |
| B4 | Open the Play Console and Apple Developer accounts; make the store self-certifications | Store listing (A8) |
| B5 | Support staffing, including **French-capable** support (gate 8), and the on-call **Safety Lead** (CR-049 P8) | Gate 8; beta |
| B6 | Which jurisdictions enter the closed beta, and when (after CR-049) | CR-049 |
| B7 | Trusted-contact delivery: choose a provider, or stay fail-closed for the beta | D5 |
| B8 | Operator identity provider for staff sign-in (P9) | CR-049 P9 |
| B9 | Order and timing for turning on each privacy switch (with the Privacy Officer, P-1/P-7) | Deletion, export, retention |
| B10 | Independent penetration-test vendor, and whether to engage | M11-F Tier B |

## C. Legal and privacy review (counsel, Privacy Officer, Trust & Safety reviewer)

| # | Review | Ref | Blocks today |
|---|---|---|---|
| C1 | Retention period, legal basis and trigger for each of 28 categories, per province | R-1…R-28 (C16) | Every retention run; the retention gate |
| C2 | Erasure exceptions: audit ledger, safety evidence, age evidence, age signals, trusted-contact data | E-1…E-5 | Any account deletion |
| C3 | Legal holds: who places and releases them | E-6 | Hold procedure (mechanism built) |
| C4 | Shared records when one person deletes: messages, games, date plans | S-1…S-3 | Any account deletion |
| C5 | Data-rights rules: verification, export contents, deadlines, link lifetimes | D-1…D-4 | Operator entry, export |
| C6 | **L1**: is non-biometric age assurance sufficient? Ontario, then Québec | rule 70 | `av_method` gate |
| C7 | Each province's policy values (age floor, content ceiling, required locales), with an authority reference. **Québec has none, which is blocking.** | M11-C | `policy`, eligibility and language checks |
| C8 | Jurisdictional legal review | gate 1 | `legal_review` gate |
| C9 | Law 25 **PIA**, including every cross-border transfer (C17 X1–X17, CR-053); Ontario privacy assessment | Q-1, gate 3 | `privacy_assessment` gate |
| C10 | Consent wording for sensitive categories | Q-3 | Québec release |
| C11 | Breach-notification process and owner | Q-4 | Beta (CR-049) |
| C12 | Québec French-language obligations: app, listing, terms, support | M11-C | `locale_complete` (QC) |
| C13 | Terms of service and privacy notice, with French versions | M11-C | Public release; CR-049 P5 |
| C14 | Crisis resources: verify each against its source, and decide which provincial ones to list | M0 C10 | `safety_resources` gate |
| C15 | Trusted-contact and check-in texts (six), and Indigenous terminology (`identityTwoSpirit`) | M11-D carry | Public release |
| C16 | HMAC re-registration control, only after C1 and C9 | Q-5 | Not built |
| C17 | Future monetization: purchase-record retention, consumer-protection rules for auto-renewal and cancellation, Québec rules on subscription contracts | Monetization milestone | Billing (not started) |

## D. External provider agreements

| # | Provider | What is needed in writing | Status |
|---|---|---|---|
| D1 | **Supabase** | DPA; where data, logs and functions run (CR-053 b) | **Outstanding** (an open M5 criterion; never waived) |
| D2 | **Google**: FCM and Firebase | Production terms; data-processing terms | Outstanding |
| D3 | **Google Maps Platform** (Places) | Data-processing terms; the X12b device-IP question | Outstanding |
| D4 | **LiveKit** | The ten contractual questions; DPA; Canadian media region | Outstanding; no account |
| D5 | Twilio and SendGrid (if B7 chooses them) | DPA; data location | Not requested |
| D6 | Operator identity provider (B8) | DPA; staff-identity residency (a C17 entry first) | Not chosen |
| D7 | Penetration-test vendor (B10) | Engagement letter, rules of engagement, NDA; C17 X13 | Not contacted |
| D8 | Apple and Google **billing** (monetization milestone) | Developer agreements, paid-apps agreement, tax and banking | Not started |
| D9 | Counsel | Engagement letter (B2) | Not engaged |

## What comes back, and how it is loaded

For each item: a **named** decision-maker, a **written** decision we can cite, the **authoritative citation**,
**effective and review dates**, and the value with the jurisdictions it covers (`M11-Counsel-Handoff.md` §4). Values
are loaded only as versioned policy data carrying that reference. The readiness report and compliance matrix then show
each item clearing. Nothing synthetic is ever promoted.
