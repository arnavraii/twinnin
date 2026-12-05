# M9 — Options paper for the three blocking decisions

**Status:** FOR DECISION. No implementation has begun; no account, API key or dependency
has been created. Prepared 2026-11-15 against Milestones v2.4 §M9, FDD 5.12 / A5 / B4,
M1 DT-01…DT-19 and BK-01…BK-04.

---

## D-M9-01 — Venue source

Our model is unusual and it drives this decision more than price does: **discovery is by a
user-chosen area, there is no persistent exact user coordinate, and none may be introduced**
(rule 43). A provider that requires the user's precise position to return useful results is
not merely expensive — it is incompatible with the architecture.

| | **Manual DEV seed** | **Google Places (New)** | **Foursquare** | **OpenStreetMap** |
|---|---|---|---|---|
| CA + US coverage | Whatever we author | Best in class, both countries | Strong urban, thinner rural | Good urban, uneven rural; varies by contributor density |
| Venue/category quality | Exactly what we choose | Rich, well-normalised categories | Good categories; venue-centric heritage | Inconsistent tagging; no normalised category set |
| Hours / address / photos | As authored | Hours, address, photos (photos at the dearest SKU) | Hours and address; photos limited | Address usually; hours patchy; photos rare |
| Price / free allowance | Free | Per-SKU monthly free allowances, then **$32–40 per 1,000** for Text/Nearby Search depending on fields; **field masks raise the SKU** — adding `rating` or reviews moves a call up a tier | Hosted API: sources disagree (500 vs 10,000 free Pro calls); **FSQ OS Places dataset is Apache-2.0 and free** | Free; self-host or use a hosted mirror |
| Implementation complexity | Lowest | Low — mature REST, well-documented | Low–medium | **Highest** — Overpass/Nominatim querying, or we host the data ourselves |
| Licensing / caching | Ours | **Caching heavily restricted**; place ids cacheable, content generally not; attribution required | Hosted API: ID-only caching per third-party sources; **OS dataset: Apache-2.0 with NOTICE attribution, redistributable** | **ODbL** — share-alike; attribution required; derived-database obligations need legal review |
| Privacy / C17 | **No entry — no third party** | New subprocessor; queries reveal area of interest | New subprocessor | Self-hosted: **no subprocessor**; hosted mirror: one |
| Needs exact user coordinates? | No | **No** — text/area search accepts a region or bias | No | No |
| Fits our model? | Yes | Yes | Yes | Yes |

**Recommendations**

1. **DEV: manual seed data.** It costs nothing, adds no subprocessor, keeps M9 implementable
   today, and lets us author the awkward cases deliberately — a venue in a 19-province, a
   venue in a 21-state, a cross-border pair, a venue with no hours. A real provider would
   make those cases hard to reproduce rather than easy.
2. **Production MVP: Google Places (New).** Coverage in both countries is the requirement
   MVP cannot compromise on, and ours is a low-volume, user-initiated search — a handful of
   calls per date plan, not per keystroke. Cost is controlled by **field masks**: request
   Essentials/Pro fields only, never ratings or reviews, which we have no use for. The
   **caching restriction is the real constraint**, and it is survivable because our schema
   already stores a `venue_ref` and a name rather than a venue record.
3. **Fallback: Foursquare OS Places (Apache-2.0).** Free, redistributable with attribution,
   and self-hostable — which makes it the right answer if Google's cost or caching terms
   become unacceptable, at the cost of thinner rural coverage. **OSM is the second fallback**
   and is held back by ODbL share-alike, which needs legal review before it touches a
   commercial product.

**Not done, deliberately:** no account created, no key issued, no dependency added. A venue
provider is a **C17 register entry before it is a dependency**, and the figures above are
third-party summaries — Google's and Foursquare's own current terms must be read before
anything is signed.

---

## D-M9-02 — Drinking age as policy data

**The intended model is confirmed: policy rows, never application logic** (rule 7). There is
no national minimum in either country — Canadian provinces and territories set their own, and
the US figure is federal only in effect, via highway funding.

**The assumption in the brief is consistent with every source found, and is NOT yet verified
against primary law.** That distinction matters more than the numbers, so it is stated first:

| Claim | Status |
|---|---|
| US states + DC: **21** | **Consistent and well-evidenced.** 23 U.S.C. § 158 penalises states permitting purchase under 21; all 50 states and DC complied by 1988; upheld in *South Dakota v. Dole* (1987) |
| AB, MB, QC: **18** | **Consistent across sources, primary statute not yet cited** |
| Rest of Canada: **19** | **Consistent across sources, primary statute not yet cited** |

**What I could NOT verify, and will not assert:** the best Canadian sources reached were the
**CCSA** (a non-profit, document dated 2017) and a **Health Canada page archived in 2006**.
Neither is a current primary statute. The authoritative source is **each province's or
territory's own liquor legislation**, and thirteen citations are needed — one per jurisdiction.
**I have not invented values and have not filled the gaps from memory.**

**One real correction to the brief's wording:** the US figure is a **purchase and public
possession** age, not a consumption age — most states permit under-21 consumption in some
circumstances. For our purpose (offering an alcohol-oriented date type at a venue) the
purchase age is the correct value, so the number stands, but the column should be named for
what it is.

**One scope question:** if any **US territory** is ever in scope, 21 is wrong — Puerto Rico
and the US Virgin Islands are 18. M0 limits the launch to Canada and US states, so this is a
note, not a defect.

**Required columns** per jurisdiction: `jurisdiction_code`, `minimum_purchase_age`,
`authoritative_source` (statute name, section, URL), `effective_date` where the statute gives
one, `source_checked_at`, and `checked_by`.

### Versioning without rewriting history

The same pattern M5 already uses for every policy-derived decision (rule 45): **the decision
records the policy version that produced it.**

* `policy.drinking_age` is **append-only**, with `valid_from` and a null-terminated
  `valid_to`. A change inserts a row; it never updates one.
* The resolver returns the row in force **at a given instant**, defaulting to now.
* **A date plan option stores the policy version id and the age that was applied at the
  moment it was gated**, exactly as assurance outcomes store theirs. A confirmed plan is
  therefore a historical record of a decision made under a rule that was in force, and a
  later statutory change cannot retroactively alter it.
* Re-gating is explicit and deliberate: if a province changes its age, **future** options are
  gated by the new row; existing confirmed plans are untouched. Whether an unconfirmed plan
  is re-evaluated is a product decision, and the recommendation is **yes, at confirmation
  time**, because confirmation is the moment the product asserts the plan is lawful.

---

## D-M9-03 — Missed safety check-in

**Assumption honoured throughout: no automatic contact with police or emergency services.**
Every option below ends with a human deciding, never an automated call.

### A — Reminder only

* **Timeline:** check-in due at T → reminder notification at T → second reminder at T+15m →
  nothing further. State: `scheduled → due → acknowledged | expired`.
* **Configured beforehand:** a check-in time. Nothing else.
* **Trusted contact receives:** nothing.
* **False alarm:** no concept of one.
* **Location/privacy:** no new data; nothing leaves the account.
* **Offline:** reminder arrives late; no consequence either way.
* **Abuse risk:** none added.
* **Accessibility:** trivial — one notification, one control.
* **Trade-off:** it is honest about doing nothing, and it will disappoint anyone who
  believed the feature was a safety net. **A safety feature that implies more than it does is
  the dangerous option**, and this is the one that implies least.

### B — Reminder → grace period → trusted-contact notification *(recommended)*

* **Timeline:** check-in due at T → reminder at T → **grace period (default 30m, user-set)**
  → at T+grace, the **user-selected trusted contact** is notified. State:
  `scheduled → due → grace → notified | acknowledged | cancelled`.
* **Configured beforehand:** check-in time, grace length, **which trusted contact** (opt-in,
  per plan, re-confirmed each time — never a standing permission), and **exactly which plan
  details are shared** (FDD 5.13: only user-approved details).
* **Trusted contact receives:** what the user approved and no more — typically that the
  person had a date, the venue name and time, and that a check-in was missed. **Never the
  counterparty's profile, photo or contact details**, which belong to someone who did not
  consent to this.
* **False alarm:** one tap to check in, available from the notification and the plan surface,
  **before and after** the contact is notified; a cancellation after the fact sends a
  follow-up saying so, because leaving a worried contact uninformed is its own harm.
* **Location/privacy:** **no coordinates** — the venue is already a user-chosen public place,
  and a live location would be new persistent location data that rule 43 forbids.
* **Offline:** the check-in is **server-scheduled**, so a dead phone is indistinguishable from
  a person in trouble. The grace period exists precisely for that, and the copy to the contact
  must say *"did not check in"* rather than implying anything happened.
* **Abuse risk:** the notification could be used to harass a third party. Mitigated by the
  contact being chosen per plan, by rate limits, and by the contact being told who set it.
* **Accessibility:** two surfaces, both plain text, no time-pressured interaction beyond the
  grace period, which is user-set.
* **Trade-off:** the only option that does something, while keeping every escalation in human
  hands.

### C — Multi-stage escalation

* **Timeline:** T reminder → T+15m second reminder → T+30m trusted contact → T+60m second
  contact → T+90m in-app crisis resources surfaced. State machine as B plus `escalated_2`,
  `resources_shown`.
* **Everything else** as B, plus: a second contact to configure, more copy to localise, more
  states to test, and a longer window in which a false alarm compounds.
* **Trade-off:** more apparent safety, materially more surface, and **a stronger implication
  of monitoring that we cannot honour** — nobody at Twinnin is watching. Without an operations
  function behind it (M10 at the earliest), the extra stages mostly generate alarm.

**Recommendation: B.** It is the smallest design that is actually useful, it keeps every
escalation with a human, it introduces **no new location data**, and it does not imply
monitoring that does not exist. C becomes reconsiderable once M10 gives us an operations
function; A is the right answer only if trusted-contact notification is cut entirely.

**Binding regardless of choice:** safety functionality is **never paywalled** (rule: M0 A6),
and the check-in resolves in **the user's own timezone and locale** (FDD A7).

---

## M9 decomposition — three sub-gates

Scope is unchanged; this is sequencing. The split follows the dependency order: nothing in a
later slice is needed to prove an earlier one.

### M9-A — Core plan, votes and gating

* **Included:** plan / option / vote domain on the existing 0007 tables (RLS and grants
  reviewed, which they have never been); propose, counter, add option, vote, confirm, cancel;
  **confirmation computed server-side from votes**; date types; **drinking-age policy table,
  resolver and per-option gating against the venue's jurisdiction for both users**;
  cross-border notice; DT-01…DT-13, DT-19; the Connection entry point.
* **Depends on:** D-M9-02 only.
* **Evidence:** SQL suite for the vote/confirm state machine including the gating negatives;
  hosted two-user E2E (propose → counter → vote → confirm → cancel); device run showing the
  gate withholding an alcohol type from an 18–20 pair at a US venue, and the cross-border
  notice blocking confirmation.

### M9-B — Venue suggestions and booking

* **Included:** venue search over the chosen source, venue detail, prices in the **venue's**
  currency with no conversion; booking state model, `BookingProvider` interface, deep-link
  handoff; BK-01…BK-04; DT-15.
* **Depends on:** M9-A; D-M9-01; a C17 entry if a third-party source is used.
* **Evidence:** hosted suite proving **booking status is independent of plan status** and
  that no surface claims a reservation without provider confirmation; a device run of the
  deep-link handoff and of *booking unavailable here* leaving the plan standing.

### M9-C — Calendar, safety and post-date

* **Included:** add-to-calendar, reminders, trusted-contact share, safety check-in,
  post-date feedback; DT-14, DT-16, DT-17, DT-18; the date notification classes.
* **Depends on:** M9-A; D-M9-03; M8-C's notification machinery (built and proven).
* **Evidence:** SQL suite for check-in state transitions including cancellation after
  notification; hosted proof that reminders and check-ins resolve in **each participant's own
  stored timezone**; device run of a reminder and a missed check-in; a negative proving the
  trusted contact receives **only** approved details and never the counterparty's identity.

**Why this order:** M9-A alone satisfies the milestone's exit criterion — *date plan E2E
passes* — and is the slice carrying the legal gating. M9-B is the only slice with an external
dependency and can therefore slip without blocking the gate. M9-C is additive and depends on
a safety decision that should not be rushed to keep a schedule.

---

## Invariants carried into every slice

Confirmation **server-computed from votes** · booking status **separate** from plan status ·
**never** a claim that a reservation exists without provider confirmation · drinking-age
gating by **venue jurisdiction, for both users** · the cross-border notice gives **travel
information, not admissibility or legal advice** · **no persistent exact coordinates and no
location history** · venue prices in the **venue's currency with no in-app FX** · **safety
functionality never paywalled** · all date and time behaviour resolved in **each
participant's own timezone and locale**.
