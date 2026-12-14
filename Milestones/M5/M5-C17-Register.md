# M5 — Subprocessor and Cross-Border Processing Register (C17)

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | **PARTIAL — awaiting the platform's current subprocessor list under the DPA** | 2026-10-15 | Product owner / Privacy / Legal |

M0 **C17**, blocking: cross-border processing and international subprocessors are
documented **independently of the primary data region**. M5 exit criterion 10.

> **M0 C8a applies throughout: Canadian primary storage is never represented as removing a
> privacy assessment or a transfer obligation.** Quebec's Law 25 obligation attaches to
> transfer **out of Quebec**, not out of Canada — so an Ontario-hosted service is already a
> transfer for a Quebec user, before any of the entries below.

**This register exists because the region verification found that the primary region is
not the whole story.** Three categories of processing leave Canada on a platform whose
database, auth, storage and backups are all in `ca-central-1`.

---

## 1. What stays in the primary region

Verified against the vendor's documentation (`M5-Canadian-Region-Verification.md`).

| Component | Location | Evidence |
|---|---|---|
| Primary PostgreSQL database | `ca-central-1` | Vendor residency resource |
| Auth service | `ca-central-1` | Same |
| Object storage (profile media) | `ca-central-1` | Same |
| **Backups** | `ca-central-1`, **"alongside backups"** | Same — **answered separately from the database, as required** |
| Audit ledger | In the primary database | By design — it is a table, not a log stream |
| Location cells | In the primary database | By design — and no precise coordinate exists at all |

**O-1 remains open:** written confirmation under the DPA that database **and backup**
residency are both `ca-central-1`, stated separately, and that no backup copy or replica
rests outside Canada. Published documentation is not a contractual commitment.

---

## 2. Cross-border processing — the register

| # | Processing | Destination | Data categories | Basis | Controls | Status |
|---|---|---|---|---|---|---|
| **X1** | **Operational logs** — ingested and stored by the platform | **EU data centres** | Diagnostics. **No personal data, by rule** | Vendor DPA incl. SCCs | **Rule 50 scrubber** (deny-by-default on field names and value shapes) + CI gate blocking bypass routes. 12 unit tests | **Accepted, D-M5-04** |
| **X2** | **Platform telemetry, service metadata, performance metrics, platform health** | Outside the region; vendor states Singapore and US transfers under SCCs | Operational metadata, not application data | Vendor DPA incl. SCCs | Not under our control. Documented, not mitigated | **Accepted** |
| **X3** | **Edge function execution** | **Global by default** | Would include personal data if unpinned | — | **Pinned to `ca-central-1`** (D-M5-06). `assertRegionPinned()` **refuses to serve** from an unexpected region. **CR-053 (2026-11-19):** the platform DID place 4 of ~1,200 DEV invocations outside the region despite `x-region`; the guard refused all four. The client now retries only safe-to-repeat calls; the written question to Supabase is drafted, unanswered | **Mitigated to in-region** (placement itself NOT guaranteed by the platform — open) |
| **X4** | **Object CDN caching** | Potentially outside the region, depending on configuration and viewer location | Profile media = personal data | — | **No public caching of personal media** (D-M5-05). Signed, non-cached delivery; CDN for non-personal assets only | **Mitigated to in-region** |
| **X5** | **FCM** (push delivery) | Google infrastructure, multi-region | Notification payloads: a **class**, a **counterparty display name**, and **opaque ids** | Google DPA | **AMENDED AT M8-C, 2026-11-14 — see note below.** Payload carries a class, a display name and opaque ids. **Never** a message body, a game answer, a chemistry value, a report narrative or any block information: `app.notifications` has **no column** that could hold one, the template constraint refuses a content placeholder, and `tests/ci/notification_payload.sh` fails the build if a notification path can reach any of them. **WIRED AND PROVEN ON REAL DEVICES, 2026-11-15** — `TWINNIN_PUSH_PROVIDER=fcm`, Firebase project `twinnin-513703`. **DEV only; the hosted sender runtime is NOT built** (see the X5a note) | **Open — DEV delivery proven; production sender runtime, Google DPA confirmation and data-routing answers outstanding** |
| **X6** | **Crashlytics** | Google infrastructure, multi-region | Stack traces | Google DPA | Must carry **no profile content and no prompt text**. *Not yet integrated* | **Open — not yet wired** |
| **X7** | **Firebase Analytics** | Google infrastructure, multi-region | Event metadata, jurisdiction- and locale-segmented | Google DPA; consent per jurisdiction | **No answer payloads, no intimate content, no location values.** Aggregate only. *Not yet integrated* | **Open — not yet wired** |
| **X8** | **Age-assurance provider** | **Unknown — no vendor selected** | Biometric templates, document images, liveness captures | To be established | **Artefacts never enter our database** (FDD E5). Provider-held custody preferred (D-M5-14); destruction confirmable | **Blocked — M0 C3** |
| **X9** | External counsel | Canada / US | Legal instructions; no bulk personal data | Professional engagement | Scoped to findings | **Not yet engaged** |
| **X10** | fr-CA translation provider | Canada (Québécois reviewer) | Prompt source content. **No user-generated content, ever** | Service agreement | Rule 9: user content is never machine-translated and never sent to a translator | **Not yet engaged** |
| **X11a** | **LiveKit — realtime MEDIA** (the call itself: audio and video packets) | **Production target: `canada` realtime region.** Development: self-hosted, local | **Call audio and video.** The most intimate content in the product | LiveKit DPA §2.5 pins User Content to the selected realtime region. **Written confirmation outstanding** | **E2EE**: media is encrypted with a per-call 256-bit key minted by our domain layer and never sent to LiveKit, so the SFU relays ciphertext. **Recording and transcription OFF** and unreachable: the join grant sets `roomRecord: false`, there is no column a recording reference could occupy (0053), and `tests/ci/calling_privacy.sh` fails the build if an egress or transcription API appears anywhere | **Selected · development integration authorized · production contractual gate OPEN** |
| **X11b** | **LiveKit — SIGNALLING** (session negotiation, ICE, participant join/leave) | **Production target: `canada`.** **Whether signalling pins end-to-end is NOT established** | Session negotiation metadata; IP and network candidates | Same DPA. **Written confirmation outstanding (question 6)** | Short-lived, room-scoped, participant-scoped tokens. No reusable credential in the client. The token grants `roomJoin` on one room and nothing else | **Open — pinning unconfirmed** |
| **X11c** | **LiveKit — METADATA, ANALYTICS, OBSERVABILITY, TELEMETRY** | **US (default) or EU Frankfurt ONLY. Canadian storage is NOT currently established.** Immutable at project creation | Session metadata, room/participant records, IP and device metadata, service telemetry | Same DPA | **This is the entry that must never be described as Canadian.** Published retention: observability 30 days + 30 days backups; telemetry 60 days. **Whether telemetry can be disabled is NOT established.** Media content itself is "deleted after delivery" because recording and logging are off | **Open — and NOT mitigable to in-region on present evidence** |
| **X11d** | **LiveKit — SUPPORT ACCESS** | **Not established** | Whatever a support interaction exposes — potentially session metadata | Same DPA | None yet. Access locations and controls are question 4 of the contractual gate | **Open — unknown** |
| **X11e** | **LiveKit — SUBPROCESSORS** | **All published subprocessors are US.** The DPA additionally names AWS and Linode as processing locations; **neither appears on the published subprocessor list** | Inherited from X11a–X11d | Same DPA | **The discrepancy is recorded as a discrepancy, not resolved.** It is question 5 of the contractual gate | **Open — documented inconsistency** |
| **X12a** | **Google Maps Platform — Places API (New), SERVER calls** (venue search, selection, render-time details, photo URL) | Google infrastructure; **no region selection exists for Places**. Our side of every call is an Edge Function pinned to `ca-central-1` | **Sent:** a text query of a category word and a search-area NAME (`bars in Downtown Toronto, ON`), an optional single place type, a language code, a region code (`CA`/`US`), a field mask, and a place ID or photo resource name. Plus what any HTTPS request carries: our function's egress IP and our project's API key. **Never sent:** a user id, account id, device id, the user's IP, any coordinate or cell, the counterparty, the plan, the note, or the date. **Received:** place IDs, display content, address components, the place type, price level, hours, website and Maps URIs, and Google's own photo URL | Google Maps Platform Terms of Service and Service Specific Terms; **Google Maps Platform data-processing terms to be confirmed in writing** | **Kept (M9-B.1):** the place ID, the Twinnin search AREA it was chosen in, and Twinnin's jurisdiction and currency for that area. Google's address components and types are **transient** — used inside one request to refuse a place outside the area and to evaluate the alcohol override — and never stored; a deferred trigger refuses to commit a Google venue row holding a type-derived classification. Every display field is refused by a table constraint (`venues_provider_holds_no_display`, 0067). No search is recorded anywhere and there is no table to record one in. Rule 50 now denies place, venue, area and query fields by name and refuses any value shaped like a Google API key. Key server-side only. See the X12 note | **Open — DEV only; written data-processing terms outstanding** |
| **X12b** | **Google — PHOTO bytes, fetched by the user's DEVICE** (the M3 §2.6 media band only) | Google's image CDN (`lh3.googleusercontent.com`) | **The device's IP address, user agent and request time reach Google** when the emphasised option's photograph renders. No Twinnin identifier, no key and no coordinate is in that request | As X12a | One photo per plan view, for the emphasised option only — no other row requests one. **This is the one M9-B flow in which a person's device contacts Google directly**, and an IP is a coarse location signal. Proxying the bytes through our function would remove it; that is an open decision (X12 note), not a default | **Open — decision required before production** |
| **X13** | **Independent penetration-test assessor** (M11-F, decision 5, 2026-11-18) | **Unknown — no vendor selected.** Preference: Canadian-resident testers and Canadian report storage; any other location is recorded here BEFORE engagement | **DEV only, synthetic `.invalid` accounts only.** Test-account credentials issued for the engagement; findings reports naming endpoints and behaviours. **No real personal data exists to expose** (CR-049 not approved). Source access only if grey-box scope is approved | Engagement letter + NDA + rules of engagement; DPA if any personal data could ever be in scope | Scope, accounts and access are issued **only after product-owner approval**; credentials revoked and test accounts deleted at the end; reports stored in-region; no testing of production (none exists) or of third parties' infrastructure (Supabase, Google, LiveKit) without their written permission. Criteria in `M11/M11F-Security-Plan.md` §6 | **Selection begun — not engaged, no access granted** |
| **X14** | **Temporary US latency probes** (M11-F, approved 2026-11-18 within a US$2 ceiling) | Google Compute Engine **us-east1** and **us-west1**, project `twinnin-513703`; each VM self-deletes after **≤ 2 h** (`max-run-duration`, `DELETE`) | **Synthetic only:** three `.invalid` users' short-lived access tokens (expire within the hour) and the publishable key, in instance metadata; response timings. **No service key, no database address, no real person's data** | Google Cloud terms (DEV project) | No service account or API scopes; project SSH keys blocked; nothing listens; results leave via the serial console; deletion verified by listing instances and disks afterwards. **Not provisioned until `gcloud` is re-authenticated and the live-price ceiling check passes** | **Executed 2026-11-19 02:07–02:11 UTC; both VMs and disks DELETED and verified (instances, disks, addresses all empty; audit log insert/delete pairs)** |
| **X15** | **Twilio — SMS delivery to a trusted contact** (M9-C candidate; added M11-B E8, 2026-11-19) | **United States** (Twilio); exact processing and storage locations to be confirmed in writing | A **third party's** phone number (someone who never signed up) and the approved neutral message; delivery metadata | DPA incl. cross-border terms — **not requested** | Consent design (the contact must AGREE first, M9-D); neutral message only; details purged when the purpose ends (`app.purge_checkin_contacts`). **This entry authorizes nothing: production contact delivery stays fail-closed** | **Candidate under evaluation — not integrated, not active** |
| **X16** | **Twilio SendGrid — email delivery to a trusted contact** (M9-C candidate; added M11-B E8) | **United States**; locations to be confirmed in writing | A **third party's** email address and the approved neutral message; delivery metadata | DPA — **not requested** | As X15. **This entry authorizes nothing** | **Candidate under evaluation — not integrated, not active** |
| **X17** | **Google Play Age Signals / Apple Declared Age Range** — platform age signal (added M11-B E8) | Provider-side on the device's platform; the **returned range** reaches our server for one request | An age **range** assertion (never a birthdate). DEV: `app.platform_age_signals` holds availability only — **0 returned values stored** | Store/platform terms; **Google Play prohibits long-term storage of age data** (rule 66) | Boundary built, **no native integration wired** (M11/M12); persisted only where policy permits; **provider-specific storage requirements to be obtained before any period is chosen** | **Open — not wired; storage limit to be confirmed** |
| **X18** | **Google ML Kit — on-device face detection** (CR-086, 2026-12-11: guides the video-verification capture only — face position, head angle, eyes open, lighting) | **On the device.** The camera frames are analysed locally and **never leave the device through ML Kit**. Google states the SDK may contact Google to fetch model/compatibility updates and may send **usage and performance metrics** | Frames: none leave the device. Metrics: SDK/API usage, performance and device information as Google's ML Kit terms describe — **no image, no face data, no Twinnin identifier** | Google APIs Terms / ML Kit terms (to be reviewed) | Used ONLY to guide the capture; its output is **never an approval signal** (rule 6, CR-073) — a human decides. DEV only. Whether the metrics can be disabled, and where they are processed, to be confirmed in writing | **Open — terms review and metrics opt-out required before beta/production** |

**X1 is the entry that changed a plan.** The M5 gate document asserted that operational
logs "must stay in the Canadian region". They cannot on this platform. The assertion was
wrong; the decision (D-M5-04) is to accept EU log storage under the DPA/SCC basis **with
the no-personal-data rule made load-bearing rather than advisory** — which is why that rule
is enforced in code and in CI rather than in a style guide.

---

## 3. Per-regime assessment

| Regime | Position |
|---|---|
| **Quebec Law 25** | Obligation attaches to transfer **out of Quebec**. Every entry above is a transfer, **and so is in-Canada hosting outside Quebec** (C8a). A privacy impact assessment is required and is **outstanding, pending counsel** (M0 C5) |
| **PIPEDA** | Accountability for transfers to third parties for processing; comparable protection and transparency. Entries X1–X4 are platform-inherent; X5–X8 require their own assessment |
| **US state regimes** | Processor/sub-processor terms and consumer rights. Deletion rights interact with X1 only to the extent logs carry personal data — which by rule they do not |
| **Illinois BIPA / Texas CUBI** | Bite at **X8 only**. Resolved structurally: artefacts never enter our estate, destruction is confirmable and audited. Vendor selection is blocked until counsel's opinion (M0 C3) |

---

## 4. What is not yet in this register, and why

| Gap | Reason | Blocks |
|---|---|---|
| **The platform's current subprocessor list and processing locations** | Requested under the DPA (**O-3**); not yet received | **C17 completeness.** It is why this document is v1.0 PARTIAL |
| Realtime capacity and failover routing (**O-2**) | Not published; requested | A failover that crosses the border would be an unregistered transfer |
| Age-assurance provider (X8) | No vendor selected (C3) | Its own entry, a DPA, and a BIPA/CUBI assessment |
| Quebec PIA | Pending counsel | A jurisdiction reaching `public` |
| Retention periods per category | Pending counsel (C16) | Policy **rows**, not schema — the structure holds them already |

**None of these blocks M5 implementation. All of them block a jurisdiction reaching
`public`.**

---

## 5. Standing requirements

1. **A new subprocessor is a register entry before it is a dependency**, not after.
2. **Any component that processes personal data outside `ca-central-1` requires an entry
   and a basis** — and if it cannot have one, it is not used.
3. **The no-personal-data-in-logs rule is a transfer control**, not hygiene. Weakening it
   widens X1 from diagnostics to intimate personal data.
4. **Unpinned function execution is a residency defect**, because the platform default is
   global. The code refuses to serve rather than running in the wrong country.
5. Canadian primary storage is **never** represented as removing an assessment (C8a).

---

## 6. Status

**Partial and honestly so.** Every component we control is registered and mitigated.
The two items that keep this document from complete are both waiting on the vendor's
written answer, and that request should go out with the counsel engagement because it is
the same conversation.

### X12 note — what Google Places actually receives (M9-B, 2026-11-17)

**Written BEFORE the first real Places request, as standing requirement 1 demands.** Every
statement here is about what our code sends, verified by `places_test.ts` (the search body's
keys are asserted exactly) and `log_test.ts` (the logging controls), not about what Google
says it does with it.

**The flow.**

```
device ──(area id, category)──> dates-venues  [ca-central-1] ──(area NAME, category word)──> Google
device ──(place ID)───────────> dates-option  [ca-central-1] ──(place ID)──────────────────> Google
device ──(option id)──────────> dates-venue-details [ca-central-1] ──(place ID, photo name)─> Google
device <──────────────────────── Google image CDN  (photo bytes — X12b)
```

**What makes the search location-free.** The person CHOOSES an area from a list; the area's
provider phrase (`app.search_areas.provider_query`) is a place name and the only location
signal that leaves us. No `locationBias`, no `locationRestriction`, no coordinates — even
though Google accepts them and would rank better with them. The selection call re-reads the
venue's location FROM GOOGLE rather than accepting one from the device, so a client cannot
choose its own drinking-age jurisdiction.

**What Google can correlate.** Our project's requests over time, from our function's egress
IP: which areas and categories are searched, and which places are selected or viewed. It
cannot attribute any of them to a person from what we send. **It can attribute X12b photo
fetches to a device IP**, which is why X12b is its own row.

**What we keep (revised at M9-B.1).** A place ID (Google permits indefinite storage and
recommends a refresh after twelve months; `app.venues.ref_checked_at` records when we last
confirmed it), and the **Twinnin search area** it was chosen in. The venue's jurisdiction and
currency come from that AREA and our policy — **never from Google**. Google's address
components and types are used inside the proposal transaction and discarded: the address can
only REFUSE a place outside the chosen area, and the types only decide the M9-A venue
override for that one evaluation. **No venue-level classification derived from Google is
kept.** What persists is Twinnin's decision on the option itself — the record of the rule we
enforced.

**The data flow, as the product states it:** Flutter → Twinnin backend → Google Places, for
search, selection and details. For the emphasised option's photograph, **the device fetches
the image directly from Google's image CDN**, which exposes ordinary network metadata — the
device's IP address, user agent and request time — to Google (X12b). Opening the source
photo or "Open in Google Maps" hands the person to Google Maps, which is **Google's own
behaviour outside Twinnin**. **Twinnin never detects a precise location for venue search:
the area is chosen by the person, and no coordinate or location permission exists anywhere
in the path.**

**The credential.** An API key, restricted to the Places API (New) only. **Google's
application restrictions cannot bind it to Supabase Edge Functions**: Supabase states its
functions have no static egress IP, so the IP restriction Google recommends for server keys
is unavailable without an outbound proxy. The key is therefore a bearer credential protected
by secret storage, API restriction, per-minute quotas and rotation — and is described that
way rather than as more strongly bound than it is.

**Observed on device, 2026-11-17.** Following the required "view this photo on Google Maps"
route hands the person to the Google Maps app, which then asked for **its own** location
permission. That request is Google's, made outside Twinnin under the person's own Maps
account; Twinnin sends no location. It is recorded because a person may experience it as part
of our flow.

**The classification input changed (0068):** selection now reads the venue's full `types`
list, not its primary type. **Neither is stored (0069).**

**Open before production:** Google Maps Platform data-processing terms in writing; the X12b
proxy decision; a production key separate from DEV; the derived-classification reading.


### X5a note — what was actually configured, and what Google now holds (M8-C, 2026-11-15)

**The project.** Firebase `twinnin-513703`, created for DEV. **Google Analytics was declined
at project creation**, and the Android manifest additionally declares
`firebase_analytics_collection_enabled=false` and
`google_analytics_adid_collection_enabled=false` — the Messaging SDK reports delivery metrics
to Analytics where it can, so the absence is a stated decision rather than an omission that a
future dependency could quietly reverse.

**What crosses the border on every push**, confirmed against the running code rather than
inferred: the **device registration token**, the **finished title** (`New message from
{name}`), and **opaque routing ids** (notification class, conversation id, connection id).
Nothing else. The sender has no access to a message, an answer, a chemistry value, a consent
decision or a report narrative.

**A device identifier is held by Google, and saying otherwise would be wrong.** An FCM
registration token is itself a device-scoped identifier, and the Firebase Installations
service underpins it. An earlier draft of this note claimed that declining the
installation-id API meant no Google-held identifier; **that was incorrect and is corrected
here**. What the app does not opt into is the FID *direct-send* API — not the existence of
identifiers. The mapping from token to Twinnin account exists **only in our database, under
RLS**; Google never receives it.

**Authentication holds no key.** The organization enforces
`iam.managed.disableServiceAccountKeyCreation`, and no service-account private key was
created, downloaded or stored. The sender uses a **short-lived token** obtained by
impersonating `twinnin-fcm-sender` (role `roles/cloudmessaging.admin` only), which expires in
about an hour. No Google credential exists in the repository, in `.env`, or in the Flutter
client — the client's only privilege is to receive a token and offer it to our own endpoint,
which decides whether it may be registered at all.

**WHAT IS NOT PROVEN, and must not be reported as proven.** The **hosted** dispatcher cannot
send. Supabase Edge Functions have no Google-attested identity, so there is no keyless path
from them; the DEV proof ran the deployed sender code **locally** against the hosted database
and real devices. **Local execution is not hosted execution** (rule 60). The production
target is a keyless Cloud Run sender in Montréal running as this same service account,
approved in direction only and **awaiting billing and infrastructure approval**.

**Still outstanding for this entry to close:** the Google Cloud / Firebase Data Processing
Addendum confirmed for this account, the subprocessor list recorded, and the production
sender runtime built and verified. **FCM has no region selection** — message routing is
Google's global infrastructure, outside Canada — and that is a fact to record, not a setting
to configure.

### X5 note — what the payload actually carries (M8-C, 2026-11-14)

This entry originally read *"payloads are opaque references, resolved in-app"*. That is
**stricter than what was approved and built**, and the register is amended to say what the
code does rather than left to disagree with it.

The product owner's M8-C instruction is explicit: *"For chat, default to privacy-safe copy
such as **New message from [Name]** rather than sending the full message body in the push
payload."* So a payload carries a **counterparty display name**.

**That is a deliberate trade and it is worth stating plainly: a display name in a push payload
tells Google's delivery infrastructure that this account is in contact with someone of that
name.** It is what makes a notification worth tapping, and it is a far smaller disclosure than
a message preview — but it is personal data leaving Canada, and it is not nothing.

The alternative — a data-only push the app resolves in the background — would keep the name
inside Canada. It was not built because it is unreliable on iOS, where a data-only message is
not guaranteed delivery, and because the instruction named the copy. **If that trade is to be
revisited, this is the entry to revisit it from.**

**What is mechanically impossible**, rather than merely forbidden:

* `app.notifications` has **no `title`, `body`, `preview`, `payload` or `message` column**, so
  intimate content cannot be queued even by accident;
* `notification_templates_no_content_placeholder` **refuses** a template that interpolates a
  message, an answer, a prompt, a chemistry value, a reason or a narrative;
* `app.notification_class` has **exactly two values** and none for a block, a Keep Talking
  decline or an engagement prompt, so none can be sent;
* `tests/ci/notification_payload.sh` fails the build if the dispatcher or the push transport
  can reach message, answer, chemistry or report content.

**Status is still OPEN.** No Firebase project exists, no credentials are held, and
`TWINNIN_PUSH_PROVIDER=stub` — the stub throws if it is ever reached in production. **A
subprocessor is a register entry BEFORE it is a dependency**, so selecting FCM in earnest
needs: the project provisioned, the Google DPA and subprocessor terms reviewed, and this entry
closed. None of that was done here, and none of it is claimed.

---

### X11 note — media residency is not metadata residency (M8-D, 2026-11-15)

**The one sentence this entry exists to prevent: "LiveKit keeps our data in Canada."**
It is not true, it would not survive a Law 25 assessment, and the product owner's
instruction at the provider gate was explicit that the two must never be collapsed. So
LiveKit is registered as **five entries, not one**, because the five have five different
answers:

| | Canada? | Established by |
|---|---|---|
| Realtime **media** (X11a) | **Yes, as a production target** | A `canada` realtime region exists; DPA §2.5 pins User Content to it. **Not yet contractually confirmed for us** |
| **Signalling** (X11b) | **Target, end-to-end unconfirmed** | Nothing yet |
| **Metadata / telemetry / observability** (X11c) | **No. US or EU only** | LiveKit's published data-region options, immutable at project creation |
| **Support access** (X11d) | **Unknown** | Nothing |
| **Subprocessors** (X11e) | **No — all US**, with an unexplained AWS/Linode discrepancy | Published list vs the DPA's own text |

**What is genuinely strong here, and worth saying plainly:** the call content itself is the
part that matters most, and it is the part with the best answer. Media is end-to-end
encrypted with a key LiveKit never receives, recording and transcription are off and
structurally unreachable, and LiveKit's DPA states User Content is *"deleted after
delivery, except where Customer enables recording or logging"* — which we do not. So the
provider relays ciphertext it cannot read and retains none of it. What crosses the border
is **metadata about calls**, not calls.

**What is open is open.** Five of the ten contractual questions are not answered by any
public document: IP and device metadata processed, session-analytics retention, whether
telemetry can be disabled, support-access locations, and the subprocessor discrepancy.
Per standing requirement 1, **a subprocessor is a register entry before it is a
dependency** — this is that entry, and its status says what is true: selected, development
integration authorized, production contractual gate open. **No claim above may be reported
as answered until written vendor evidence exists.**

**Development does not touch LiveKit's infrastructure at all.** M8-D was built and verified
against a **self-hosted LiveKit server running locally** (Apache 2.0, the vendor's own
image, development key pair). No LiveKit account exists, no plan is purchased, no Scale
tier is activated, and no call data has reached LiveKit Cloud. The production path —
activate the tier, pin the region, verify the live project configuration, re-run the
residency and routing evidence — is listed in §5 of the M8-D checkpoint and is gated on
this entry closing.

**The exit this register relies on.** LiveKit is Apache 2.0 and self-hostable, which is why
X11c being unmitigable on present evidence is a recorded risk rather than a blocker: if the
metadata answers prove unacceptable, the media server runs in `ca-central-1` under our own
control. No other candidate at the provider gate had that floor.
