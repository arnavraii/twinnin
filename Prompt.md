**M9-A — APPROVED / COMPLETE**

Accept and freeze the final M9-A implementation and evidence.

Preserve:

- server-computed confirmation from authoritative votes;
- date type separate from alcohol classification;
- `drinks` restricted by definition;
- `custom` requires structured alcohol declaration;
- undeclared `custom` refused;
- free-text note never used for classification;
- client cannot downgrade an applicable restriction;
- confirmation re-evaluates classification/policy;
- venue jurisdiction governs applicable policy;
- both participants evaluated without disclosing which caused refusal;
- cross-border acknowledgement remains blocking before confirmation;
- current drinking-age rows remain `dev_fixture`;
- `policy.drinking_age_verified()` remains authoritative;
- primary-source legal verification remains a production/jurisdiction-readiness dependency;
- fr-CA backlog ratchet remains;
- M3 §2.6 media-band requirement carries into M9-B.

---

# M9-B — AUTHORIZED

Implement **venue discovery + booking-state abstraction + external deep-link behavior**.

Google Places (New) is approved as the **production MVP venue provider**.

Fallback remains **Foursquare OS Places**.

## Confirmed Google environment

The existing TWINNIN Google/Firebase DEV project is:

- Firebase project: `twinnin-dev`
- current Google Cloud project: `twinnin-513703`
- billing: already active under the current Google Cloud Free Trial
- Places API (New): being/enabled in this project

Do not require a paid-account upgrade for DEV unless Google explicitly requires it for functionality we actually need.

Do not enable unrelated Google Maps/Firebase APIs.

---

# Provider architecture

Preserve:

**Flutter → TWINNIN backend/domain API → Google Places (New)**

Do not make Flutter authoritative for provider data.

Do not place an unrestricted Places server credential in Flutter.

## Credential gate

Before creating a Places credential, determine the narrowest secure credential model supported by our existing Supabase-hosted backend.

The organization policy blocking long-lived service-account keys remains enabled.

Do not weaken it.

Do not create/download a private service-account key merely for Places.

If Google Places Web Service requires an API key for this architecture, determine and document:

1. exact credential type;
2. exact Google API restriction;
3. application restriction available/appropriate for a Supabase-hosted server caller;
4. where the credential is stored;
5. how Edge Functions access it;
6. rotation procedure;
7. DEV/production credential separation;
8. conservative DEV quota/rate limits.

If Google's available application restrictions cannot strongly bind a server API key to Supabase Edge Functions, state that explicitly rather than pretending the restriction is stronger than it is.

Use Supabase secret storage/environment configuration for server credentials where appropriate.

Never commit the key to source.

Stop for approval only if a genuine architecture/security exception is required.

---

# C17

Before the **first real Google Places request**, update C17 for Google Places/Maps Platform.

Record the actual data flow, including only what TWINNIN sends and receives.

Preserve:

- user chooses the search area;
- no persistent exact user coordinate;
- no location history;
- no search-history table;
- do not send device coordinates merely because Google supports them.

---

# Venue search

Implement transient venue search around the approved **user-chosen area** model.

Support relevant date categories according to the approved date types:

- restaurants/dinner;
- cafés/coffee;
- drinks;
- movies;
- activities;
- outdoors;

plus appropriate custom handling.

Do not introduce automatic precise-location discovery.

---

# Google Places storage rules

For Google-provider venues, persist only the minimum permitted/required data.

Google Place ID / `venue_ref` is the stable provider reference and may be retained according to current Google policy.

Do not turn Google Places into TWINNIN's permanent venue database.

Do not persist provider display fields such as:

- business name;
- formatted address;
- opening hours;
- ratings;
- reviews;
- photo resource names;

unless current Google terms specifically permit the storage.

Our own independently derived/authoritative fields such as:

- TWINNIN venue jurisdiction;
- policy references;
- venue currency metadata where independently established;

remain separate from provider display content.

Fetch current provider display details at render time where required.

---

# Field masks and cost

Before making substantial DEV traffic, determine the exact Places endpoints and field masks required.

Never use `*` in production.

Request only fields used by the approved TWINNIN UI/domain.

Do not request ratings, reviews or unused premium fields.

Report:

- search endpoint;
- search field mask;
- details endpoint;
- details field mask;
- corresponding current Google SKU/tier;
- current live pricing;
- estimated cost using our expected MVP usage assumptions.

Do not freeze archived or third-party pricing into project documentation.

Propose conservative DEV quota/rate limits.

The billing budget alert is monitoring only and must not be treated as a hard spending cap.

---

# Attribution

Implement Google's current attribution requirements.

When Google Places content is displayed outside a Google Map:

- display required Google Maps attribution;
- keep it visible and legible;
- associate it with Google-provided content;
- distinguish Google-sourced content from TWINNIN-owned content.

Do not hide attribution merely to preserve visual minimalism.

---

# Photos / M3 §2.6

Google Places photography may satisfy the emphasized-option media-band requirement.

Implement it according to current provider terms.

Do not persist photo bytes or photo resource names merely for convenience.

Where provider photo metadata includes required author attribution:

- render the required attribution;
- preserve required source access/linking behavior.

If no provider photo exists, show an intentional approved **no-photo state**.

Do not substitute unrelated stock photography.

The media band must remain visually subordinate to the date option rather than turning the surface into a generic image card.

M9-B cannot close without explicitly resolving and evidencing M3 §2.6.

---

# Venue → policy interaction

Venue jurisdiction remains authoritative for:

- drinking-age policy;
- cross-border determination;
- venue currency.

When authoritative venue information establishes an alcohol-related condition, apply the approved M9-A classification semantics.

Do not broaden the policy so that merely visiting a venue that serves alcohol automatically gates an otherwise non-alcohol date.

Client input must never downgrade authoritative venue classification.

---

# Currency

Display prices in the **venue's currency**.

Do not perform in-app FX conversion.

Clearly preserve the venue currency where price information is displayed.

---

# Booking model

Preserve the structural distinction:

**date plan status ≠ booking status**

A TWINNIN date becoming confirmed means:

> both participants agreed to the plan.

It does **not** mean:

> a venue reservation exists.

Implement/retain the `BookingProvider` abstraction and external deep-link fallback.

Booking may become `confirmed` only when authoritative booking-provider evidence establishes a reservation.

With no booking partner contract, do not fabricate reservation confirmation.

---

# External links

Continue enforcing safe external navigation.

Allow approved `https` destinations only.

Reject unsafe schemes/credential-disguised authorities according to the current implementation.

Before leaving TWINNIN, clearly identify the external destination/host where appropriate.

Support graceful fallback when the target app/provider is unavailable.

---

# Error / offline / accessibility

Test and provide production treatment for:

- no venue results;
- provider unavailable;
- network failure;
- offline;
- provider timeout;
- stale/missing venue details;
- missing hours;
- missing photo;
- long venue names;
- external-link failure;
- 180% text;
- screen reader;
- keyboard/insets where applicable;
- all configured locales structurally.

Do not machine-translate fr-CA shipping copy.

---

# M9-B checkpoint

Prove with hosted/device evidence:

1. real Google venue search;
2. user-chosen-area search without device coordinates;
3. venue selection;
4. fresh details retrieval;
5. jurisdiction propagation;
6. drinking-age interaction;
7. cross-border behavior;
8. venue currency;
9. Google attribution;
10. provider photo attribution/source behavior;
11. missing-photo state;
12. booking-state separation;
13. safe external/deep-link fallback;
14. M3 §2.6 emphasized media band;
15. provider error/offline handling;
16. accessibility;
17. 180% text;
18. localization structure.

Return the concise M9-B final checkpoint with:

- test totals;
- defects found;
- exact Google endpoints/field masks/SKUs;
- observed DEV cost/request volume;
- credential model;
- C17 status;
- remaining production dependencies.

**Do not begin M9-C.**

**Do not begin M10.**