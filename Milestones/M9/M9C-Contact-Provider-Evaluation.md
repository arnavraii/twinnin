# Trusted-contact delivery — Twilio (SMS) + Twilio SendGrid (email) evaluation

**Status: EVALUATION ONLY (2026-11-18). No account, no number, no key, no integration, no
C17 entry made active.** Requested by the product owner at M9-C approval: "Evaluate Twilio
specifically for transactional SMS + email (SendGrid), including Canada/US delivery,
privacy/DPA, data routing, sender requirements and cost before integration." Production
trusted-contact escalation stays **fail-closed** until this is decided and registered (rule 82
footnote; `M9C-Checkpoint.md` §4.2). The DEV outbox remains evidence only.

Figures below were read on 2026-11-18 from the sources listed in §7. **Third-party figures
are marked; none of them may be quoted as Twilio's own until confirmed on Twilio's pages or
in writing.**

## 1. What would be sent

At most **three messages per check-in**, and only when the person did not answer in time:
the alert, then — after "I'm OK" — a resolution. Content is the approved neutral sentence
with the sender's chosen name, and **optionally** the date's time and the venue name and
address, if the person chose to share them. Never the counterparty, never a location
coordinate. Recipient: **a third party who is not a Twinnin user** and who has not
themselves consented to receive anything.

## 2. Data routing and residency

| | Twilio Programmable Messaging | Twilio SendGrid |
|---|---|---|
| Regions | **US1 (default), IE1, AU1. No Canadian region.** | **Global (US) or EU data residency. No Canadian region.** |
| Regional caveat | Twilio states it does **not guarantee** all data stays in the selected region during the Regions rollout; IE1 outbound messaging is a **private pilot** without Messaging Services. A third-party reading of Twilio's sub-processor terms says **non-content account/usage data is processed in the US regardless** — *unverified, needs the DPA*. | EU residency needs a **new EU-locked subuser**, the EU endpoint and an EU IP; parent accounts default to global. Twilio states some processing (e.g. retrieval) may leave the region. |
| Practical result for Twinnin | **US processing.** IE1 is not a residency improvement for Canadians, only a different foreign country. | **US processing** (EU likewise not an improvement). |

**Consequence (rule 13):** the contact's phone number or email, the sender's chosen name, and
— if shared — the date's time and venue would be **transferred out of Canada and out of
Québec**. This needs a **C17 entry** and, for Québec users, a **Law 25 transfer assessment**
before it is a dependency. Canadian storage of the rest of the system does not change this.

## 3. Sender requirements (US and Canada)

- **Recommended sender: one verified toll-free number** covering both countries. Twilio
  states that since **2024-01-31**, SMS from unverified or pending toll-free numbers is
  **blocked across the US and Canada**. Verification describes the use case and **the
  opt-in process** — see §5.1, which is the main risk.
- **US local (10DLC)** is the alternative: brand + campaign registration with one-time and
  monthly fees and a tax ID (third-party figures: brand $4.50–$46 one-time, campaign $15
  vetting + ~$1.50–$10/month). Not recommended for a single low-volume use case.
- **Opt-out keywords** (STOP etc.) are honoured by the carrier/Twilio layer; a contact who
  replies STOP will **block later alerts from that number**. The product already records an
  undelivered alert as **not notified** — the person would need to be told their contact
  cannot be reached (copy not yet designed).
- **Email:** an authenticated sending domain (SPF, DKIM, DMARC) on a Twinnin-controlled
  subdomain; dedicated vs shared IP is a volume question, not needed at this scale.
- **French content:** accented characters can force SMS out of the GSM-7 alphabet into UCS-2
  (70 characters per segment), so a fr-CA alert with a venue may cost 2–3 segments. To be
  measured against the real templates before pricing is fixed.

## 4. Cost (indicative only)

| Item | Figure | Source quality |
|---|---|---|
| US SMS base | **$0.0083 / segment** | Twilio US pricing page |
| Canada SMS base | **not confirmed** — Twilio's Canada page lists carrier fees "in addition"; base rate not captured | must read the live page |
| Canadian carrier fees | ~$0.0064–$0.0087 / segment (Bell/Virgin $0.0087 per Twilio snippet) | partly Twilio, partly third-party |
| US carrier fees | ~$0.0035–$0.005 / segment | third-party |
| SendGrid | Free tier now reported as a **60-day trial** (100/day); Essentials ~**$19.95/month** for 50k | third-party, conflicting |

Alerts happen only when someone misses a check-in, so volume is small and **fixed monthly
fees dominate**. Rough envelope at 1,000 alerts/month (+ resolutions, 2 segments each):
**~$30–$40/month SMS** before number rental, **~$20/month email** — to be recomputed from
Twilio's own pages and real segment counts before any commitment.

## 5. Open questions — none answered, none may be reported as answered without written evidence

1. **Recipient consent for a third party.** Toll-free verification asks how recipients opted
   in. Our contact did **not** opt in; the user named them. Will Twilio/carriers approve a
   safety alert to a user-nominated contact, and must the contact **confirm once** (a reply
   or link) before a check-in can name them? A confirmation step is a **product change**
   (it tells the contact a check-in exists in advance) and would need a CR.
2. **Is the alert a commercial electronic message under CASL?** Our reading is that a safety
   alert with no commercial content is not, but this is **counsel's question**, not ours —
   and the US equivalents (TCPA for SMS) likewise.
3. **DPA:** Twilio's Data Protection Addendum and sub-processor list — whether message bodies
   and recipient numbers are retained, for how long, and whether deletion can be requested
   per message; where non-content data is processed (§2 third-party claim).
4. **Retention of message logs** in the Twilio console and SendGrid activity feed, and
   whether **body redaction** is available (our purge after the hold must not be undone by a
   vendor log).
5. **Law 25:** transfer assessment for Québec users; **C17** entries for both services.
6. **Logging:** Twilio status callbacks would carry the recipient number — the callback
   handler must be under rule 50's deny list before it exists.

## 6. Recommendation

**Twilio is technically adequate for both channels in both countries**, via one **verified
toll-free number** for SMS and an **authenticated SendGrid subdomain** for email, processed in
**US1 / global**. It is **not yet approvable**: questions 1, 3 and 5 are blocking, and
question 1 may require a product change. Proposed order: (a) read the DPA and sub-processor
list and get written answers to 3–4; (b) counsel on 2 and the Law 25 assessment; (c) a
toll-free verification **pre-check** on the use-case wording, no number purchased; (d) only
then a C17 entry and a DEV integration behind the existing `ContactNotifier` interface, which
stays fail-closed in production until (a)–(c) are complete.

## 7. Sources (read 2026-11-18)

- Twilio SMS pricing — US: https://www.twilio.com/en-us/sms/pricing/us · Canada: https://www.twilio.com/en-us/sms/pricing/ca
- Twilio Regions: https://www.twilio.com/docs/global-infrastructure/understanding-twilio-regions · https://www.twilio.com/docs/global-infrastructure
- Toll-free verification: https://support.twilio.com/hc/en-us/articles/20212966914075-Toll-Free-Verification-and-Developers-Navigating-the-New-Restrictions
- SendGrid EU data residency: https://www.twilio.com/docs/sendgrid/data-residency/locations-eu · https://www.twilio.com/docs/sendgrid/data-residency/faq
- Third-party (unverified): https://getkanal.com/blog/twilio-sms-pricing · https://dev.to/preecha/twilio-sms-api-cost-complete-pricing-breakdown-for-2026-1k25 · https://conductatlas.com/platform/twilio/twilio-sub-processors/residual-us-processing-for-regional-twilio-customers/ · https://costbench.com/software/email-api/sendgrid/free-plan/
