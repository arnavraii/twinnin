# Twinnin — monetization: approved direction and architecture design (DRAFT, 2026-11-20)

**A design for a SEPARATE milestone after M11 readiness. Nothing here is built, integrated, priced or sold.** The pricing/
packaging gate is **not opened** by this document; no SKU, store product, price, offer or billing integration exists or
is created. It records the product owner's direction and proposes how to build on what M10-A already provides, so the
milestone can start from a reviewed design rather than from scratch.

## 1. Approved commercial direction (product owner, 2026-11-20)

1. **One** monthly, auto-renewing subscription.
2. **Optional paid Profile Boosts** (bought separately; usable with or without the subscription).
3. **No additional subscription tiers.**
4. **Never paywalled:** safety (block, report, safety resources, check-in, trusted contact), Help & support, reporting,
   appeals and data rights.
5. **Every price, offer and Boost setting is centrally configurable.** Changing any of them is a data change, never a
   client release.

**Not approved:** every price (the previously proposed figures remain unapproved), which capabilities the subscription
includes, Boost duration/effect, trials or introductory offers, regional availability.

## 2. What already exists (M10-A, `0075`) and what it guarantees

* `policy.capabilities` with **`never_gated`**. The protected set (block, report, safety resources, check-in, trusted
  share, account access, data rights, basic connection messaging) **cannot** be gated, by trigger.
* `policy.entitlements` / `policy.entitlement_capabilities` **ship empty**. An entitlement is an opaque key. A protected
  capability cannot be attached to one, also enforced by trigger.
* `app.entitlement_grants` (source `store` / `promotion` / `support` / `dev_fixture`, time-bounded, revocable with a
  reason, audited). **`store` is locked by a constraint** until the storefront gate.
* `app.capability_allowed` resolves server-side with a reason; the client has **no "may I?" method** (rule 6).
* `safety_never_paywalled.sh` (CI) and the M11-A rule that **restriction capabilities never enter the entitlement
  catalogue**. Experiment flags may never decide pricing or entitlement (`flags_never_decide.sh`).

Monetization adds products on top. **It changes none of these guarantees.**

## 3. Proposed architecture

### 3.1 The subscription

* **One entitlement** (e.g. `subscription.monthly`, opaque key), mapped to the capabilities the owner approves.
  Candidates come only from gateable capabilities; protected ones are refused by trigger.
* **Granted only from verified store state.** Unlocking the `store` source is a migration with its own CR. The grant's
  `ends_at` follows the store's current expiry. Renewal, cancellation, grace period, billing retry, refund and
  revocation all arrive as **server-to-server store notifications**. A client report of a purchase is never trusted
  (rule 6).
* **Cancellation and management** go through the store's own subscription-management page, linked from the app. The
  app never builds its own cancellation flow for store subscriptions.

### 3.2 Profile Boosts (consumable)

* **A balance and activations, not an entitlement.** Proposed tables:
  * `app.boost_ledger`: append-only credits and debits, each with its source (store purchase / promotion / support /
    refund reversal). The balance is computed, never stored.
  * `app.boost_activations`: one row per use, with person, start, end and the settings version applied.
* **What a Boost does is policy data.** A versioned `policy.boost_settings` row holds duration, ranking effect bounds,
  cooldown, a per-viewer exposure cap and per-jurisdiction availability, and every activation records the version that
  applied (rule 45).
* **A Boost changes ORDER only, among people who could already see each other.** It never overrides eligibility,
  blocks, restrictions, a suspended jurisdiction, either person's preferences (age, distance, gender), discovery
  visibility, the 20-candidate limit, or intensity ceilings. Proposed enforcement:
  * it is applied **after** `app.pair_discoverable`;
  * a SQL suite proves a Boost never makes a non-discoverable pair discoverable, with a positive control.
* **Disclosure** is a counsel item: whether other people are told a profile is boosted.
* A person who is restricted, ineligible or in a suspended jurisdiction cannot **activate** a Boost. What happens to an
  unused balance is a decision (§6).

### 3.3 Central configuration: prices and offers

* **The store consoles hold the prices.** Apple and Google charge the price configured for each product and country.
  The app always **displays the store-localized price it receives from the store SDK**, never a price string of ours,
  so it cannot show one price and charge another.
* **Twinnin's configuration is versioned policy data:**
  * `policy.store_products`: store product id → entitlement or Boost quantity, platform, availability per
    jurisdiction, active window.
  * `policy.offers`: which approved offer is shown, where and when. Optional, and only if offers are approved.
* Turning a product off in a jurisdiction is a data change, so a suspended jurisdiction (CR-055) sells nothing.

### 3.4 Store integration (server-side)

* **Apple:** StoreKit 2 on the device, then the **App Store Server API** to verify transactions, and **App Store Server
  Notifications V2** for renewals, refunds and revocations.
* **Google:** Play Billing Library on the device, then the **Play Developer API** to verify purchase tokens, and
  **Real-time Developer Notifications** for subscription state.
* **Credentials:** keyless where the platform allows; otherwise held only in the server runtime. Store credentials
  never reach the client (the CR-044 guard extends to them).
* **New C17 entries before integration:** Apple and Google billing as processors.
* **Logging:** a purchase token, transaction id or receipt is **never logged** (rule 50). The deny list gains `receipt`,
  `purchase_token` and `transaction_id`.

### 3.5 Privacy, retention and law

* **Purchase records are a new personal-data category.** They need:
  * a CR-054 addition;
  * counsel's retention period (C16; tax and consumer-law records);
  * an export rule (suite 450);
  * a deletion disposition (suite 420).
* **Consumer protection for auto-renewal, cancellation and refunds** in Ontario, Québec and each US state at launch.
  Québec's Consumer Protection Act has specific rules for contracts and recurring charges. This is checklist item
  C17; counsel decides.
* **Taxes** are collected by the stores as merchant of record. That needs confirming for each country.

### 3.6 Client surfaces (need M3-consistent design before building)

The paywall/subscription screen, the Boost purchase and activation, and the subscription status row on You. Each has
loading, error, offline and pending-purchase states, en-CA, en-US and approved fr-CA copy (no machine translation), and
accessibility (rule 5). **Never** a paywall over a protected surface or in front of SF-09 / SY-12. No streaks, no
countdown pressure, no "last chance" dark patterns (rule 25, AP list).

## 4. Proposed milestone shape (after M11 readiness)

| Part | Content | Gate before it |
|---|---|---|
| MON-A | This design → CR; capability list for the subscription; Boost rules; policy tables (empty) | Owner approval of the CR |
| MON-B | Store sandbox integration on DEV: server verification and notifications; `store` source unlocked | Store accounts (B4), C17 entries, CR |
| MON-C | Boosts: ledger, activations, discovery ordering with the never-overrides suite | MON-A rules |
| MON-D | Client surfaces with design approval, bilingual copy, accessibility | Design approval; fr-CA editorial approval |
| Exit | Two-account sandbox E2E per store; never-paywalled suites; refund and revocation paths; suspension refuses sale | Pricing gate opened by the owner |

## 5. Tests the milestone must carry

* **Never paywalled:** every protected capability stays `never_gated` with any entitlement or Boost state (existing CI
  plus new SQL cases).
* **Server authority:** a forged client "purchased" claim grants nothing, with a paired positive control from a sandbox
  receipt.
* **Store state:** expiry, refund and revocation remove access on the next request; replayed notifications are inert.
* **Boosts:** never surface a non-discoverable person (block, restriction, suspended jurisdiction, preferences,
  ineligible), with a positive control on ordering.
* **Configuration:** a product switched off, or in a suspended jurisdiction, cannot be bought. Price text always comes
  from the store SDK.

## 6. Decisions for the owner (none taken here)

1. **Price** per country and currency, set in the store consoles; the earlier proposals remain unapproved.
2. **What the subscription includes:** which gateable capabilities.
3. **Boosts:**
   * duration;
   * ranking effect bounds;
   * cooldown;
   * pack sizes;
   * whether a boosted profile is disclosed to viewers (with counsel);
   * the fate of an unused balance when an account is restricted, suspended or deleted.
4. Trials and introductory offers: none, or which.
5. Refund policy beyond the stores' own (with counsel).
6. Launch jurisdictions for paid features, which may lag the free launch.
