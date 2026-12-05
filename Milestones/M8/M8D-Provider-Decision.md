# M8-D — Calling provider selection (rev 2)

**Status** At the provider-selection approval gate. **No account, no SDK, no purchase, no C17
entry, no implementation.** Revised 2026-11-14 after the gate was not approved.

**Recommended: LiveKit. Fallback: Daily.**

---

## 0. Correction to rev 1

**Rev 1 said Twilio Programmable Video was disqualified by a 5 December 2026 end of life. That
was wrong.** Twilio **reversed** the EOL on **21 October 2024** — changelog entry *"Twilio
Video Will Remain a Standalone Product"*, which states that Twilio "reversed our earlier
decision to retire Twilio Video in 2026."

The product is demonstrably alive: docs updated 2026-07-14, pricing "current as of October
2026", and shipped features through 2025–2026 (real-time transcription GA Nov 2025, virtual
backgrounds Dec 2025, Samsung browser Apr 2026, Node.js Media SDK beta Sep 2026). It is
marketed to new customers with a "Start for free" CTA.

**The EOL argument is removed and Twilio is restored to the comparison.** It is now the
primary alternative, and it loses on different grounds — which are stated below and are
weaker than an EOL would have been, but still decisive.

---

## 1. Media residency vs metadata residency — the distinction that matters

These are two different guarantees, and rev 1 blurred them.

| | **LiveKit** | **Twilio Video** |
|---|---|---|
| **Realtime media + signalling residency** | **Canada: YES.** Region group `canada`, **2 locations, in-region redundancy**, published static IPs (143.223.88.0/21, 161.115.160.0/19, 153.57.128.0/18), regional DNS `<subdomain>.canada.rtc.livekit.cloud`. The DPA §2.5 states pinning processes *"User Content, including audio, video, text, and session metadata"* in the Pinned Region | **Canada: NO.** Media regions are au1, br1, de1, ie1, in1, jp1, sg1, **us1 (Virginia), us2 (Oregon)**. There is no Canadian media region |
| **Stored project / observability data residency** | **Canada: NO.** The only data regions are **United States (default) and European Union (Frankfurt)**. Chosen at project creation and **immutable**. DPA: observability and telemetry are *"stored and processed in the United States or Europe"* | **Canada: NO, and no regional residency for Video at all.** Twilio Regions are US1, IE1, AU1 — and **Programmable Video does not appear in the IE1 or AU1 product lists**. Access-token API keys **must be US1**. Subprocessor list: AWS, Programmable Video, **USA** |

**So the honest statement is:** LiveKit can keep the **call itself** — audio, video and session
metadata — inside Canada. It **cannot** keep observability, telemetry and account data inside
Canada; those sit in the US or the EU. Twilio keeps **neither** inside Canada.

That is still a real difference for this product. Under Law 25 the obligation attaches to the
transfer, and the transfer that matters most is the **content of an intimate call**. Moving
that into Canada while telemetry remains American is a meaningfully better position than
having all of it in Virginia — but it is **not** "all our data is in Canada", and it must not
be written down as if it were.

### The ten questions, answered

| # | Question | Answer |
|---|---|---|
| 1 | What is processed in the Canadian realtime region | **Documented.** DPA §2.5: *User Content — audio, video, text, and session metadata* — for realtime media transport, signalling and delivery |
| 2 | What leaves Canada | **Partly documented.** Observability + telemetry (US or EU). All subprocessors are US-located. **Whether any pinned media/signalling path leaves Canada is NOT DOCUMENTED** |
| 3 | Room/session metadata retained | **Partly.** Participants get *"randomly-generated identifiers"*. **Session-analytics retention is NOT DOCUMENTED** |
| 4 | Analytics / observability retained | **Documented.** Observability **30 days** + up to **30 days** of backups. Telemetry **60 days**. Session analytics outside agent observability: **NOT DOCUMENTED** |
| 5 | IP / device / network metadata | **NOT DOCUMENTED.** Only random participant ids and "limited phone number metadata" are named |
| 6 | Support-access locations | **NOT DOCUMENTED.** A session can be shared with LiveKit support (Ship+) by an admin; staff locations are not stated |
| 7 | Retention periods | **Documented and good for us:** *User Content — "Deleted after delivery, except where required by law, or where Customer enables recording or logging."* Voice samples ≤12 months; account data life + 30 days |
| 8 | Can observability be disabled | **Partly.** Agent observability: yes, in project settings. **Telemetry and session analytics: NOT DOCUMENTED as disableable** |
| 9 | Can recordings / transcription / egress stay disabled | **Yes.** Egress is explicit and writes to **our own** bucket. Observability audio/transcripts off with observability. PII redaction is off by default. Egress default state: **NOT DOCUMENTED** |
| 10 | DPA / subprocessor locations | **Documented, and all United States** — DigitalOcean, Google, Oracle, Cockroach Labs (accounts DB), Datadog (logging). **Discrepancy:** the DPA names *"Google Cloud Platform, Amazon Web Services, Linode, and Digital Ocean"* as processing locations, but **AWS and Linode are not on the subprocessor list** — must be reconciled |

**Item 7 is the one that most helps us.** User Content is *deleted after delivery* unless we
enable recording or logging — and we will enable neither. The call content is not retained at
all; what persists is telemetry about it.

---

## 2. LiveKit vs Twilio

| Factor | **LiveKit** | **Twilio Video** |
|---|---|---|
| **Flutter implementation quality** | **First-party `livekit_client`**, maintained by LiveKit alongside the other SDKs | **No first-party Flutter SDK.** The only package is `twilio_programmable_video` 1.1.1 by `wolfenrain.dev`, **published 3 years ago**, whose own README says *"not maintained by Twilio"* and *"work-in-progress and should not be used for production apps"* |
| **Android / iOS SDK maturity** | First-party, both | First-party **Android and iOS SDKs are mature** — but we cannot reach them from Flutter without the dead community plugin or writing our own platform channels |
| **Voice / video reliability** | 99.99% uptime stated on every tier; multi-cloud GCP + Oracle; "under 250 ms" | Long-established; actively shipping features through 2026 |
| **Canada + US performance** | `canada` region (2 locations, redundant) + `us` (4 locations, redundant) | `us1` Virginia, `us2` Oregon; `gll` global-low-latency default. Canadian users served from the US |
| **Canadian media routing** | **Yes — pinned** | **No** |
| **Metadata / project-data residency** | **US or EU only**, immutable at creation | **US1 only** for Video |
| **E2EE** | **Yes** — *"media is encrypted by the LiveKit SDK before it leaves the client. LiveKit servers see only opaque bytes"* | **Not stated anywhere in the Video docs.** SRTP in transit; recordings encrypted at rest with an optional customer public key. **No live-media E2EE** |
| **Recording default** | Off; Egress is explicit and writes to our bucket | **Off** — *"By default, Video Recordings are disabled and no tracks are recorded"* |
| **Transcription default** | Off; separate product | **Off** — `TranscribeParticipantsOnConnect` *"Default is false"*, and client `receiveTranscriptions` defaults false. ⚠️ A Console toggle can flip it on account-wide; its default state is **not stated** |
| **Server-issued token model** | **JWT, TTL set by our application**, short TTLs recommended | **Server-minted, `ttl` configurable, max 24 h.** ⚠️ Twilio *recommends* setting ttl to the 24-hour maximum — against our short-lived requirement, though nothing forces it. **API keys must be US1** |
| **DPA / subprocessors** | SOC 2 Type II, GDPR, CCPA/CPRA, DPF; public subprocessor list, **all US** | Mature DPA; subprocessor list (Sept 2026) shows **AWS / Programmable Video / USA**; Deepgram and Google (USA) for transcription |
| **Self-hosting / exit** | **Apache 2.0 media server, SIP, Egress, Ingress and SDKs — self-hostable in `ca-central-1`** | **None.** Proprietary and hosted |
| **Vendor lock-in** | Low | High |
| **Implementation effort** | Room + server-minted JWT + first-party SDK | **Higher.** Either revive an abandoned community plugin, or write and maintain our own Android + iOS platform channels for a product that ships on Flutter only |

### Cost, with Canadian pinning priced honestly

Same assumptions as rev 1: 15% of MAU call, 2 calls, 8 min, 2 participants → participant-minutes
= 2 × session minutes; video ≈ 7.5 MB per participant-minute.

| MAU | Participant-min | **LiveKit, Canada-pinned** | **Twilio, no Canadian residency** |
|---|---|---|---|
| 1k | 4,800 | **$500** (Scale) | ~$19 |
| 10k | 48,000 | **$500** (within 1.5 M min / 3 TB) | ~$192 |
| 100k | 480,000 | **~$560** ($500 + ~0.6 TB over) | ~$1,920 |

**These two columns are not the same product.** Region pinning is a **Scale-tier feature at
$500/mo**, so Canadian media residency costs $500 from the first production call. Twilio has
no price at which it offers Canadian media residency — it is not on the menu.

The comparison that *is* like-for-like: **unpinned LiveKit** would be ~$50 at 10k and ~$215 at
100k, i.e. cheaper than Twilio at every point **and** still cheaper at 100k even with pinning.
Twilio only wins below roughly 10k MAU, and only by giving up the residency.

### Daily, as a fallback reference

Kept because it **does** materially help the decision: first-party `daily_flutter`, $0.004/min
video and **$0.00099 audio-only**, 10,000 free minutes. But its documented regions are four US
and six EU with **no Canadian region**, and "Regional Media Zones" appears on the pricing page
with no documentation of what it controls. It is a credible second choice precisely because its
residency story is *undocumented* rather than *absent* — if LiveKit's conditions prove
unacceptable, Daily is the next call to make, starting with that question.

---

## 3. Our requirements, checked

| Requirement | LiveKit | Twilio |
|---|---|---|
| No recording | ✅ Off; explicit Egress to our bucket | ✅ Off by default |
| No transcription | ✅ Off; separate product | ✅ Off by default ⚠️ account-wide Console toggle exists |
| No biometric analysis | ✅ | ✅ |
| No call-content logging | ✅ **E2EE → servers see opaque bytes**; User Content *"deleted after delivery"* | ⚠️ **No E2EE.** Twilio's media servers necessarily see decrypted media |
| Short-lived server-issued tokens | ✅ TTL ours | ✅ TTL ours ⚠️ Twilio recommends 24 h |
| Active connection required | ✅ ours | ✅ ours |
| Persistent conversation required | ✅ ours | ✅ ours |
| Both interaction-eligible | ✅ ours | ✅ ours |
| Block removes call eligibility | ✅ ours | ✅ ours |

The last four are **ours in both cases**: `app.call_eligibility` (migration 0046) answers
*active connection + persistent conversation + both interaction-eligible*, server-side, every
time. It mints nothing and names no provider. **No provider decides application eligibility.**

**One provider behaviour conflicts with our assumptions: Twilio Video has no documented
end-to-end encryption.** "No call-content logging" then depends on Twilio's conduct rather than
on cryptography. LiveKit's E2EE makes it a property of the system.

---

## 4. Recommendation

**Recommended: LiveKit.**
**Fallback: Daily.**

**Why:**

1. **It is the only candidate that can keep the call itself in Canada.** Twilio has no Canadian
   media region at any price; Daily documents none.
2. **It is the only one with E2EE**, which turns "no call-content logging" from a vendor promise
   into a property of the system.
3. **Flutter is first-party.** Twilio has no first-party Flutter SDK; the only package is three
   years old and its own README says not to use it in production. For a Flutter-only product
   that is a maintenance liability on the most latency-sensitive path we have.
4. **Apache 2.0 is the exit.** If the metadata-residency gap in §1 proves unacceptable, we can
   self-host the media server in `ca-central-1`. Twilio offers no such floor.
5. **Cheapest at scale even with pinning**, and cheaper than Twilio unpinned at every point.

**Why Twilio is second-placed rather than disqualified:** it is a mature, actively developed
product with strong native SDKs and a conventional contractual posture. If this were a native
iOS/Android codebase and Canadian media residency were not required, it would be a reasonable
choice. **Both of those conditions are false here.**

### Remaining contractual questions

**Before any SDK is added or any C17 entry written:**

1. **Does a Canadian realtime pin keep signalling as well as media in Canada, end to end** — or
   does any part of the connection path traverse the US?
2. **Is there any Canadian stored-data region**, now or on a roadmap? If not, confirm in writing
   that observability + telemetry in the US/EU is the complete list of what leaves Canada.
3. **IP, device and network metadata** — is any of it stored, where, and for how long? Undocumented
   today.
4. **Session-analytics retention** (as distinct from the documented 30-day agent observability).
5. **Can telemetry and session analytics be disabled**, not only agent observability?
6. **Support-access locations** — which countries can staff access a session or its metadata from,
   and under what controls?
7. **Reconcile the subprocessor discrepancy**: the DPA names AWS and Linode as processing
   locations; neither is on the published subprocessor list.
8. **Is E2EE available on Scale**, or Enterprise-only? The pricing table lists the row with no
   tier marking.
9. **Confirm region pinning is Scale-tier at $500/mo**, and whether it can be had lower.
10. **Confirm the data region is immutable** and that `canada` is not selectable as one — so the
    project is created once, correctly.

---

## 5. What was NOT done

No account created. No plan purchased. No SDK in `pubspec.yaml`. **No C17 entry** — a register
entry follows a decision and precedes a dependency; this document is the input to the decision.
No implementation, and no change to `app.call_eligibility`, which remains inert and
provider-independent. **M9 is not begun.**

---

### Sources

Read 2026-11-14.
**Twilio:** [changelog — Video](https://www.twilio.com/en-us/changelog?products=video) ·
[Video docs](https://www.twilio.com/docs/video) ·
[Video product page](https://www.twilio.com/en-us/video) ·
[Video pricing](https://www.twilio.com/en-us/video/pricing) ·
[media regions / IP addresses](https://www.twilio.com/docs/video/ip-addresses) ·
[global infrastructure](https://www.twilio.com/docs/global-infrastructure) ·
[regional product availability](https://www.twilio.com/docs/global-infrastructure/regional-product-and-feature-availability) ·
[recordings](https://www.twilio.com/docs/video/tutorials/understanding-video-recordings-and-compositions) ·
[transcriptions](https://www.twilio.com/docs/video/api/transcriptions) ·
[access tokens](https://www.twilio.com/docs/iam/access-tokens) ·
[sub-processors](https://www.twilio.com/en-us/legal/sub-processors) ·
[twilio_programmable_video on pub.dev](https://pub.dev/packages/twilio_programmable_video) ·
[BlogGeek, the reversal](https://bloggeek.me/twilio-programmable-video-back/)
**LiveKit:** [pricing](https://livekit.com/pricing) · [security](https://livekit.com/security) ·
[regions and endpoints](https://docs.livekit.io/deploy/admin/regions/endpoints/) ·
[data residency](https://docs.livekit.io/testing/observability/data-residency/) ·
[observability insights](https://docs.livekit.io/testing/observability/insights.md) ·
[DPA](https://livekit.com/legal/data-processing-addendum) ·
[subprocessors](https://livekit.com/legal/subprocessors)
**Daily:** [pricing](https://www.daily.co/pricing) ·
[Flutter SDK](https://docs.daily.co/docs/flutter.md) ·
[global mesh network](https://docs.daily.co/docs/guides/architecture-and-monitoring/global-mesh-network.md)
