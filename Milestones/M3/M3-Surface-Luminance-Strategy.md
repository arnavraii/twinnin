# M3 — Surface Luminance Strategy

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.2 | **APPROVED — frozen with M3** | 2026-10-15 | Product owner / Design / Engineering |

Operationalises the binding principle added at M2 approval: **Nocturne ≠ dark everywhere**
(D-M2-38). This is the governing document for M3 and the one that decides what the product
actually looks like.

Hi-fi screens: **https://claude.ai/artifact/7D6i6oBKJ1hf9T4LRdtUGv**

> **The Class A / B / C architecture and all Nocturne hard rules were approved in principle at
> the M3 review 2026-10-15.** Four surface revisions followed; none changed this model. The
> `ground.0` chrome question remains open as D-M3-08.

---

## 1. The problem this solves

A dark-first system has one predictable failure: every surface ends up on the darkest ground with
an accent button on it, because the darkest ground always "works". The result is a product that
is atmospheric for ten seconds and monotonous for the next ten minutes — and, worse, one where
the game stage no longer feels like anything special, because everything else looks the same.

**The dark in Nocturne is dramaturgical, not thematic.** It exists so that a lit stage means
something. Spending it on a settings screen is spending the product's only dramatic device on
a surface that does not need drama.

---

## 2. Three surface classes

Every screen in the 157-entry inventory belongs to exactly one class. The class decides luminance
behaviour; nothing else about the token system changes.

### 2.1 Class A — Theatre

**Always dark, immune to the system appearance setting.**

| | |
|---|---|
| Ground | `ground.0` only |
| Light | Tight pool, `scrim.stage` at the current intensity hue, heavy vignette |
| Mode | **Ignores system appearance.** A game at noon is still a lit stage |
| Surfaces | Game stage and all five renderers · answer-locked waiting · reveal · score · level complete · chemistry result · Keep Talking · session closed · active voice and video calls |

**Why calls are theatre:** a call is the other person's face, full-bleed, at close attention. A
light chrome around it would compete with a human face.

### 2.2 Class B — Gallery

**Media-led. Mode-responsive. The photography is the surface.**

| | |
|---|---|
| Ground | Media is full-bleed at `radius 0`. Passages and chrome take the **active mode's** ground |
| Daylight | Bone passages between photos. Chrome `ground.1` light |
| Dark | `ground.1` passages — **never `ground.0`** |
| Mode | Follows system appearance |
| Surfaces | Discover feed and empty states · full profile story · match celebration · connections list · chat thread · temporary match conversation · connection profile |

**The editorial rhythm this creates.** In daylight mode the profile story alternates full-bleed
photography with bone-coloured lit passages — which is a genuinely better reading experience than
photo-on-near-black, and borrows the retained Warm Analog reference legitimately rather than
switching direction.

### 2.3 Class C — Workshop

**Light-biased. Practical, text-dense, often used outdoors.**

| | |
|---|---|
| Ground | Daylight: `ground.0` bone with generous air. Dark: `ground.1` / `ground.2` — **never `ground.0`** |
| Light | Broad, soft. No vignette. No tight pools |
| Mode | Follows system appearance, but **deepens whitespace rather than the ground** in dark mode |
| Surfaces | Onboarding and account creation · age-assurance flow · profile builder and photo manager · preferences · date planning, options, voting, confirmation, booking · trusted-contact share · account, settings, privacy and data, language, premium, legal, help · safety centre · all blocking interstitials |

**Why date planning is Workshop and not Gallery.** A confirmed date is read standing outside a
venue in daylight, at arm's length, in a hurry. It is the single most likely surface to be used in
bright sun, and `M1-State-Model.md` §4 already requires it to work offline for the same reason.
Dark-on-dark there would be a usability failure dressed as atmosphere.

---

## 3. The two hard rules

> **Rule 1 — `ground.0` belongs to Class A.** No Class B or Class C surface may use `ground.0` in
> any mode. It is the theatre's floor, and spending it elsewhere destroys the contrast that makes
> the theatre work.
>
> **This includes navigation chrome.** Resolved at M3 approval (D-M3-08): the proposed chrome
> exception was **rejected**. The dark-mode tab bar uses `ground.2` with a hairline top edge,
> never `ground.0`. No exception exists, and none is to be introduced.

> **Rule 2 — one accent-filled element per screen, maximum.** `accent.ember` fills exactly one
> element: the single most important action. Everything else uses hairline, ink or ground. A
> screen with two ember fills has no primary action.

Both are checkable in review without a judgement call, which is the point.

---

## 4. The eight variation levers

Variation comes from these, **never** from adding accent colour (D-M2-38). Each M3 screen states
which levers it uses, and no two screens in the same class may rely on the same two.

| # | Lever | How it varies a surface |
|---|---|---|
| 1 | **Photography** | Full-bleed vs inset vs absent. The single biggest differentiator — a profile and a settings screen cannot look alike when one is 70% photograph |
| 2 | **Typography** | Fraunces display vs Instrument Sans only. Display presence is itself a signal: Discover and the reveal carry display; settings do not |
| 3 | **Whitespace** | `space.4` density for lists; `space.10`–`space.18` for moments. Air is how Workshop surfaces feel calm rather than dim |
| 4 | **Scale** | A 44 pt headline and a 15 pt row are different *kinds* of surface, not just different sizes |
| 5 | **Lighting** | Broad and even (Workshop) · directional from one edge (Gallery passages) · tight pool with falloff (Theatre) |
| 6 | **Motion** | Still (Workshop) · responsive to input (Gallery) · choreographed (Theatre) |
| 7 | **Composition** | Centred moment · leading-edge reading column · diptych · full-bleed with corner anchor |
| 8 | **Game material** | Light, fabric, glass, card stock, mass — Theatre only, per game |

---

## 5. The luminance map

Every M3 screen, with its class and its two primary levers.

| Screen | Class | Primary levers |
|---|---|---|
| ON-02 Welcome | C | Photography (full-bleed), scale |
| ON-04 Create your account | C | Whitespace, typography |
| ON-08 Date of birth | C | Whitespace, scale |
| ON-10 Resolving region | C | Lighting (broad), whitespace |
| ON-11 Waitlist | C | Whitespace, composition |
| ON-13 Age check explainer | C | Whitespace, typography |
| ON-14 Biometric consent | C | Typography, whitespace |
| ON-15/16/17 Capture and alternatives | C | Composition, lighting |
| PB-02/03 Photos, crop | C | Photography (inset grid), composition |
| PB-06/07 Identity | C | Whitespace, typography |
| PB-09 Preferences (F1 consolidated) | C | Whitespace, composition |
| PB-12 Interests | C | Composition (chip flow), whitespace |
| PB-17 Preview | B | Photography, scale |
| PB-18 One step left | C | Whitespace, scale |
| DS-01 Discover | B | **Photography (full-bleed)**, composition |
| DS-02 Profile story | B | **Photography + whitespace rhythm**, typography |
| DS-05 Match | B | Scale, motion |
| CN-01 Connections | B | Photography (avatars), whitespace |
| CN-04 Chat | B | Composition, typography |
| CN-09/10 Calls | **A** | Photography (full-bleed), lighting |
| DT-01/02 Plan a date, type | C | Composition, whitespace |
| DT-04/20 Venues, options, voting | C | Photography (inset), composition |
| DT-08 Cross-border notice | C | Typography, whitespace |
| DT-12/13 Confirmed, detail | C | Whitespace, scale |
| DT-16 Trusted-contact share | C | Whitespace, typography |
| PL-13 to PL-30 Game session | **A** | **Lighting, game material** |
| AC-* Account and settings | C | Whitespace, typography |
| SF-* Safety | C | Whitespace, typography |
| SY-* Interstitials | C | Typography, composition |

**Counts:** Class A **10 surfaces** · Class B **8** · Class C the remainder.

That ratio is the point. **Roughly 6% of the product is Theatre** — and that is what makes a game
stage feel like an event rather than a wallpaper.

---

## 6. How the two modes relate

Carried from `M2-Brand-And-Directions.md` §5: **the light source does not move.** Each surface has
the same notional light position and direction in both modes; only the ground and the falloff
invert. That is what keeps daylight and dark reading as one product rather than two themes.

| | Daylight | Dark |
|---|---|---|
| Class A | **Unchanged.** Still `ground.0` | Unchanged |
| Class B passages | Bone `ground.1`, light from the top edge | `ground.1`, light from the top edge |
| Class B chrome | Light, `ink.hi` dark ink | Dark, `ink.hi` light ink |
| Class C | `ground.0` bone, broad soft light, warm shadow for depth | `ground.1`/`ground.2`, broad light, no shadow |
| Media scrims | `scrim.text.light` — warms and lifts toward text | `scrim.text.dark` — darkens toward text |

---

## 7. Review tests

Added to the three in `M2-Anti-Patterns.md` §4.1:

4. **Luminance census.** For every screen, name its class. Any Class B or C surface sitting on
   `ground.0` fails Rule 1.
5. **Ember count.** More than one accent-filled element on a screen fails Rule 2.
6. **Lever distinctness.** Two screens in the same class relying on the same two primary levers
   fails — they will look alike.
7. **The daylight pass.** Every Class B and C screen is reviewed in daylight mode as its own
   design, not as an inversion. A screen that only works dark has not met D-M2-38.

---

## 8. Decisions needed

> **BINDING — resolved at M3 approval (D-M3-08).** `ground.0` remains **exclusive to Class A
> Theatre**. Class B navigation chrome, including the dark-mode tab bar, **must** use the
> appropriate Class B mode surface and must **not** use `ground.0`. The dark-mode tab bar is
> `ground.2` with a hairline top edge. The proposed chrome exception was **rejected**; the rule
> stands as originally written, and `B2-DiscoverDark` was corrected.

| # | Decision | Outcome |
|---|---|---|
| D-M3-08 | `ground.0` chrome exception | **REJECTED.** Rule 1 has no exception. Class B chrome uses the Class B mode surface |
| D-M3-01 | Three surface classes, A/B/C | **Approved** |
| D-M3-02 | **Rule 1 — `ground.0` is Theatre-only** | **Yes. The load-bearing rule.** Without it the product drifts back to black-everywhere within a sprint |
| D-M3-03 | **Rule 2 — one accent fill per screen** | **Yes.** Directly prevents "black plus ember buttons" |
| D-M3-04 | Date planning is Class C (light-biased), not Gallery | Yes — it is the surface most used in bright sun |
| D-M3-05 | Active calls are Class A (theatre) | Yes — a face at full-bleed should not compete with light chrome |
| D-M3-06 | Chat is Class B, following system appearance | Yes. Long sessions, read in bed and in daylight; forcing either mode would be wrong half the time |
| D-M3-07 | Only ~6% of surfaces are Theatre | **Yes** — scarcity is what gives the game stage its impact |

---

## 9. Status

M3 deliverable 1 of 5. **APPROVED, frozen.**
