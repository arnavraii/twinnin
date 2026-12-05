# Twinnin — consolidated counsel handoff: M11-B Privacy & Retention + M11-C Jurisdiction & Legal Readiness

**Status: READY — NOT SENT. Counsel is NOT engaged.** (Approved as ready for the product owner's outreach,
2026-11-20. This line changes only when the handoff is actually sent and an engagement actually exists.)

**One engagement** (product owner, 2026-11-20). Prepared by engineering for the product owner's outreach. **No one is
appointed** Privacy Officer, Legal Contact or Trust & Safety reviewer by this document; no legal value, period or
approval is set by it. Ontario first, Québec second — **candidates, not approved jurisdictions**.

## 1. What is enclosed

| Document | What it gives counsel |
|---|---|
| `M11B-Counsel-Fact-Pack.md` | The service, every category of personal data and whose it is, what deletion does today, cross-border processing |
| `M11B-Counsel-Engagement-Package.md` | The **decision register**: R-1…R-28 (one per data category), E-1…E-6, S-1…S-3, D-1…D-6, P-1…P-7, Q-1…Q-5 |
| `M11B-Export-Design.md` | How an access/export request is handled (built, disabled) |
| `M11C-Fact-Sheets.md` | Ontario and Québec: age eligibility, drinking ages, privacy, terms, crisis resources, app-store declarations |
| `M11C-Readiness-Report.md` | The ten release gates per province, live (0/10 each) |
| `M11C-Compliance-Matrix.md` | Every compliance check per province, live (both **not compliant**) |
| `M5/M5-C17-Register.md` | Cross-border register X1–X17 |

## 2. How the systems behave until the decisions arrive (all tested)

Every deletion, export and retention switch is **OFF**; no retention period, disposition, export lifetime, approver or
verifier exists; no gate is passed; every policy value is a **DEV fixture**, and a fixture is never treated as a legal
value. Each decision below is loaded as versioned policy data with its decision or authority reference — then, and only
then, does the corresponding check stop blocking.

## 3. Who decides what

### Counsel (legal opinions and legal values)

| Decision | Ref | Blocks today |
|---|---|---|
| Retention period, legal basis and trigger for each of the 28 categories, per province | R-1…R-28 (C16) | Every retention run; the `retention` gate and check |
| Erasure exceptions: audit ledger, safety evidence, age evidence, age signals, trusted-contact data | E-1…E-5 | Any account deletion (dispositions) |
| Shared records when one person deletes: messages, games, date plans | S-1…S-3 | Any account deletion |
| Data-rights rules: verification method, export contents (built default to confirm), deadlines, lifetimes | D-1…D-4 | Operator entry, export build and delivery |
| **L1** non-biometric age-assurance sufficiency, Ontario then Québec | rule 70 | `av_method` gate |
| Each province's policy values — age floor, content ceiling, required locales — with an authority reference (**Québec has none: blocking**) | M11-C | `policy`, `age_eligibility`, `language` checks |
| Jurisdictional legal review | gate 1 | `legal_review` gate |
| Québec French-language obligations (app, listing, terms, support) | M11-C | `locale_complete` gate (QC) |
| Terms of service and privacy notice (incl. French versions) | M11-C | Public release |
| DPAs / written terms: Supabase, Google (FCM, Maps), LiveKit; Twilio/SendGrid if selected | P-4, P-5 | Production; C17 |
| CR-053 function placement in the privacy assessment | P-6 | Q-1 |

### Privacy leadership (a named Privacy Officer — to be appointed)

| Decision | Ref | Blocks today |
|---|---|---|
| Appointment of the Privacy Officer and Legal Contact | Q-2 | Every sign-off below |
| Québec Law 25 privacy-impact assessment; Ontario privacy assessment | Q-1, gate 3 | `privacy_assessment` gate |
| Consent wording for sensitive categories | Q-3 | Québec release |
| Breach-notification process and owner | Q-4 | Beta (CR-049) |
| Legal holds: who places and releases them | E-6 | Hold procedure (mechanism built) |
| Turning on: Storage cleanup, the export bucket, each deletion/export/retention switch — one at a time | P-1, P-7 | Each switch |
| HMAC re-registration control (only after R and Q-1) | Q-5 | Not built |

### Trust & Safety verification (a qualified reviewer engaged through counsel — to be appointed)

| Decision | Ref | Blocks today |
|---|---|---|
| Verify each crisis resource from its authoritative source; which Ontario/Québec resources to list (none is invented) | M0 C10 | `safety_resources` gate and checks |
| The official **French name of 9-8-8** | M11-D carry | `french_names` check |
| Drinking-age statutes, values and effective dates (a statute reviewer may be the same or another person) | M11-C | `drinking_age` check |
| Indigenous terminology (`identityTwoSpirit`) | M11-D carry | Public release |
| Privacy/legal review of the six trusted-contact and check-in texts (with counsel) | M11-D carry | Public release |

### Product owner (decisions already made, and those still yours)

Made: Ontario first, Québec second · D-5/D-6 (Safety Lead only, ungranted) · CR-054 (28 category names) · the export
architecture. Still yours: who is appointed to each role above · named approvers for each release gate · support
staffing incl. French-capable support (gate 8) · operational sign-off approver (gate 10) · Play Console and Apple
Developer accounts and self-certifications.

## 4. What we ask for, and the form we need answers in

For **every** decision, please give us:

1. **Named ownership** — the person (not only the firm or role) who makes and stands behind the decision, and, where a
   role is to be filled (Privacy Officer, Legal Contact, Trust & Safety reviewer, gate approvers), the person who
   accepts it.
2. **A written decision** — not a call note: a document we can cite by reference.
3. **Authoritative citations** — the statute, regulation, regulator guidance or official source relied on (for crisis
   resources and the 9-8-8 French name: the operator's or government's own published source).
4. **Effective dates** — when the value or rule takes effect, and when it should be reviewed.
5. The value itself and the jurisdiction(s) it applies to.

We load each answer as versioned policy data carrying that reference; the readiness report and the compliance matrix
then show it clearing. **Nothing we built treats a synthetic test result as a legal value, a retention period or an
approval.**
