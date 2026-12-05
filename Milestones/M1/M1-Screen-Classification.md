# M1 — Screen Classification (P0 / P1 / P2, unique vs variant)

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — frozen with M1** | 2026-10-15 | Product / Design / Engineering |

Produced at the product owner's direction before M1 final approval. Answers: how many of the inventory's entries are genuinely bespoke screens, and how many are states of something already designed.

## 1. Method

Two independent axes. Priority says whether MVP needs it; kind says what it costs to design.

| Kind | Meaning | M3 / M4 design cost |
|---|---|---|
| **Unique screen** | Its own composition. Nothing existing can be restyled into it | Full |
| **State / variant** | A state or near-copy of a named parent | Incremental on the parent |
| **Sheet** | Bottom sheet; one shared container, distinct contents | Roughly a third of a screen |
| **Interstitial variant** | A severity variant of the single blocking-interstitial family (D-UX-09) | Content only |
| **Component** | Not a destination at all — a banner or inline element | Component-level |

| Priority | Meaning |
|---|---|
| **P0** | Required for the MVP frozen in M0 v1.0 §3 |
| **P1** | Post-MVP or launch enhancement; no MVP acceptance criterion depends on it |
| **P2** | Future |

**No screen was moved to P1 or P2 to make the number smaller.** Reclassifying a frozen MVP requirement would be a scope change needing a change request. The reduction below comes from recognising variants, not from cutting scope.

## 2. Classification

### ON — Onboarding & identity (20)

| ID | Screen | Pri | Kind | Derives from | Note |
|---|---|---|---|---|---|
| ON-01 | Splash | P0 | **Unique** | — | Resolves session, release state, force-update |
| ON-02 | Welcome / value proposition | P0 | **Unique** | — | Leads with the game differentiator |
| ON-03 | Sign up or log in | P0 | **Unique** | — |  |
| ON-04 | Create your account | P0 | **Unique** | — | F6: email or phone plus password on one surface. Platform-appropriate; falls back to separate steps where accessibility requires it |
| ON-06 | Verification code | P0 | **Unique** | — | Distinct input affordance |
| ON-08 | Date of birth | P0 | **Unique** | — | Stays early: one field, gate G1, stops under-18s before any investment |
| ON-09 | Under 18 — ended | P0 | Interstitial | SY-FAMILY | Terminal |
| ON-10 | Resolving your region | P0 | **Unique** | — | Minimal; the waiting-state template |
| ON-11 | Not available here — waitlist | P0 | **Unique** | — | Stays early: a non-public region must not be discovered after profile build |
| ON-12 | Waitlist confirmed | P0 | Variant | ON-11 | Terminal |
| ON-13 | Age check explainer | P0 | **Unique** | — | Now reached AFTER profile build (D-UX-02) |
| ON-14 | Biometric consent | P0 | **Unique** | — | Jurisdiction-conditional. M0 C3 |
| ON-15 | Face check capture | P0 | **Unique** | — | Likely provider-hosted; design is a localized wrapper |
| ON-16 | Document capture | P0 | **Unique** | — |  |
| ON-17 | Choose a different method | P0 | **Unique** | — | M0 C4 — a right, not a fallback |
| ON-18 | Checking — pending | P0 | Variant | ON-10 |  |
| ON-19 | Check failed — retry | P0 | Variant | ON-18 |  |
| ON-20 | Additional verification needed | P0 | Variant | ON-19 |  |
| ON-21 | Verification support / appeal | P0 | **Unique** | — | Mandatory human route |
| ON-22 | Verify to continue | P0 | Interstitial | SY-FAMILY | NEW (D-UX-02). Shown when an unverified user taps a gated action |

### PB — Profile build (16)

| ID | Screen | Pri | Kind | Derives from | Note |
|---|---|---|---|---|---|
| PB-01 | Display name | P0 | **Unique** | — | Form template |
| PB-02 | Photos — grid | P0 | **Unique** | — | Enforces 2-6 |
| PB-03 | Photo crop & reorder | P0 | **Unique** | — |  |
| PB-04 | Photo review pending | P0 | Variant | PB-02 |  |
| PB-05 | Photo rejected | P0 | Variant | PB-02 |  |
| PB-06 | Gender identity | P0 | **Unique** | — | Single-select list template |
| PB-07 | Self-describe + matching category | P0 | **Unique** | — | Only hidden-but-required field in the product |
| PB-08 | Trans visibility | P0 | Variant | PB-06 |  |
| PB-09 | Preferences | P0 | **Unique** | — | F1: progressive surface holding who you want to meet, age range, distance and relationship intent. No required field removed |
| PB-12 | Interests | P0 | **Unique** | — | Chip-picker template; taxonomy in M1-Interest-Taxonomy.md |
| PB-13 | Prompts & bio | P0 | **Unique** | — |  |
| PB-14 | Comfort ceiling | P0 | Variant | PB-06 | D-UX-08: a ceiling, never a start |
| PB-15 | Notifications primer | P0 | **Unique** | — | Primer template |
| PB-16 | Location primer | P0 | Variant | PB-15 |  |
| PB-17 | Profile preview | P0 | **Unique** | — |  |
| PB-18 | Profile saved — one step left | P0 | **Unique** | — | MODIFIED (D-UX-02): routes to verification, not to Discover |

### DS — Discover (11)

| ID | Screen | Pri | Kind | Derives from | Note |
|---|---|---|---|---|---|
| DS-01 | Discover feed | P0 | **Unique** | — | Hero surface |
| DS-02 | Full profile | P0 | **Unique** | — | Hero surface |
| DS-03 | Filters | P0 | Sheet | — |  |
| DS-04 | Invite to play — game picker | P0 | Sheet | — |  |
| DS-05 | It's a match | P0 | **Unique** | — | Play primary, greeting secondary (D-UX-07) |
| DS-06 | No one nearby yet | P0 | Variant | DS-01 | Routes to Game Now |
| DS-07 | You're all caught up | P0 | Variant | DS-01 |  |
| DS-08 | Report or block | P0 | Sheet | — | Shared entry with SF-01 |
| DS-09 | Why am I seeing this? | P1 | Sheet | — | Transparency; no MVP acceptance criterion depends on it |
| DS-10 | Preferences shortcut | P0 | Variant | DS-06 | Reclassified: a CTA on the empty state, not a screen |
| DS-11 | Verify to see people | P0 | Variant | DS-01 | NEW (D-UX-02): unverified posture of the Discover tab |

### PL — Play (34)

| ID | Screen | Pri | Kind | Derives from | Note |
|---|---|---|---|---|---|
| PL-01 | Play hub | P0 | **Unique** | — | Live and turn-based at equal prominence (D-UX-05) |
| PL-02 | Game catalog | P0 | **Unique** | — | Merge candidate with PL-03 |
| PL-03 | Game detail | P0 | **Unique** | — | Merge candidate with PL-02. F8: skipped on repeat play once the user has seen the current rules version; shown again when rules materially change or on request |
| PL-04 | Game Now — availability | P0 | **Unique** | — | Explicit Ready to Play toggle + expiry (D-UX-04) |
| PL-05 | Game Now — searching | P0 | Variant | PL-04 | Never fakes activity |
| PL-06 | Game Now — player found | P0 | **Unique** | — |  |
| PL-07 | Game Now — no one available | P0 | **Unique** | — | First-class per CR-007 C-4 |
| PL-08 | Invite sent | P0 | Variant | PL-06 |  |
| PL-09 | Invite received | P0 | Variant | PL-06 |  |
| PL-10 | Invite expired or declined | P0 | Variant | PL-06 | Non-attributing |
| PL-11 | Choose mode — live or turn-based | P0 | Sheet | — |  |
| PL-12 | Lobby & ready check | P0 | **Unique** | — | Convergence point of both entries |
| PL-13 | Session shell | P0 | **Unique** | — | Immersive chrome; tab bar suppressed |
| PL-14 | Round — Would You Rather | P0 | **Unique** | — | Irreducible: FDD 5.7 distinct renderer |
| PL-15 | Round — Red Flag / Green Flag | P0 | **Unique** | — | Irreducible |
| PL-16 | Round — Guess Me | P0 | **Unique** | — | Irreducible |
| PL-17 | Round — Chemistry Cards | P0 | **Unique** | — | Irreducible |
| PL-18 | Round — Who Is More Likely | P0 | **Unique** | — | Irreducible |
| PL-19 | Answer locked — waiting | P0 | **Unique** | — | One structure, 5 M4 motion treatments |
| PL-20 | Reveal | P0 | **Unique** | — | One structure, 5 M4 choreographies |
| PL-21 | Score update | P0 | **Unique** | — |  |
| PL-22 | In-game chat & reactions | P0 | Sheet | — |  |
| PL-23 | Escalation request | P0 | Sheet | — | Private (FDD 5.9) |
| PL-24 | Escalation response | P0 | Variant | PL-23 | Private |
| PL-25 | Level complete | P0 | Variant | PL-21 | Reclassified: a state of the score surface |
| PL-26 | Chemistry result | P0 | **Unique** | — |  |
| PL-27 | Keep Talking decision | P0 | **Unique** | — | States the full T5 unlock (D-UX-06) |
| PL-28 | Keep Talking — waiting | P0 | Variant | PL-27 | Must not imply the other's answer |
| PL-29 | You're connected | P0 | **Unique** | — |  |
| PL-30 | Session closed | P0 | **Unique** | — | Non-attributing; identical for all decline combinations |
| PL-31 | Turn-based — your turn | P0 | Variant | PL-13 |  |
| PL-32 | Turn-based — waiting for them | P0 | Variant | PL-31 |  |
| PL-33 | Partner disconnected | P0 | Interstitial | SY-FAMILY |  |
| PL-34 | Leave game? | P0 | Sheet | — | States the consequence to the other player |

### CN — Connections, chat & calls (15)

| ID | Screen | Pri | Kind | Derives from | Note |
|---|---|---|---|---|---|
| CN-01 | Connections list | P0 | **Unique** | — |  |
| CN-02 | Upcoming dates strip | P0 | Component | CN-01 | Component of the list, not a screen (D-UX-01) |
| CN-03 | Matched, not connected | P0 | Variant | CN-01 | Row variant: play, no chat |
| CN-04 | Chat thread | P0 | **Unique** | — |  |
| CN-05 | Chat — just connected | P0 | Variant | CN-04 |  |
| CN-06 | Message actions | P0 | Sheet | — |  |
| CN-07 | Request a call | P0 | Sheet | — |  |
| CN-08 | Call request received | P0 | Interstitial | SY-FAMILY |  |
| CN-09 | Call — voice | P0 | **Unique** | — |  |
| CN-10 | Call — video | P0 | Variant | CN-09 |  |
| CN-11 | Call ended / missed | P0 | Variant | CN-09 |  |
| CN-12 | Connection profile | P0 | Variant | DS-02 |  |
| CN-13 | Unmatch? | P0 | Sheet | — | Irreversible; states what is lost |
| CN-14 | Connection ended | P0 | Interstitial | SY-FAMILY |  |
| CN-15 | Temporary match conversation | P0 | Variant | CN-04 | NEW (CR-007 C-2): explicitly modelled, closes if no connection |

### DT — Dates (20)

| ID | Screen | Pri | Kind | Derives from | Note |
|---|---|---|---|---|---|
| DT-01 | Plan a date | P0 | **Unique** | — |  |
| DT-02 | Date type | P0 | **Unique** | — |  |
| DT-03 | Date type unavailable | P0 | Variant | DT-02 | Drinking-age gate, both users, venue jurisdiction |
| DT-04 | Venue & activity suggestions | P0 | **Unique** | — |  |
| DT-05 | Venue detail | P0 | Sheet | — | Price in the venue's currency |
| DT-06 | Date & time | P0 | Sheet | — |  |
| DT-07 | Review & send proposal | P0 | **Unique** | — |  |
| DT-08 | Cross-border notice | P0 | Interstitial | SY-FAMILY | Blocking, both users |
| DT-09 | Proposal sent | P0 | Variant | DT-07 |  |
| DT-10 | Proposal received | P0 | **Unique** | — | Accept / counter / decline |
| DT-11 | Counter-propose | P0 | Variant | DT-07 | Creates a new immutable version |
| DT-12 | Date confirmed | P0 | **Unique** | — |  |
| DT-13 | Date detail | P0 | **Unique** | — | Merge candidate with DT-12 |
| DT-14 | Add to calendar | P0 | Sheet | — | OS sheet |
| DT-15 | Directions & rideshare | P0 | Sheet | — |  |
| DT-16 | Share with a trusted contact | P0 | **Unique** | — | Opt-in, approved details only |
| DT-17 | Safety check-in | P0 | Interstitial | SY-FAMILY | Recipient-local time |
| DT-18 | How did it go? | P1 | **Unique** | — | Strongest P1 candidate: post-date, low frequency, nothing depends on it |
| DT-19 | Date cancelled | P0 | Variant | DT-13 |  |
| DT-20 | Compare options & vote | P0 | **Unique** | — | NEW (CR-007 C-3): multiple date options with per-user votes |

### BK — Booking (4)

| ID | Screen | Pri | Kind | Derives from | Note |
|---|---|---|---|---|---|
| BK-01 | Booking handoff | P0 | **Unique** | — | Deep-link to venue or provider |
| BK-02 | Booking status | P0 | Variant | DT-13 | Never implies a reservation exists |
| BK-03 | Booking unavailable here | P0 | Sheet | — | Plan still stands |
| BK-04 | Booking failed | P0 | Variant | BK-02 | Plan remains confirmed |

### SF — Safety & moderation (9)

| ID | Screen | Pri | Kind | Derives from | Note |
|---|---|---|---|---|---|
| SF-01 | Report — category | P0 | **Unique** | — |  |
| SF-02 | Report — details | P0 | Variant | SF-01 | Bounded evidence capture |
| SF-03 | Report submitted | P0 | Variant | SF-01 | No outcome or timeline promise |
| SF-04 | Block — confirm | P0 | Sheet | — | Synchronous across all channels |
| SF-05 | Blocked accounts | P0 | **Unique** | — | Plain list |
| SF-06 | Safety centre | P0 | **Unique** | — | One gesture from any person-bearing surface |
| SF-07 | Emergency & support resources | P0 | **Unique** | — | Must render offline |
| SF-08 | Moderation notice | P0 | Interstitial | SY-FAMILY |  |
| SF-09 | Account restricted | P0 | Interstitial | SY-FAMILY | Visually distinct from SY-12 |

### AC — Account & You (15)

| ID | Screen | Pri | Kind | Derives from | Note |
|---|---|---|---|---|---|
| AC-01 | You | P0 | **Unique** | — |  |
| AC-02 | Edit profile | P0 | Variant | PB-17 | Reuses the PB flow |
| AC-03 | Photos — manage | P0 | Variant | PB-02 |  |
| AC-04 | Dating preferences | P0 | Variant | PB-09 | Reuses the F1 preference surface |
| AC-05 | Comfort & intensity | P0 | Variant | PB-14 |  |
| AC-06 | Notifications | P0 | **Unique** | — | Settings-list template |
| AC-07 | Language | P0 | Variant | AC-06 |  |
| AC-08 | Privacy & your data | P0 | **Unique** | — | Regime-driven data-rights flows |
| AC-09 | Your consent records | P0 | Variant | AC-08 | Includes biometric consent + revocation |
| AC-10 | Region status | P0 | Variant | AC-08 | Transparency counterpart to invisible resolution |
| AC-11 | Re-verification needed | P0 | Interstitial | SY-FAMILY |  |
| AC-12 | Premium | P0 | **Unique** | — | Single SKU, CAD or USD |
| AC-13 | Help & support | P0 | Variant | AC-06 |  |
| AC-14 | Deactivate or delete | P0 | **Unique** | — |  |
| AC-15 | Unverified — finish setup | P0 | Variant | AC-01 | NEW (D-UX-02): unverified posture of the You tab, incl. retention notice |

### SY — System & cross-cutting (13)

| ID | Screen | Pri | Kind | Derives from | Note |
|---|---|---|---|---|---|
| SY-01 | Offline banner | P0 | Component | — | Persistent component |
| SY-02 | Reconnecting — in session | P0 | Interstitial | SY-FAMILY | Highest-stakes interstitial |
| SY-03 | Maintenance | P0 | Interstitial | SY-FAMILY |  |
| SY-04 | Force update | P0 | Interstitial | SY-FAMILY |  |
| SY-05 | Something went wrong | P0 | Component | — | Inline error component |
| SY-06 | Permission — camera | P0 | Sheet | — | Permission-sheet template |
| SY-07 | Permission — microphone | P0 | Variant | SY-06 |  |
| SY-08 | Permission — location | P0 | Variant | SY-06 |  |
| SY-09 | Permission — notifications | P0 | Variant | SY-06 |  |
| SY-10 | Permission — photos | P0 | Variant | SY-06 |  |
| SY-11 | Session expired — sign in | P0 | Variant | ON-03 |  |
| SY-12 | Suspended — action unavailable | P0 | Interstitial | SY-FAMILY | Tonally distinct from SF-09 |
| SY-13 | Legal — terms, privacy, consent text | P0 | **Unique** | — | Per locale, per jurisdiction |

## 3. Totals

Inventory is **157 entries** (was 156; +1 from the approved D-UX-02 and CR-007 changes, detailed in §6).

| Priority | Entries |
|---|---|
| P0 | 155 |
| P1 | 2 |
| P2 | 0 |
| **Total** | **157** |

| Kind | Entries |
|---|---|
| Unique screen | 72 |
| State / variant | 50 |
| Sheet | 18 |
| Interstitial variant | 14 |
| Component | 3 |
| **Total** | **157** |

### 3.1 The answer to the question

> ## P0 unique screens: 71

Plus **17** P0 sheets, **50** P0 variants, **14** P0 interstitial variants of one family, and **3** P0 components.

| What M3 and M4 actually design | Count |
|---|---|
| P0 unique screens | **71** |
| P0 sheets (one shared container) | 17 |
| Blocking-interstitial family | 1 family, 14 content variants |
| P0 states / variants of the above | 50 |
| Shared components | 3 |
| P1 deferred | 2 |

So the design workload is **71 bespoke compositions**, not 157. Of those 71, **five are the irreducible game renderers** (PL-14 to PL-18) that FDD 5.7 requires to be distinct, and those are M4's gated scope rather than M3's.

M3's realistic scope is therefore **66 unique screens** — the P0 uniques less the five game renderers and less the session surfaces that belong with them.

### 3.2 The P0 unique screens, by area

| Area | P0 unique | IDs |
|---|---|---|
| ON Onboarding & identity | 14 | ON-01, ON-02, ON-03, ON-04, ON-06, ON-08, ON-10, ON-11, ON-13, ON-14, ON-15, ON-16, ON-17, ON-21 |
| PB Profile build | 11 | PB-01, PB-02, PB-03, PB-06, PB-07, PB-09, PB-12, PB-13, PB-15, PB-17, PB-18 |
| DS Discover | 3 | DS-01, DS-02, DS-05 |
| PL Play | 20 | PL-01, PL-02, PL-03, PL-04, PL-06, PL-07, PL-12, PL-13, PL-14, PL-15, PL-16, PL-17, PL-18, PL-19, PL-20, PL-21, PL-26, PL-27, PL-29, PL-30 |
| CN Connections, chat & calls | 3 | CN-01, CN-04, CN-09 |
| DT Dates | 9 | DT-01, DT-02, DT-04, DT-07, DT-10, DT-12, DT-13, DT-16, DT-20 |
| BK Booking | 1 | BK-01 |
| SF Safety & moderation | 4 | SF-01, SF-05, SF-06, SF-07 |
| AC Account & You | 5 | AC-01, AC-06, AC-08, AC-12, AC-14 |
| SY System & cross-cutting | 1 | SY-13 |

## 4. Merge candidates

Three pairs are flagged in §2 as merge candidates. Merging them is a design call for M2/M3, not a scope change, and would reduce the unique count by up to three.

| Pair | Case for merging | Case against |
|---|---|---|
| PL-02 catalog + PL-03 detail | Five games is a short list; a detail screen for each is ceremony | Each game needs room to explain its interaction, which is the differentiator |
| DT-12 confirmed + DT-13 detail | The confirmation and the managed plan show the same facts | Confirmation is a moment; detail is a returned-to surface |
| PL-19 waiting + PL-21 score | Both are short interstitial beats inside a round | M4 may want distinct motion for each |

## 5. Onboarding and profile friction

Onboarding plus profile is **36 entries, of which 25 are unique screens** — 35% of all P0 uniques. It is the largest single block and the one the product owner flagged.

### 5.1 What the D-UX-02 change already fixes

Progressive onboarding moves the highest-friction step — age assurance, ON-13 to ON-21, **nine screens** — from before any product value to after the user has built a profile they are invested in. The step count is unchanged; the *abandonment-weighted* cost is not. This is the single largest friction win available and it is now approved.

### 5.2 Further reductions available, all design calls rather than scope changes

| # | Opportunity | Saves | Risk |
|---|---|---|---|
| F1 | **Combine PB-09, PB-10 and PB-11** (who you want to meet, age/distance, intent) into one preferences screen | 2 steps | A denser screen; all three are short |
| F2 | **Combine PB-06 and PB-08** (gender identity, trans visibility) | 1 step | Trans visibility deserves its own moment rather than being a toggle under identity. **Recommend against** |
| F3 | **Make PB-13 prompts & bio skippable**, promptable later from AC-01 | 1 step for most users | Thinner profiles at launch, which hurts Discover quality |
| F4 | **Defer PB-12 interests** to after first Discover | 1 step | Interests feed eligibility signals; deferring weakens early matching |
| F5 | **Fold ON-02 welcome into ON-03** | 1 step | Loses the only place the game differentiator is explained before signup. **Recommend against** |
| F6 | **Merge ON-04/ON-05/ON-07** into one account screen | 1-2 steps | Standard pattern; low risk. **Recommend** |
| F7 | **Make PB-15 and PB-16 primers inline** rather than full screens | 2 steps | Primers work better full-screen; permission denial is expensive to recover |

Taking F1 and F6 alone removes **3 to 4 steps** from the critical path with no scope loss and no recommendation against. F2 and F5 are explicitly not recommended. F3, F4 and F7 are live options whose cost is product quality rather than compliance.

## 6. Inventory changes since v1.0

| ID | Change | Source |
|---|---|---|
| ON-22 | **Added** — Verify to continue, shown when an unverified user taps a gated action | D-UX-02 |
| PB-18 | **Modified** — Profile saved, one step left; routes to verification, not Discover | D-UX-02 |
| DS-11 | **Added** — unverified posture of the Discover tab | D-UX-02 |
| AC-15 | **Added** — unverified posture of the You tab, carrying the retention notice | D-UX-02 |
| CN-15 | **Added** — temporary match conversation, explicitly modelled | CR-007 C-2 |
| DT-20 | **Added** — compare options and vote | CR-007 C-3 |
| PL-25 | **Reclassified** unique to variant of PL-21 | This exercise |
| DS-10 | **Reclassified** screen to variant of DS-06 | This exercise |
| CN-02 | **Reclassified** screen to component of CN-01 | D-UX-01 |
| DS-09 | **Reprioritised** P0 to P1 | No MVP acceptance criterion depends on it |
| DT-18 | **Reprioritised** P0 to P1 | Post-date, low frequency, nothing depends on it |
| ON-04 | **Consolidated** ON-04 + ON-05 + ON-07 into one account surface | F6, approved |
| PB-09 | **Consolidated** PB-09 + PB-10 + PB-11 into one progressive preference surface | F1, approved |
| PL-03 | **Rule added** — skipped on repeat play at the same rules version | F8, approved |

Net: inventory 156 to 157 entries; P0 unique screens **71**.

**F1 and F6 reduce entries and taps, not bespoke compositions.** Each consolidation folded one unique screen and two variants into one unique screen, so the unique count is unchanged while the inventory and the critical path both shrink. Stated plainly so the saving is not over-claimed.

## 7. Status

M1 deliverable 9. No M2 work, no application code, no infrastructure.
