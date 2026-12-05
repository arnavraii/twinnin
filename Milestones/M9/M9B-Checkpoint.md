# M9-B — Venue discovery, Google Places, booking state and external links: the checkpoint

**Status: M9-B.1 PRODUCTION HARDENING COMPLETE, 2026-11-18 — returned for approval.
M9-C is NOT begun.** §0 is the M9-B.1 record and **supersedes anything below it that it
contradicts**; §1–§10 are the 2026-11-17 M9-B record, corrected in place where M9-B.1 changed
a fact, and otherwise kept as written.

Companion documents: `M9B-Places-Provider-Gate.md` (masks, SKUs, corrected cost model,
production credential design §3a) and `M5/M5-C17-Register.md` (X12a, X12b, the X12 note).
Evidence: `Implementation/hosted-evidence/m9b-places/` and `.../m9b1-places/`.

---

## 0. M9-B.1 — Google Places production hardening

### 0.1 Approved decisions, recorded as such

No **Anywhere** in Google mode · the **area is user-selected, never detected** · **no device
coordinates** in a Google search · a **kind-of-place selector** exists · **search uses minimal
fields** · **details are fetched later** · **only the emphasised option fetches a photo** ·
**"Google Maps" text attribution is intentional** where it is used · the **provider/source
reaches the client** · the **real external launcher** is used · **failed links show feedback** ·
the **picker sits over the proposal** rather than replacing it · the **Google Place ID is the
durable external ID** · **jurisdiction and currency belong to Twinnin policy**.

### 0.2 Data model — migration 0069

| Change | Why |
|---|---|
| `app.add_provider_date_option(...)` | The ONE way a Google venue is proposed. Takes the place ID and the **Twinnin area**; takes Google's jurisdiction and types as **transient** inputs |
| Jurisdiction and currency **from the AREA** and `policy.country_currency` | Twinnin-owned. **Google's address can refuse a selection, never set one** — a place outside the area is refused (`venue_outside_area`), not relabelled |
| `app.venues.area_id` required on Google rows (`venues_provider_has_area`) | the area that decided the jurisdiction |
| **Deferred constraint trigger** `venues_provider_classification_transient` | a Google venue row may not COMMIT holding a classification derived from Google's types |
| `try_confirm_date_plan` — a **venue-established restriction is a floor** | the venue row no longer remembers why; confirmation must not lower Twinnin's decision |
| `record_provider_venue` **dropped** | it persisted a type-derived classification |

**The attack 0069 closes**, now tested in SQL and through the gateway: a New York bar's place
ID proposed under the Toronto area, to take Ontario's 19 instead of New York's 21. Refused.

### 0.3 Persisted vs transient Google data

| Google data | Fate |
|---|---|
| Place ID | **Persisted** — the durable external ID; `ref_checked_at` for the 12-month refresh |
| Address components | **Transient** — the outside-area refusal, then discarded |
| Types | **Transient** — the M9-A venue override for one evaluation, then discarded. The venue row's `alcohol_service` is `unknown` at every commit |
| Name, address, hours, price, website, Maps URI | **Transient** — fetched at render time, held only while the surface is open, refused by table constraint |
| Photo name | **Transient** — never leaves the server |
| Photo URL (Google's image URL) | **Transient** — handed to the device, held only in the open surface; re-entering the plan fetches afresh (tested) |
| **Twinnin's own** area, jurisdiction, currency, and per-option alcohol decision | **Persisted — ours** |

### 0.4 UX and attribution

* **"Places", then "Google Maps", then the results** — attribution before the first result,
  not after the last, inside the same column (golden, device, test asserting the order at
  1× and 1.8×).
* **The chosen area and kind of place carry a check glyph** (icon font, never an emoji),
  scaled with the text to 32dp, and announced through `selected` semantics.
* **A screen reader no longer reads every row and button twice.** `ChoiceRow` and `Pill` set
  their own label and also exposed the visible text: "Bars, Bars". Found by the new semantics
  test; fixed with `excludeSemantics`. This touched every list row and button in the app —
  **491 Flutter tests and every golden still pass**.
* New copy (en, fr authored, pending the same human tone review): "Places" / "Endroits", and
  the outside-area refusal.

### 0.5 Privacy and security

* **Twinnin never detects precise location for venue search.** The area is chosen by the
  person; there is no coordinate, no location permission and no location field anywhere in
  the path. The hosted test that attaches coordinates and a radius to a search and proves
  they change nothing is kept.
* **Data flow:** Flutter → Twinnin backend → Google Places, for search, selection and
  details. **The emphasised photo is fetched by the device directly from Google**, which
  exposes ordinary network metadata — IP, user agent, time — to Google (C17 X12b). Opening
  Google Maps or a source photo is Google's own behaviour, outside Twinnin.
* **The backend is not a Google proxy.** Every request is one of four fixed shapes with one of
  four constant masks, whatever a caller sends (Deno); a hosted call carrying `url`,
  `method`, `field_mask` and a raw Google body gets exactly the Twinnin operation (E2E).

### 0.6 Test results

| Suite | Result |
|---|---|
| SQL | **283 assertions / 0** over **69 migrations**; `320_provider_venues.sql` rewritten: **46 checks / 0** |
| Negative control | 320's confirmation-floor check **fails** with 0060's confirmation restored, as it must |
| Hosted Google E2E | **52 / 0** (was 47; +the area attack, +missing area, +proxy steering, +area on results, +area recorded) |
| Hosted date planning | **65 / 0** |
| Hosted fixture venues | **32 / 0** in fixture mode (NOT RUN in Google mode, by design) |
| Hosted authorization | **19 / 0** |
| Key restriction | **2 / 0** |
| Flutter | **491** (was 480: +9 picker-state, +2 fr-CA 180% goldens) |
| Deno | **58** (was 56: +2 not-a-proxy) |
| CI gates | **all 8 pass** |

### 0.7 Device evidence — `hosted-evidence/m9b1-places/`

`01` emphasised Google option: real photograph, credit, source link, attribution, cross-border
notice · `02` the source-photo link opens Google Maps (top activity
`com.google.android.apps.maps`) · `03` no Anywhere · `04` Montréal — Plateau ✓ and Bars ✓ ·
`05` "Places / Google Maps" above real results · `06` real selection, "Something else" with
**"No alcohol"** · `07` the proposed option · `08` the selection at **180%**, marks scaled ·
`09` attribution above the results at 180% · `10` cross-border option and attribution at 180%.
**Database read-back of the device proposal:** area Montréal — Plateau, `CA-QC`, `CAD`, venue
`alcohol_service = unknown`, option `alcohol_declared = false`,
**`alcohol_involved = true`, `alcohol_source = venue`** — the multi-type rule enforced and the
types gone. Text scale restored to 1.0 (verified).

**Not shown on a device: a failed external launch.** It cannot be forced on the emulator
without uninstalling the browser and Maps; it is proven in `date_flow_test.dart` ("That link
could not be opened" on the options surface) and the wiring check that fails without the real
launcher.

### 0.8 Request volume and cost

Google's own count, all DEV activity to date (Cloud Monitoring, 24 h to 2026-11-18 00:49 UTC):
SearchText **36** · GetPlace **66** (+**9** deliberate refusals) · GetPhotoMedia **11** ·
Autocomplete **0** (+**1** refused by the zero cap) — **123 requests, $0**.

**Corrected cost model** (gate §2): rev 2 charged a photo to every option on every view; only
the emphasised option fetches one. Per option: 2 Text Search · 1 Essentials · 6 Enterprise ·
3 Photos.

| Options / month | Search | Selection | Display | Photos | **Total** |
|---|---|---|---|---|---|
| 1,000 | $0 | $0 | $100 | $14 | **~$114** |
| 5,000 | $160 | $0 | $580 | $98 | **~$838** |
| 10,000 | $480 | $0 | $1,180 | $203 | **~$1,863** |

### 0.9 Remaining risks

* **X12b** — the device's IP reaches Google with each emphasised photo. Open.
* **Text attribution** rather than the logo. Open.
* **Twinnin's per-option alcohol decision** is ours, but derived from Google types at
  proposal; a reviewer may still want it read against the Service Specific Terms.
* **Bearer-key risk in DEV** — unchanged; production design is a keyless Cloud Run gateway
  (gate §3a), **documented, not built**.
* **Google data-processing terms** in writing; a **production project and identity**.
* M3 is a frozen baseline: its §2.6 ruled-row thumbnails remain unbuilt, recorded here as
  the deviation rather than by editing M3.

**M9-C is not begun. M10 is not begun.**

---

## 1. Test results

| Suite | Result |
|---|---|
| **SQL** | **283 assertions, 0 failures** over **68 migrations** (all 32 suites). New `320_provider_venues.sql`: **41 checks**, 5 counted sections |
| **Hosted — Google E2E** `places_e2e.py` | **47 checks, 0 failures**, real Google responses, Google mode |
| **Hosted — date planning** `dates_e2e.py` | **65 / 0**, Google mode |
| **Hosted — fixture venues and booking** `venues_booking_e2e.py` | **32 / 0 in fixture mode**; in Google mode it refuses with **NOT RUN** (§8) |
| **Hosted — authorization** `authorization.sh` | **19 / 0**, paired controls, schema in hand |
| **Hosted — key restriction** `places_key_restriction.py` | **2 / 0**: positive (Places, IDs only → 200) and negative (Identity Toolkit, enabled on the project → **403 `API_KEY_SERVICE_BLOCKED`**) |
| **Flutter** | **480 tests** (+17 provider, +2 flow, +1 launcher wiring, +10 goldens) |
| **Deno** | **56** (+15 Places client, +2 logging) |
| **CI gates** | all 8 pass — migration lint, logging rule, calling privacy, notification payload, schema qualification, harness integrity, safety-never-paywalled, Firebase allowlist |

**Negative controls on the new regression tests**, run rather than assumed: the launcher
wiring check **fails** with the launcher removed, and the venue-handback flow test **fails**
with the old "picker replaces proposal" behaviour restored.

---

## 2. Defects found — five, all fixed forward

| # | Defect | How it was found | Fix |
|---|---|---|---|
| 1 | **The bypass, reopened through provider data.** Selection classified a venue from Google's `primaryType`. Harriet's Rooftop came back from a strict `bar` search with `primaryType = restaurant` and `types` including `bar`, `cocktail_bar`, `lounge_bar`, `night_club` — so it was `unknown`, and a `custom` option there declared "no alcohol" **was not overridden** | First hosted run: 2 failures | **0068**: classify from **all `types`**. Not a widening — the override still applies only where a declaration is the basis, so dinner there is still a dinner. Also moves selection from Place Details **Pro to Essentials** |
| 2 | **Google options rendered nameless.** `dates-view` maps its response field by field and never passed `venue_source` through, so the client treated Google venues as fixtures: blank name, "Hours not published" | **Device** | Field passed through; hosted check added ("the plan view names a Google option's source") |
| 3 | **No external link ever opened in the real app.** `DatePlanFlow` was constructed with **no launcher**, so every venue site, booking page and Maps link silently became the fallback. Every test passed because each injected its own launcher. **This affected the 2026-11-16 interim checkpoint's deep-link claim**, which was proven only in tests | **Device** | Real `UrlLauncherLinks` wired; a source check fails if it is removed |
| 4 | **A failed link was silent on the options surface** — the fallback copy rendered only on the confirmed screen | **Device** | Rendered under the options title; flow test asserts it |
| 5 | **Choosing a venue did nothing.** The picker *replaced* the proposal screen, so the venue handed back through its key went nowhere, and type, time and note were lost with it. **Pre-existing since M9-A's flow**; no test drove the two surfaces in sequence | **Device** | The proposal stays mounted offstage under the picker; flow test proves the venue arrives back |

Plus one **instrument** defect: a shell escape turned the `\b` in the new API-key log pattern
into a literal backspace. The new log test caught it.

**Defects 2–5 were invisible to 450+ passing tests and visible within minutes on a device.**

---

## 3. Google endpoints, field masks and SKUs

| Call | Endpoint | Mask | SKU |
|---|---|---|---|
| Search | `POST /v1/places:searchText` | `places.id, places.displayName, places.formattedAddress, places.addressComponents, places.types` | **Text Search Pro** |
| Selection | `GET /v1/places/{id}` | `id, addressComponents, types` — **both transient (M9-B.1)** | **Place Details Essentials** |
| Display | `GET /v1/places/{id}?languageCode=` | `id, displayName, formattedAddress, regularOpeningHours, priceLevel, websiteUri, googleMapsUri` (+ `photos` for the emphasised option) | **Place Details Enterprise** |
| Photo | `GET /v1/{photoName}/media?maxWidthPx=1200&skipHttpRedirect=true` | — | **Place Details Photos** |

Never `*`, never ratings, reviews, atmosphere or autocomplete — `places_test.ts` fails if any
mask gains one. The search body carries **no `locationBias` and no `locationRestriction`**;
Google then biases by the caller's IP, which is **our Montréal function, never the device**.

---

## 4. Observed DEV volume and cost

**Google's own count** (Cloud Monitoring, `serviceruntime.googleapis.com/api/request_count`,
`places.googleapis.com`, 8-hour window ending 2026-11-17 23:53 UTC), covering three hosted E2E
runs, the device pair set-up and the device session:

| Method | 2xx | 4xx |
|---|---|---|
| SearchText | **17** | 0 |
| GetPlace (selection + display) | **39** | **6** — the deliberate malformed and unknown place IDs |
| GetPhotoMedia | **7** | 0 |
| AutocompletePlaces | 0 | **1** — the zero-cap proof, refused |
| **Total** | **63** | **7** |

**Cost: $0.** Every SKU is far inside its monthly free cap (Text Search Pro 5,000; Details
Essentials 10,000; Details Enterprise 1,000; Photos 1,000). Monitoring reports by **method**,
not SKU — Essentials selection and Enterprise display are both `GetPlace` — so the per-SKU
split comes from the harness tally (per E2E run: 4 Text Search, 4 Essentials, 4 Enterprise,
1 photo).

**Against the gate's assumptions:** the device confirmed the dominant term is the one the gate
predicted. **Opening the options surface fetches Enterprise display once per Google option,
plus one photo, every time** — a three-option plan is three Enterprise calls and one photo per
view. That is the cost of storing nothing and is still the right trade; the MVP estimates
(~$135/month at 1,000 options, ~$945 at 5,000) stand, and their lever is renders per view,
never caching Google's content. **Superseded by the corrected model in §0.8** (~$114 /
~$838 / ~$1,863 at 1,000 / 5,000 / 10,000 options).

---

## 5. Credential and quota configuration

| | |
|---|---|
| Key | **`twinnin-dev-places-server`**, uid `1f916e44-d768-4064-8fbb-a78ef56c327e`, project `twinnin-513703`, created 2026-11-17 by `admin@rayztrixone.io` (account and project verified before any change) |
| API restriction | **`places.googleapis.com` only** — the single API target. **Proven by behaviour**, not only by configuration (§1) |
| Application restriction | **None enforceable**, stated plainly: Supabase Edge Functions have no static egress IP, so Google's recommended IP restriction cannot be applied. **The key is a bearer credential** |
| Storage | Supabase function secret **`TWINNIN_PLACES_API_KEY`**, piped **gcloud → stdin → Supabase secret API**. Never printed, echoed, written to a file, passed as an argument or logged; only its length and shape were reported |
| Use | `_shared/places.ts` only, in the `X-Goog-Api-Key` header, never in a URL. No response carries it (asserted). Rule 50 refuses any logged value shaped like a Google key |
| Provider mode | `TWINNIN_VENUE_PROVIDER=google_places` on DEV |
| Quotas (consumer overrides) | **SearchText 60/min · GetPlace 120/min · GetPhotoMedia 60/min**; **every unused method capped at 0** (Autocomplete — default 12,000/min — SearchNearby, SearchMedia, LookupMedia, both review-post methods, LookupUserContentSummary). Zero cap proven: autocomplete → **429** |
| Billing alert | Monitoring only — **not a spending cap** |
| Other keys | The two Firebase auto-created keys exist; **neither includes Places**, so the Android key in the app cannot call Places |
| API enabled for this work | `apikeys.googleapis.com` (key management). Nothing else was enabled |

**Finding:** Places (New) **accepts OAuth access tokens** (observed). The bearer-key
limitation is Supabase's, not Google's; a Montréal Cloud Run proxy with keyless identity is the
upgrade path if it is judged too weak for production.

---

## 6. Evidence captured — `hosted-evidence/m9b-places/`

Emulator `sdk_gphone64_x86_64`, DEV review build as a synthetic `.invalid` account, real hosted
Google data. Every tap resolved by accessibility label and asserted before the shutter.

| File | Shows |
|---|---|
| `01-options-media-band.png` | **The M3 §2.6 band with REAL Google photography** (Monkey Bar, New York) — credit on the scrim, the source-photo route, fresh name / address / Friday's hours / `$$$$ in USD`, the **Google Maps** attribution beneath, the cross-border notice, both votes |
| `02-photo-source-opens-outside.png` | The source route leaves Twinnin; the top activity became **Google Maps** — which then asked for **its own** location permission (declined; recorded in C17) |
| `02-photo-source-on-google-maps.png` | The same photograph on Google Maps, credited |
| `03-other-options-attributed.png` | Further Google options, each attributed |
| `04-picker-choose-first.png` | Google mode: **no "Anywhere" row**; "Choose an area and a kind of place / Twinnin searches the area you choose. It never uses where you are." |
| `04b-picker-chosen-area-and-kind.png` · `05-picker-google-results.png` | Montréal — Plateau × Cafés: **real results, name and address only, "Google Maps" beneath** |
| `06-propose-with-google-venue.png` · `07-proposed-google-option.png` | The chosen venue **arrives back** on the proposal (defect 5 fixed); the proposed option renders fresh Google details. Database read-back: `CA-QC` **from Google**, `CAD` from our policy, **every display column null** |
| `08-media-band-180pct.png` · `08b-attribution-180pct.png` | **180% text**: nothing truncates; the attribution holds at its **16sp ceiling** while body text scales |

**Goldens** (both modes): provider picker before choosing and with results; the media band;
the media band in **fr-CA at 180%**; the **approved no-photo state**. The goldens use a
**synthetic** gradient, never a stock venue photograph.

---

## 7. The 18-item checklist

| # | Item | Evidence |
|---|---|---|
| 1 | Real Google venue search | E2E §2 (real bars, Downtown Toronto and Manhattan); device `05` |
| 2 | User-chosen area, no device coordinates | Search body keys asserted (`places_test.ts`); NY coordinates on a Toronto search ignored (E2E); no Anywhere in Google mode (device `04`) |
| 3 | Venue selection | E2E §3; device `06`/`07` with DB read-back |
| 4 | Fresh details retrieval | E2E §4; display fetched per view (device) |
| 5 | Jurisdiction propagation | Read from Google, not the request — a lying body (`CA-AB`, `USD`) changed nothing (E2E §3) |
| 6 | Drinking-age interaction | Manhattan bar → 21; dinner at a bar not gated; custom at a bar cannot be talked down — after 0068 |
| 7 | Cross-border | Ontario pair + Manhattan venue → notice (E2E; device `01`) |
| 8 | Venue currency | CAD / USD from policy; `$$$$ in USD` on device |
| 9 | Google attribution | "Google Maps" under every Google block, untranslated, 12–16sp clamp (tests, device, goldens) |
| 10 | Photo attribution / source | Credit on scrim, linked; source route opens Google Maps (device `01`, `02`) |
| 11 | Missing-photo state | No band, typographic treatment, no stand-in (golden; unit) |
| 12 | Booking separation | Confirmed on a Google venue → booking `none`, no reference, no invented booking link (E2E §5) |
| 13 | Safe external links and fallback | https-only, credentials refused; real launcher wired (defect 3); failure said on both surfaces (defect 4) |
| 14 | M3 §2.6 media band | **Resolved and evidenced** — §9 |
| 15 | Provider error / offline | Timeout → retryable; stale → said and still votable (E2E planted a stale ID); unavailable/offline → "We could not load venues", plan unaffected (unit, golden) |
| 16 | Accessibility | Every control resolved by its semantic label on device; credit and links are `link` semantics with 48dp targets |
| 17 | 180% text | Device `08`, golden fr-CA 180% |
| 18 | Localization structure | 15 new strings in en **and** fr (authored, pending the same human tone review); "Google Maps" deliberately not in the catalogue; Google's French hours for a fr-CA participant (E2E) |

---

## 8. Deviations from the design — stated, not smoothed

1. **"Anywhere" exists only in fixture mode.** A Google search needs an area name to send.
2. **Search results show name and address only**; hours and price arrive with the option, to
   keep searches at Text Search Pro.
3. **A category chooser was added to the picker** in Google mode (six categories, data-driven).
   One search per area and category, rather than six searches for `custom`.
4. **Attribution is the text "Google Maps", not the logo** — under the policy's "space is
   limited" allowance. **Open for production.**
5. **Ruled-row 54pt thumbnails (M3 §2.6) are not built.** Each would be a photo request per row
   and an attribution problem at thumbnail size; only the emphasised band has a photograph.
6. **`venues_booking_e2e.py` now refuses to run outside fixture mode** (NOT RUN, exit 2). Its
   fixture properties are proven in fixture mode (32/0); Google mode's are in `places_e2e.py`.
   Not weakened — guarded, so it can no longer fail or pass for the wrong reason.
7. **Two colour tokens added** (`ProviderMarks.googleMaps`: white / `#1F1F1F`) because Google
   mandates those exact values and no Nocturne ink matches. Third-party marks only.

---

## 9. M3 §2.6 — resolved

The emphasised option — the one both people chose — carries the **venue's own Google
photograph** as a **bleed band** (no radius, no border, no shadow, 168dp), with a warm scrim,
the photographer's linked credit on it, and a quiet route to the source photo beneath. The
time and details stay in type below the band, so the decision remains the subject. **Without a
photograph there is no band** and the typographic treatment is the approved state. **No stand-in
imagery anywhere.** Evidenced on device with real Google data (`01`, `08`) and in goldens.

---

## 10. Unresolved compliance items — open, not inferred

| Item | State |
|---|---|
| **Direct device photo fetch (C17 X12b)** — the device loads the photo from Google's CDN, so **the person's IP, user agent and request time reach Google** | **OPEN.** Proxying through our function would remove it; not decided |
| **Attribution treatment** — text, not logo | **OPEN** for production |
| ~~Persistent alcohol classification derived from Google place types~~ | **RESOLVED at M9-B.1** — no venue-level classification is kept; types are transient (0069). Twinnin's per-option decision remains, as ours |
| Google Maps Platform **data-processing terms** in writing | **OPEN** (C17 X12a) |
| **Production key**, separate from DEV, with its own quotas | Not created |
| **Bearer-key risk** — no enforceable application restriction | **OPEN**; mitigated by secret storage, API restriction, zero caps and rotation only |
| Google Maps app's own **location prompt** when following a required source link | Recorded in C17; outside Twinnin |

**Carried forward unchanged:** Supabase DPA; D-M4-12; CR-046; production keyless FCM sender
runtime; Google/FCM DPA and C17 production requirements; LiveKit's ten contractual questions,
Scale tier and Canadian pinning; primary-source drinking-age verification (all 64 rows
`dev_fixture`); the fr-CA ratchet (150 strings); human tone review of M9-B's French.

**M9-C is not begun. M10 is not begun.**
