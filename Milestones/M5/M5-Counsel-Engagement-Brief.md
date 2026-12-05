# Engagement Brief — Privacy, Age Assurance and Biometric Compliance

**Prepared for:** external counsel (Canada + United States privacy / technology)
**Prepared by:** Twinnin (working name), product owner
**Date:** 2026-10-31

---

## 1. What we are asking for

We are building a mobile dating application for adults (18+) launching in **Canada and the
United States**. The platform architecture is complete and the backend is built; it holds
jurisdictional rules **as configuration data rather than code**, so your findings can be
entered as values without software changes.

We need four deliverables, set out in §4. **We are asking for specific, operational
answers we can configure** — ages, permitted methods, retention periods, required
notices — rather than a general compliance memorandum.

**Timing:** these findings gate our next development milestone. The biometric opinion
(§4.2) additionally gates our selection of an age-assurance vendor, which we have
deliberately not done pending your advice.

---

## 2. The product, in the detail that matters legally

| | |
|---|---|
| Users | Adults only, **18+ everywhere**, with no jurisdictional variation in the floor |
| Markets | **Canada:** all provinces and territories. **United States:** all 50 states plus DC |
| Languages | English (Canadian and US) and **Quebec French**, which is treated as mandatory rather than optional |
| Core activity | Two users play short structured two-player games and receive a compatibility result derived from their answers |
| Data collected | Profile data, interest tags, intimate preference answers, coarse location, age-assurance outcome, in-app messages, date plans |
| Monetisation | Subscription, dual CAD/USD |
| Content | Escalating intimacy levels. The most explicit tier is modelled but **deliberately unauthored and unshippable** at launch |

**Two characteristics that distinguish this from a typical consumer app:**

1. **The answer data is intimate.** Users answer questions about attraction and
   preferences. We treat this as sensitive personal information throughout.
2. **Age assurance is mandatory before any interaction.** An unverified account exists but
   is inert and invisible — no discovery, matching, messaging or play.

---

## 3. Design decisions already made, so you can advise against facts

These are implemented, not aspirational. Please tell us where any is **insufficient** or
**unnecessary**.

| Decision | Detail |
|---|---|
| **Data residency** | Primary database, authentication, object storage **and backups** are in **Canada (`ca-central-1`)**, verified |
| **Cross-border processing** | Platform **operational logs are processed in the EU**, and platform telemetry outside Canada, under the vendor's DPA and Standard Contractual Clauses. We enforce in code that logs contain **no personal data** |
| **Location minimization** | **No exact user coordinate is ever stored, and no location history exists.** Location is held as a coarsened cell (~3 km) and only a *banded* distance is ever shown |
| **Age-assurance artefacts** | Biometric templates, facial images, liveness captures and identity-document images are **never stored in our database or its backups**. We retain only a non-reversible pass/fail result, the method class, the consent record and an audit entry |
| **Consent** | Recorded **before** any biometric capture. Withdrawal is always possible and is never blocked |
| **Audit** | Verification changes, consent, policy edits, deletions and destructions are durable database records written atomically with the change, append-only |
| **Jurisdictional rules as data** | Age floors, drinking ages, content ceilings, permitted assurance methods, required languages and retention periods are database rows, versioned with effective dates, and every decision records the policy version that produced it |

---

## 4. The four deliverables

### 4.1 United States age-verification matrix

Several US states have enacted age-verification requirements affecting adult-oriented
online services. We need a **state-by-state determination**:

1. Does this product — an 18+ dating application with escalating intimacy content, no
   pornographic material — fall within each state's age-verification statute?
2. Where it does: **which verification methods are legally sufficient**, and which are
   expressly permitted or prohibited?
3. What notice, record-keeping or reporting obligations attach?
4. What is the liability exposure for getting the determination wrong?

**Deliverable format:** a table keyed by state → applies (yes/no/uncertain) → permitted
methods → prohibited methods → notes.

### 4.2 Biometric opinion — **the item that gates our vendor selection**

We have **not selected an age-assurance vendor** and will not until this is answered.

1. Does **facial age estimation** — which infers an age range without identifying the
   person — constitute a biometric identifier under **Illinois BIPA (740 ILCS 14)**,
   **Texas CUBI**, **Washington HB 1493**, and comparable regimes? Does the answer change
   if the image is discarded immediately and never leaves the vendor?
2. Same question for **face-to-document matching**.
3. What **notice and consent** must be obtained, in what form, and must it be retained?
4. What **destruction schedules** apply, and when does the clock start?
5. **Is it advisable to offer biometric methods at all in Illinois and Texas**, or should
   those jurisdictions be configured to non-biometric methods only?
6. Does our design — artefacts held **only** by the vendor, never entering our database or
   backups, with contractual destruction confirmation — materially reduce exposure? Is
   there a safer arrangement?
7. What must appear in the **vendor contract** to make this defensible?

**Deliverable format:** an opinion, plus a per-jurisdiction permitted/prohibited method
list we can configure.

### 4.3 Quebec Law 25, PIPEDA and US state privacy rights

1. **Law 25:** is a privacy impact assessment required for this product, and for the
   transfer of personal information **outside Quebec**? Note that our primary region is in
   Ontario, so Canadian hosting does not by itself resolve a Quebec transfer question.
   What must the PIA cover, and can you prepare or review it?
2. **Law 25 biometrics:** confirm the express-consent and disclosure obligations, including
   any requirement to notify the Commission d'accès à l'information.
3. **PIPEDA:** accountability for transfers to third parties for processing; what our
   privacy notice must say about the EU log processing described in §3.
4. **US state privacy statutes:** which apply at our scale; what rights we must honour
   (access, deletion, correction, opt-out); what our notices must contain; whether any
   state treats our intimate answer data as **sensitive data** requiring opt-in consent.
5. **Breach notification** obligations and timelines across all applicable regimes.

### 4.4 Retention and deletion schedule — **we need numbers**

Our system refuses to delete anything on a guessed schedule: where a retention period is
not configured, the deletion job **fails rather than assuming a default**. We therefore
need actual periods.

For each jurisdiction, the retention period and lawful basis for:

| Data category | Our question |
|---|---|
| Abandoned unverified accounts | How long may we keep an account that never completed age assurance? |
| Age-assurance **result** (pass/fail + method) | How long must we keep it, and how long *may* we? |
| Age-assurance **artefacts** | Maximum retention and destruction deadline |
| Audit records | Minimum retention for compliance evidence |
| Profile data after account deletion | |
| Messages and intimate answer data | |
| Coarse location | |
| Safety and abuse investigation records | |
| Operational logs | |

**Deliverable format:** a table of jurisdiction × category × period × lawful basis.

---

## 5. Five specific questions with direct engineering consequences

These change what we build. Short answers are fine.

1. **Does withdrawal of biometric consent require revoking an already-completed
   verification**, or may we rely on the earlier result? Our system currently revokes by
   default wherever the answer is unknown, as the more protective option. This is
   configurable per jurisdiction.

2. **Is a 7-day point-in-time-recovery window on our primary database compatible with
   deletion rights and destruction obligations?** For up to 7 days after deletion, data
   remains restorable. Biometric artefacts are excluded from that backup set by design;
   profile and message data are not.

3. **Is EU processing of operational logs acceptable** under Law 25 and PIPEDA, given the
   vendor's DPA and SCCs and our enforced rule that logs contain no personal data? What
   must our privacy notice disclose about it?

4. **Does a ~3 km coarsened location cell, with only banded distances displayed, satisfy
   data-minimization expectations** for a dating product? Is a different granularity
   advisable on safety grounds?

5. **What is the minimum defensible age-assurance method** for a jurisdiction with no
   specific statute — is self-declaration plus payment-card signal sufficient, or should we
   require a document or database check everywhere?

---

## 6. Scope, and what we are not asking for

**In scope:** the four deliverables in §4 and the questions in §5.

**Not in scope at this stage:** drafting terms of service or the privacy notice (we will
engage separately once §4 is answered); trademark clearance (separate); employment or
corporate matters.

**Please advise on:** whether this is best handled by a single firm across both countries
or by Canadian and US counsel working in parallel, and your estimated timeline. **Our
planning assumption is four to eight weeks**, and the biometric opinion is the most
time-critical element because it blocks a vendor decision.

---

## 7. What we can provide

On request: the technical architecture document, the data-flow and data-category
inventory, the cross-border processing register, the written threat model, and the
jurisdiction policy schema showing exactly which values your findings would populate.

We are happy to answer technical questions directly — the system was built so that
jurisdictional rules are data, specifically so that legal findings can be applied without
re-engineering.
