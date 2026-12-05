# Twinnin — Ontario and Québec fact sheets for counsel (M11-C, 2026-11-20)

**For counsel and the qualified Trust & Safety reviewer engaged through counsel.** Ontario first, Québec second —
both **launch candidates, not approved jurisdictions**. These sheets state what the app does, what data it holds and
what is still open. **They state no legal requirement and choose no value**; every jurisdiction value now in the
system is a **DEV fixture** (`policy.versions.provenance = dev_fixture`), never a legal finding. Live gate status:
`M11C-Readiness-Report.md`. Privacy detail: `M11B-Counsel-Fact-Pack.md` and the decision register.

## Shared facts (both provinces)

* **Product:** an 18+ dating app (en-CA, fr-CA). People play short games; a mutual "keep talking" opens chat,
  voice/video calls (end-to-end encrypted; no recording, no transcription) and date planning.
* **Age eligibility today:** declared date of birth, evaluated server-side against the jurisdiction's policy; an
  ineligible account is inert and invisible. **No biometric method** in onboarding (CR-027). Platform age signals
  (Google Play Age Signals / Apple Declared Age Range) — boundary built, **no native integration**; an unavailable
  signal is never treated as negative. Our own rule is 18+; a provincial minimum is a policy value counsel supplies.
* **Release gates:** 10 per jurisdiction; a gate counts only with a **named, appointed approver**, evidence and a
  validity date, and goes stale on expiry, approver revocation or a newer policy. **0/10 recorded** for both.
* **Location:** a coarse ~3 km cell for discovery, no exact coordinate, no history; a counterparty sees a distance band only.
* **Drinking age (date planning):** an option at a venue that serves alcohol is gated by the **venue's** jurisdiction
  for **both** participants, computed for the date of the date; the refusal never names who is too young. Values are
  **fixtures** today; verification requires a named reviewer, the statute as source, and an effective date.
* **Crisis resources:** shown offline, never gated. Today only **national** rows (9-1-1, 9-8-8), both
  `cited_unverified`; the **9-8-8 French name is empty** (the operator's page could not be read by an automated check;
  never invented). **No provincial resource is recorded**, and none will be invented to fill the table.
* **Terms of service / privacy notice:** **none exists.** Counsel drafts; we supply the data-practice facts below.
* **App-store declarations (not started):** Google Play — Restrict Minor Access and Child Safety Standards
  self-certification (rule 68: a platform requirement, not statute); Apple — age-rating questionnaire. Facts for both:
  dating; user-to-user chat and calls; user-generated profile text and photos (human-reviewed before visibility);
  in-app reporting and blocking; intensity levels in games capped by the stricter of both people's settings and
  jurisdictions; no in-app purchases in beta.

## Ontario (CA-ON) — first

| Topic | Fact today | Question for counsel / reviewer |
|---|---|---|
| Policy in force | A **DEV fixture** version (published by the test suite) | Ontario's real values: age floor, content ceiling, required locales |
| Age eligibility | Declared DOB; non-biometric | **L1:** is DOB + account verification + platform signals sufficient in Ontario? |
| Drinking age | Fixture row | Statute, value and effective date — by a named reviewer |
| Privacy | Inventory and register prepared (M11-B) | Ontario privacy assessment scope; retention periods (C16) |
| Locales | en-CA and fr-CA complete (fr-CA by product-owner editorial approval) | Any French-language expectation for Ontario users |
| Crisis resources | National rows only, unverified | Which Ontario resources to list; verification by the engaged reviewer |
| Terms / notice | None | Drafting |

## Québec (CA-QC) — second

| Topic | Fact today | Question for counsel / reviewer |
|---|---|---|
| Policy in force | **None** — no Québec account can become eligible; this stays **blocking** until authoritative values and approvals exist | Québec's values: age floor, content ceiling, required locales |
| Age eligibility | Declared DOB; non-biometric | **L1** for Québec |
| Drinking age | Fixture row | Statute, value and effective date — by a named reviewer |
| Privacy | Law 25 obligations recorded as open (M0 C5): PIA, privacy officer, consent, portability, breach notification | Law 25 **PIA** (including every cross-border transfer — C17 and CR-053); privacy officer; consent wording for sensitive categories |
| Language | fr-CA complete by **product-owner editorial approval** (not linguistic certification) | **French-language obligations** for the app, store listing, terms and support |
| Support | Help & support built; staffing unassigned | French-capable support coverage |
| Crisis resources | National rows only, unverified; 9-8-8 French name empty | Which Québec resources to list; the official French names |
| Terms / notice | None | Drafting, incl. French versions |

## What we need back, in a form we load as data

Per province: policy values with an **authority reference** (a version is marked `authoritative` only with one) · the
L1 opinion · drinking-age statute, value and effective date · the crisis resources to list, each with an https source,
check date, effective and review dates · the people appointed to approve gates and to verify resources and drinking
ages (each a named appointment with a decision reference) · terms and privacy notice texts.
