# M9-B — Google Places provider gate

**Rev 2, 2026-11-17. Google Places (New) is APPROVED as the production MVP venue provider**
(product owner, M9-B authorization). This revision replaces rev 1's indicative figures
with facts **read from Google's own pages on 2026-11-17**. Rev 1 relied on archived terms and
third-party summaries, and said so. Where a page could not be read, this document says so
rather than filling the gap.

Pages read: Places *usage and billing*, *Maps Platform pricing*, *Place Data Fields (New)*
(all rows verbatim), *Text Search (New)*, *Places policies*, *Place Photos (New)*,
*Place IDs*, *API security best practices*, Google Cloud *API keys*, and Supabase's KB article
on Edge Function egress IPs. **Not readable:** the Service Specific Terms page (it returned
truncated content) and Google's Places OAuth page (HTTP 404).

---

## 1. Endpoints and field masks

The billing rule, verbatim: *"You are then billed at the highest SKU applicable to your
request."* One Enterprise field makes the whole request Enterprise, so **the mask is the
cost control**.

| Call | Endpoint | Field mask | SKU (from the data-fields table) | Why each field |
|---|---|---|---|---|
| **Search** | `POST https://places.googleapis.com/v1/places:searchText` | `places.id, places.displayName, places.formattedAddress, places.addressComponents, places.types` | **Text Search Pro** | name and address are rendered; address components keep only results inside the chosen area's jurisdiction; types explain a declaration override at a bar |
| **Selection** | `GET https://places.googleapis.com/v1/places/{id}` | `id, addressComponents, types` | **Place Details Essentials** (both fields Essentials) | **both used transiently and discarded (M9-B.1)**: `addressComponents` only to REFUSE a place outside the chosen area's jurisdiction — never to set one; `types` only to evaluate the M9-A venue override for this proposal. **`types`, not `primaryType`** (0068): a rooftop bar Google lists first as a restaurant was missed |
| **Display** | `GET https://places.googleapis.com/v1/places/{id}?languageCode=` | `id, displayName, formattedAddress, regularOpeningHours, priceLevel, websiteUri, googleMapsUri` (+ `photos` for the emphasised option only) | **Place Details Enterprise** (hours, price and website are each Enterprise) | what the option and confirmed surfaces render; `photos` is "Essentials (IDs Only)" and does not raise the tier |
| **Photo** | `GET https://places.googleapis.com/v1/{photoName}/media?maxWidthPx=1200&skipHttpRedirect=true` | none | **Place Details Photos** (inferred from the SKU name; Google's pages do not state the mapping outright) | one image for the M3 §2.6 band |

**Never requested:** `*`, `rating`, `userRatingCount`, `reviews`, `editorialSummary`, any
`serves*` / atmosphere field, autocomplete. `places_test.ts` fails if a mask gains any of
them, and asserts the search and selection masks exactly.

**What the search body carries:** `textQuery`, `includedType` + `strictTypeFiltering` where
the category has one type, `languageCode`, `regionCode`, `pageSize: 10`. **No
`locationBias` and no `locationRestriction`.** Google's page says that with neither set *"the
API uses IP biasing by default"* — and the caller is **our Edge Function in `ca-central-1`**,
never the person's device, so the only bias is toward Montréal and the area name governs.

**Hours and price are deliberately NOT in the search mask.** Asking for them would bill every
search at Text Search Enterprise for lines nobody has chosen yet; they arrive with the
option.

---

## 2. Current list prices (USD, read 2026-11-17, first tier, per 1,000)

| SKU | Free per month | Price |
|---|---|---|
| Text Search Pro | 5,000 | **$32.00** |
| Place Details Essentials | 10,000 | **$5.00** |
| Place Details Enterprise | 1,000 | **$20.00** |
| Place Details Photos | 1,000 | **$7.00** |

Free caps are per SKU per billing account per month. **These are Google's live figures as
read on the date above, not a frozen price list** — re-read before any commitment.

### Estimated cost — CORRECTED at M9-B.1; the assumptions are the point

**Rev 2 over-counted photos.** It charged a photo to every option on every view. Only the
EMPHASISED option asks for one — one photo per plan view, not per option per view — and the
device confirmed it. The model is now per OPTION, with each call type separate:

| Per proposed option | Calls | Why |
|---|---|---|
| Text Search (Pro) | **2** | an area and a kind of place, and perhaps a second kind |
| Place Details — selection (Essentials) | **1** | at proposal only |
| Place Details — display (Enterprise) | **6** | each Google option is fetched once per plan view; ~3 views by each of 2 people |
| Place Details Photos | **3** | one per plan view for the emphasised option only; ~6 views per plan ÷ ~2 options per plan |

Prices and free caps from §2; every volume below stays inside Google's first price tier
(≤ 100,000 per SKU).

| Options / month | Text Search Pro | Details Essentials | Details Enterprise | Photos | **Total** |
|---|---|---|---|---|---|
| **1,000** | 2,000 → **$0** (inside 5,000 free) | 1,000 → **$0** | 6,000 → 5,000 billable × $20 = **$100** | 3,000 → 2,000 × $7 = **$14** | **~$114** |
| **5,000** | 10,000 → 5,000 × $32 = **$160** | 5,000 → **$0** | 30,000 → 29,000 × $20 = **$580** | 15,000 → 14,000 × $7 = **$98** | **~$838** |
| **10,000** | 20,000 → 15,000 × $32 = **$480** | 10,000 → **$0** (exactly the free cap) | 60,000 → 59,000 × $20 = **$1,180** | 30,000 → 29,000 × $7 = **$203** | **~$1,863** |

**Field audit — what each requested field is for, so nothing is removed blind:**

| Field | Call | Used for | Keep? |
|---|---|---|---|
| `places.id` | search | the place ID a proposal sends | yes |
| `places.displayName` | search | the result's name | yes |
| `places.formattedAddress` | search | the result's second line | yes |
| `places.addressComponents` | search | dropping results outside the area (transient) | yes — and it is Pro like the others, so it costs nothing extra |
| `places.types` | search | explaining that a declaration will be overridden at a bar | yes — same tier |
| `id`, `addressComponents`, `types` | selection | the refusal and the override, transient | yes — all Essentials |
| `displayName`, `formattedAddress` | display | the option's name and address | yes |
| `regularOpeningHours` | display | the hours line for the date's weekday | **Enterprise driver** — one of three |
| `priceLevel` | display | the price band with our currency | **Enterprise driver** |
| `websiteUri` | display | the venue-site link on the confirmed date | **Enterprise driver** |
| `googleMapsUri` | display | "Open in Google Maps" on the confirmed date | yes — Pro, below the tier already reached |
| `photos` | display, emphasised only | the photo name and author attributions for the band | yes — Essentials (IDs Only) |

**The one real lever** is the Enterprise tier: hours, price and website are each Enterprise,
and any ONE of them sets the tier. Dropping all three would take display to Pro ($17, 5,000
free) — **$17 instead of $100** at 1,000 options (6,000 calls, 5,000 free, 1,000 × $17) — at the cost of three approved lines
of UI. **Not proposed**; recorded so the trade is visible.

**The display calls dominate**, because we store nothing and fetch on every view. That is the
price of the storage rule, and the right trade. The lever if it matters is fewer renders per
view, never caching Google's content.

---

## 3. Credential model

**The narrowest model the existing Supabase backend supports is an API key, restricted to
the Places API (New) only, held as a Supabase function secret.**

| # | Question | Answer |
|---|---|---|
| 1 | Credential type | **API key** (no service-account key — the org policy blocking those stays on) |
| 2 | API restriction | **`places.googleapis.com` only** |
| 3 | Application restriction | **NONE IS ENFORCEABLE, stated plainly.** Google recommends an IP restriction for server keys, but Supabase states its Edge Functions *"do not originate from a single static IP address or a small, stable range of IPs"*. An HTTP-referrer, Android or iOS restriction would be meaningless for a server caller. **The key is therefore a bearer credential**: anyone holding it can call Places on our bill |
| 4 | Where stored | **Supabase function secret `TWINNIN_PLACES_API_KEY`** — never in source, never in Flutter, never in `google-services.json` |
| 5 | How functions read it | `Deno.env` inside `_shared/places.ts`, the only file that calls Google. Sent in the `X-Goog-Api-Key` header, never in a URL. Rule 50 refuses any logged value shaped like a Google key |
| 6 | Rotation | Google's *rotate* creates a new key with the same restrictions and keeps both valid during a window; set the new key with `places_secret.py --key-from-stdin`, confirm calls succeed, then delete the old key. No client update is ever needed — the key is not in the app |
| 7 | DEV / production separation | **A separate key per environment**, each restricted to Places only, each with its own quota. Production's key is created with production, not reused from DEV |
| 8 | DEV quotas | **SET 2026-11-17** (consumer overrides, `places_quota.py`): **SearchText 60/min · GetPlace 120/min · GetPhotoMedia 60/min**, and **every method we never call capped at 0** — Autocomplete (default 12,000/min), SearchNearby, SearchMedia, LookupMedia, both review-post methods and LookupUserContentSummary. The zero cap is proven by behaviour: an autocomplete call returned `429 RESOURCE_EXHAUSTED`. The billing alert is **monitoring only and not a spending cap** |

**Observed, 2026-11-17:** Places (New) **accepts an OAuth access token** — two diagnostic calls with a user token and `X-Goog-User-Project` succeeded. So the obstacle to OAuth is not Google; it is the caller.

**Why not OAuth.** Google recommends OAuth over API keys for server calls, but an OAuth token
needs either a service-account key (blocked by policy, and correctly) or workload identity
federation, which needs an OIDC token from a trusted issuer — **Supabase Edge Functions have
none**. This is the same finding as M8-C's FCM sender. A Cloud Run proxy in Montréal would
make OAuth possible, and is the production upgrade path if the bearer-key risk is judged too
high; it is not built.


### 3a. PRODUCTION credential design (M9-B.1) — documented, NOT created

**DEV stays as it is**: one Places-only API key, a Supabase secret, per-minute caps, every
unused method capped at zero.

**Production uses a separate project and a separate identity, and no API key at all.**

```
Flutter ──(Twinnin JWT)──> Supabase Edge Function [ca-central-1]
          ──(signed, short-lived request)──> places-gateway  [Cloud Run, northamerica-northeast1]
          ──(OAuth token from the service identity, metadata server)──> Places API (New)
```

| Element | Decision |
|---|---|
| Project | A separate PROD Google Cloud project; DEV keys and quotas never shared |
| Google auth | **The Cloud Run service's own service account**, tokens from the metadata server. No key file exists — the org policy blocking service-account keys stays on. Places (New) accepting OAuth was **observed** on DEV |
| Supabase → gateway | A short-lived HMAC-signed request (method, path, timestamp, body hash) with a rotatable shared secret in Supabase's secret store, verified by the gateway. A leaked secret reaches **three Twinnin operations**, not Google |
| The gateway's surface | **Exactly three operations**: search venues by area-name + supported category; fetch selected-place details (fixed mask); resolve one photo. Each has a **fixed URL template and a fixed field mask compiled into the gateway**. No operation accepts a URL, a Google method, an endpoint, a field mask or a raw Google request |
| Flutter | **No Google credential, ever.** Flutter speaks only to Twinnin endpoints |
| Quotas | Per-method caps in the PROD project sized to forecast + headroom; every unused method at 0 |
| Why not keep an API key in production | It is a bearer credential with no application restriction Supabase can satisfy. The gateway removes the key entirely and narrows what any leaked secret can do |

**Already true in DEV, and tested:** the backend is not a Google proxy. `places_test.ts`
asserts that no input — a hostile place ID, a photo name shaped like a URL — produces a
request outside four fixed shapes or a mask outside four constants; and the hosted E2E sends
`url`, `method`, `field_mask` and a raw request body to `dates-venues` and gets exactly the
Twinnin operation back.
---

## 4. What we keep, and what we never keep

| | Kept? |
|---|---|
| Place ID | **Yes** — the durable external ID. Google: *"You can therefore store place ID values indefinitely."* Refresh recommended after 12 months; `app.venues.ref_checked_at` records when we last confirmed it |
| The Twinnin search area | **Yes — ours.** Its jurisdiction IS the venue's jurisdiction (M9-B.1) |
| Jurisdiction and currency | **Yes — ours**, from the AREA and `policy.country_currency`. **Never from Google**: Google's address can refuse a selection, never set one |
| Google's types | **No — transient.** Evaluated inside the proposal transaction and discarded. The venue row's `alcohol_service` stays `unknown`, enforced at commit by a deferred trigger (0069) |
| Twinnin's alcohol decision for an OPTION | **Yes — ours**: `alcohol_involved` / `alcohol_source` on the option, the record of the rule we enforced. Confirmation treats `venue` as a floor |
| Address components | **No — transient** (the refusal above) |
| Name, address, hours, website, price level, Maps URI | **No.** Fetched at render time and dropped |
| Photo resource name | **No.** Google: *"You cannot cache a photo name. Also, the name can expire."* |
| Photo bytes | **No.** Google's own image URL is handed to the device |
| Search queries | **No — there is no table to keep one in** |

**Enforced by a table constraint**, `venues_provider_holds_no_display` (0067), and proven in
`320_provider_venues.sql` §A.

---

## 5. Attribution (Google's policy, read 2026-11-17)

* **"Google Maps"** wherever Places content is shown outside a Google Map — logo preferred
  *"whenever possible"*, the text acceptable *"in cases where space is limited"*. **We use the
  text** (§7 of the checkpoint records this as a decision).
* Near the content, *"within the same visual container"*; 12–16sp; white, `#1F1F1F` or
  `#5E5E5E`; not wrapped; **not localised**.
* **Photos:** the author attribution *"wherever you display the image"*, and *"end-users must
  always have access to view the individual source photo … on Google Maps using the provided
  `googleMapsUri`."*

---

## 6. Still required before production

* Google Maps Platform **data-processing terms in writing** (C17 X12a).
* The **X12b decision**: photo bytes are fetched by the device directly from Google, so the
  device's IP reaches Google. Proxying would remove that.
* A **production key**, separate from DEV, with production quotas.
* ~~A reading of whether a derived venue classification is "Google Maps Content"~~ —
  **removed at M9-B.1**: no venue-level classification derived from Google is kept. What
  remains is Twinnin's per-option enforcement record, which a reviewer may still wish to
  confirm against the Service Specific Terms.
* The **logo** in place of the text attribution, if the policy reading of "space is limited"
  is not accepted.
