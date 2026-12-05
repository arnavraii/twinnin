# M1 — Structured Prototype Walkthrough

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — frozen with M1** | 2026-10-15 | Product / Design / Engineering |

Structured walkthrough of the ten critical journeys the product owner specified, run against the
IA, the journey definitions and the low-fidelity prototype. Not usability research — no users were
involved. This measures **designed friction**, which is what it can honestly measure.

Counts assume the **approved D-UX-02 progressive onboarding** order.

---

## 1. Method and definitions

| Term | Definition |
|---|---|
| **Taps** | Deliberate user actions on the happy path: taps, selections, text-field entries, swipes. One field entry counts as one, regardless of characters |
| **Screens** | Distinct destinations traversed, counting sheets and interstitials |
| **Blockers** | Points where the journey cannot continue without an external dependency: an OS permission, the other user, a provider, or a verification outcome |
| **Backtracking** | Points where the designed happy path sends the user back to a surface they already passed |
| **Dead ends** | Surfaces with no onward route |

A blocker is **not** a defect. Waiting for the other person to be ready is the product. The
distinction that matters is **unavoidable** blockers (a second human, a legal gate) versus
**avoidable** ones (our sequencing).

---

## 2. Results

| # | Journey | Taps | Screens | Blockers | Backtrack | Dead ends |
|---|---|---|---|---|---|---|
| 1 | New user → profile → verification → first candidate | **38** | 31 | 4 | 0 | 0 |
| 2 | Discover → match | 3 | 3 | 1 | 0 | 0 |
| 3 | Match → game | 6 | 6 | 2 | 0 | 0 |
| 4 | Game → Keep Talking → connection | 14 | 12 | 3 | 0 | 0 |
| 5 | Connection → chat → call | 5 | 5 | 2 | 0 | 0 |
| 6 | Chat → plan date → confirm date | 13 | 11 | 2 | **1** | 0 |
| 7 | Game Now → nobody available | 3 | 4 | 1 | 0 | 0 |
| 8 | Turn-based game | 7 | 6 | 1 | 0 | 0 |
| 9 | Jurisdiction unavailable → waitlist | 7 | 7 | 1 | 0 | **2** |
| 10 | Block / report / unmatch | 4 | 4 | 0 | 0 | 0 |

**Totals: 100 taps, 89 screen traversals, 17 blockers, 1 backtrack, 2 dead ends.**

The two dead ends in J9 are **intentional and correct**: ON-09 under-18 and ON-12 waitlist
confirmed are legally terminal by design (M0 §4.1). Every other surface in the product offers an
onward route.

---

## 3. Journey detail

### J1 — New user to first candidate · 38 taps / 31 screens

```
ON-02 welcome (1 swipe-through) → ON-03 (1) → ON-04 email (1) → ON-06 code (1)
→ ON-07 password (1) → ON-08 DOB (1) → ON-10 resolving [BLOCKER: server]
→ PB-01 name (1) → PB-02 photos (1 open) → PB-03 crop ×2 (4) → back to PB-02 (1 continue)
→ PB-06 identity (2) → PB-09 preference (2) → PB-10 age+distance (2) → PB-11 intent (2)
→ PB-12 interests (3 min + 1 continue) → PB-13 prompts (3) → PB-14 comfort (2)
→ PB-15 notif primer (1) → OS prompt (1) [BLOCKER: OS]
→ PB-16 location primer (1) → OS prompt (1) [BLOCKER: OS]
→ PB-17 preview (1) → PB-18 one step left (1)
→ ON-13 explainer (1) → ON-14 consent (1) → ON-15 capture (2) → ON-18 pending [BLOCKER: provider]
→ DS-01 first candidate
```

**38 taps is the headline number and the main finding.** It is high for a dating app's first run.
Benchmarks in the category sit around 20–30 before the first candidate. Three observations:

- **9 of the 38 are photos** (open, crop ×2, continue). Irreducible: FDD 5.2 requires 2–6
  moderated photos and ≥1 clear face photo.
- **13 of the 38 are the preference block** (PB-06, 09, 10, 11, 12, 14). This is where F1 applies —
  see §5.
- **4 blockers, all unavoidable**: server resolution, two OS permission prompts, and the
  verification provider. None is our sequencing.

The D-UX-02 change does not reduce the count. What it changes is *where the expensive step sits* —
the nine assurance screens now come after the user has built something they value. That was the
point, and it is the right trade, but it should not be mistaken for a friction reduction.

### J2 — Discover to match · 3 taps / 3 screens

`DS-01 (tap card) → DS-02 full profile (tap like) → [BLOCKER: reciprocity] → DS-05 match`

Minimal and correct. The blocker is the other person, which is the product.

### J3 — Match to game · 6 taps / 6 screens

`DS-05 (Play) → DS-04 game picker (1) → PL-03 detail (1) → PL-11 mode (1) → PL-08 sent
→ [BLOCKER: acceptance] → PL-12 lobby (1 ready) → [BLOCKER: their ready] → PL-14 round`

Two blockers, both the other human. **PL-03 game detail is skippable** for a returning user who
already knows the game — see §5 F8.

### J4 — Game to connection · 14 taps / 12 screens

`PL-14 round (1) → PL-19 waiting [BLOCKER] → PL-20 reveal → PL-21 score → ×4 more rounds (4)
→ PL-23 escalation (1) → [BLOCKER: their consent, invisible] → PL-26 result (1)
→ PL-27 Keep Talking (1) → PL-28 waiting [BLOCKER] → PL-29 connected (1) → CN-04 chat`

14 taps across five rounds plus two consent decisions is appropriate — this *is* the experience,
not overhead. The invisible blocker at PL-23 is deliberate: a visible "waiting for them to accept"
state would leak the answer by its duration (FDD 5.9).

### J5 — Connection to call · 5 taps / 5 screens

`CN-04 (1 message) → CN-07 request call (2) → [BLOCKER: acceptance] → CN-08 their accept
→ CN-09 voice (1) → CN-11 ended (1)`

Correct. No call starts without CN-08.

### J6 — Chat to confirmed date · 13 taps / 11 screens · **1 backtrack**

```
CN-04 (1 Plan a date) → DT-01 (1) → DT-02 type (1)
  └─ alcohol type under the venue's drinking age → DT-03 unavailable → BACK to DT-02  ◀ BACKTRACK
→ DT-04 venue (1) → DT-05 detail (1) → DT-06 time (2) → DT-20 options & vote (1)
→ DT-07 review (1) → DT-08 cross-border notice (1) → DT-09 sent
→ [BLOCKER: their decision] → DT-10 received → [BLOCKER: version agreement] → DT-12 confirmed
→ DT-13 detail (1) → DT-14 calendar (1)
```

**The one backtrack in the product, and it is a real defect.** DT-02 offers "drinks" as a date
type, the user picks it, chooses a venue, and only then does DT-03 tell them the type is
unavailable because one of them is under the venue jurisdiction's drinking age. The user has
already invested two or three taps by then. **Resolved — see §4 defect D-1.**

### J7 — Game Now, nobody available · 3 taps / 4 screens

`PL-01 (1 Ready to Play) → PL-04 (1 confirm) → PL-05 searching [BLOCKER: pool] → PL-07 no one available`

Three taps to reach the most likely first-run outcome, and PL-07 offers three onward routes
(turn-based, notify me, Discover). This is the shortest path to a refusal in the product, which is
correct — a user should learn the pool is empty fast and be converted, not kept waiting.

### J8 — Turn-based game · 7 taps / 6 screens

`PL-07 or PL-01 (1) → PL-02 catalog (1) → PL-11 mode: turn-based (1) → PL-08 sent
→ [BLOCKER: acceptance, async] → push → PL-31 your turn (1 answer) → PL-32 waiting
→ push → PL-31 (1 answer) → ... → PL-26 result`

Seven taps per two rounds of exchange. The blocker is asynchronous by design and is the mode's
whole advantage. **Verified: no live-only surface is reachable from this path** — PL-19's
real-time waiting state is not used; PL-32 replaces it.

### J9 — Jurisdiction unavailable · 7 taps / 7 screens · **2 intentional dead ends**

`ON-02 (1) → ON-03 (1) → ON-04 (1) → ON-06 (1) → ON-07 (1) → ON-08 DOB (1)
→ ON-10 resolving [BLOCKER] → ON-11 waitlist (1 email) → ON-12 confirmed ◀ TERMINAL`

Seven taps before the refusal. **This is the finding that matters in J9:** a user in a non-public
jurisdiction spends six taps creating credentials that will never be used, because resolution
(ON-10) sits after account creation. **Resolved — see §4 defect D-2.**

ON-09 (under 18) and ON-12 (waitlist confirmed) are the two terminal surfaces. Both are correct.

### J10 — Block / report / unmatch · 4 taps / 4 screens

`any person-bearing surface → DS-08 or CN-06 (1) → SF-01 category (1) → SF-02 details (1)
→ SF-03 submitted; or SF-04 block confirm (1)`

Four taps from anywhere, no blockers, no dead ends. Satisfies principle P4 and FDD 5.13.

---

## 4. Navigation defects found, and resolutions

Two defects. Both are now resolved in the M1 deliverables.

### D-1 — Drinking-age gate fires too late (J6)

**Defect.** DT-02 presents every date type; the drinking-age check runs at DT-03 after the user
has already chosen a type and begun choosing a venue. Two to three wasted taps and a refusal that
reads as a bug.

**Why it happened.** The check needs the *venue's* jurisdiction and *both* users' ages
(M0 §4.1), and the venue is not known at DT-02. The naive sequencing therefore defers the check.

**Resolution.** Evaluate at DT-02 against the **more restrictive of the two users' home
jurisdictions** as a pre-filter, then re-check at DT-04 against the actual venue jurisdiction:

- At DT-02, alcohol-oriented types are shown **disabled with an inline reason** when either user
  is below the drinking age of either home jurisdiction. No tap is wasted.
- At DT-04, a venue in a stricter jurisdiction removes those venues from the list rather than
  failing after selection.
- DT-03 is retained for the residual case — a venue whose jurisdiction is stricter than both home
  jurisdictions — but it becomes rare rather than routine.

This is a **conservative pre-filter**: it can only ever hide a type that would have been refused
anyway or, at worst, hide one that a permissive venue jurisdiction would have allowed. The
failure mode is a missing option, never an unlawful suggestion. Applied to
`M1-User-Journeys.md` §5.5 and the DT-02 and DT-03 inventory entries.

### D-2 — Jurisdiction resolution sits after account creation (J9)

**Defect.** Six taps of email, code and password are spent before ON-10 discovers the
jurisdiction is not `public`. The credentials are then discarded, since M0 §7.2 forbids creating
an account in a non-public jurisdiction.

**Why it happened.** The gate order G1→G4 was specified as a *logical* sequence and transcribed
into a screen order without re-examining it.

**Resolution.** Resolve jurisdiction **before** account creation, not after.

```
was:  ON-02 → ON-03 → ON-04 → ON-06 → ON-07 → ON-08 DOB → ON-10 resolve → ON-11 waitlist
now:  ON-02 → ON-10 resolve → [non-public → ON-11 waitlist, 1 tap]
                            → ON-03 → ON-04 → ON-06 → ON-07 → ON-08 DOB
```

- J9 drops from **7 taps to 2** before the refusal.
- The waitlist captures locale and coarse region, which resolution already has — it does not
  need an account, which is exactly what M0 §7.2 says.
- J1 is unaffected in count: the same screens, reordered.
- DOB (G1) stays with account creation. It is one field, and keeping it adjacent to credentials
  means an under-18 attempt is stopped before profile investment.

The gate *logic* order is unchanged — G2/G3 still precede G4. Only the screen order changed, and
it now matches the logic rather than inverting it. Applied to `M1-User-Journeys.md` §2 and
`M1-UX-Architecture.md` §5.

---

## 5. Friction reduction opportunities

Beyond the two defects. These are design calls, not scope changes, and none is applied without
approval.

| # | Opportunity | Saves | Recommendation |
|---|---|---|---|
| F1 | Combine PB-09, PB-10, PB-11 into one preferences screen | **4 taps, 2 screens** | **Recommend.** Three short screens become one scrollable one |
| F6 | Merge ON-04 / ON-07 into one account screen | **1 tap, 1 screen** | **Recommend.** Standard pattern, low risk |
| F8 | Make PL-03 game detail skippable for a game already played | 1 tap per repeat | **Recommend.** First play keeps the explainer |
| F3 | Make PB-13 prompts skippable | 3 taps | Neutral. Costs profile quality, which costs Discover quality |
| F4 | Defer PB-12 interests to after first Discover | 4 taps | Neutral. Weakens early matching signal |
| F7 | Inline PB-15 / PB-16 primers instead of full screens | 2 screens | Against. Primers work better full-screen; a denied permission is expensive |
| F2 | Combine PB-06 and PB-08 | 1 tap | **Against.** Trans visibility deserves its own moment, not a toggle under identity |
| F5 | Fold ON-02 into ON-03 | 1 screen | **Against.** Only place the differentiator is explained pre-signup |

**F1, F6 and F8 are APPROVED (2026-10-15).** F2 and F5 are explicitly not to be implemented.

### 5.1 Approved onboarding baseline

| Measure | Before | **Approved baseline** |
|---|---|---|
| J1 taps to first candidate | 38 | **33** |
| J1 screens traversed | 31 | **28** |
| J3 taps, repeat play (F8) | 6 | 5 |
| Inventory entries | 161 | 157 |

**This baseline is recorded for monitoring, not as an endorsement.** 33 taps remains above the
20–30 category norm, and structural validity is not the same as acceptable conversion. It is
tracked against the M0 §6.3 guardrails — specifically *verified-and-discoverable rate per signup*
and *age-assurance completion rate by jurisdiction and method* — and reviewed at M11 closed beta
against observed drop-off per step, not against this count.

**What would trigger a revisit:** step-level abandonment concentrated in the preference block
(PB-09) or the photo block (PB-02/03), or a verified-and-discoverable rate materially below the
beta target set at M11 entry. The remaining levers (F3, F4, F7) stay available and are costed in
§5; each trades product quality for taps, which is why none was taken pre-emptively.

**F1 and F6 reduce taps and entries, not bespoke compositions.** Each folded one unique screen and
two variants into one unique screen, so the P0 unique count stays at 71. Stated plainly so the
saving is not over-claimed.

---

## 6. What this walkthrough cannot tell you

Stated plainly so the result is not over-read:

- **No users were involved.** It measures designed path length, not comprehension, confusion or
  drop-off. A 33-tap flow that users understand beats a 20-tap flow they don't.
- **It cannot validate the game experience**, which is the differentiator and whose interaction
  design is M4. J4's 14 taps say nothing about whether the game is fun.
- **It cannot test the French paths.** Expansion effects on layout are specified
  (`M1-Localization-Layout.md`) but unverified until M3 produces French variants.
- **It assumes the happy path.** Error, retry and escalation branches add taps that are not
  counted here — ON-19/20/21 in particular could add 5–10 taps for a user whose verification
  fails.

The honest conclusion: **the structure is sound, two real defects were found and fixed, and
onboarding is longer than category norms for reasons that are mostly legitimate.** Whether 33
taps is acceptable is a product judgement that closed-beta funnel data (M11) should settle, and
M0 §6.3 already carries the guardrail that will show it.

---

## 7. Status

M1 deliverable 11. No M2 work, no application code, no infrastructure.
