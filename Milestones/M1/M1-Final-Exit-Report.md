# M1 — Final Exit Report

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED 2026-10-15 — M1 COMPLETE, baseline frozen** | 2026-10-15 | Product owner |

> **M1 APPROVED / COMPLETE 2026-10-15. Baseline frozen.** All nine UX decisions approved
> (D-UX-02 modified to progressive onboarding). F1, F6 and F8 approved and applied; **F2 and F5
> explicitly not implemented**. Astrology remains outside MVP. The frozen M0 baseline was not
> edited to update historical filenames — current-document resolution is governed by
> `MILESTONE-TRACKER.md`. Active milestone advanced to **M2 — Brand + Visual Design System**.
>
> Approved onboarding baseline: **33 taps, 28 screens** to first candidate. Recorded for
> monitoring against the M0 §6.3 guardrails, **not** accepted as automatically adequate.

Returns against the nine conditions set at the M1 conditional review.

---

## 1. Conditions discharged

| # | Condition | Result |
|---|---|---|
| 1 | Classify the complete inventory P0/P1/P2 | **Done** — `M1-Screen-Classification.md` |
| 2 | Identify unique screens vs states/variants/sheets/interstitials | **Done** — §2 below |
| 3 | Produce a P0 unique-screen count | **Done — 71** |
| 4 | Flag onboarding/profile friction opportunities | **Done** — 8 opportunities, 3 recommended |
| 5 | Complete the controlled interest taxonomy | **Done** — 84 tags, `M1-Interest-Taxonomy.md` |
| 6 | Structured walkthrough of the 10 journeys with metrics | **Done** — `M1-Walkthrough.md` |
| 7 | Resolve navigation defects found | **Done** — 2 found, both fixed |
| 8 | Update FDD/TDD and traceability for CR-007 and D-UX-02 | **Done** — FDD/TDD **v2.2**, Amendment B |
| 9 | Resolve CR-008 | **Done** — Milestones **v2.2**, body corrected in place |

All nine approved UX decisions are recorded in `M1-Open-Decisions.md` v1.1.

---

## 2. P0 scope and the screen-count question

The 156 figure was a flat count of navigational destinations. Classified on two axes — does MVP
need it, and does it need its own composition — it resolves as follows.

| | Count |
|---|---|
| Inventory entries | **157** (161 less four folded by F1 and F6) |
| **P0 unique screens** | **71** |
| → M3 owns | **61** |
| → M4 owns (incl. 5 irreducible game renderers) | **10** |
| P0 sheets (one shared container) | 17 |
| P0 states / variants of the above | 54 |
| Blocking interstitials | **1 family, 14 content variants** (D-UX-09) |
| P0 shared components | 3 |
| P1 deferred | 2 |
| P2 | 0 |

**The design workload is 71 bespoke compositions, not 161 — and M3's share is 61.**

Two points of honesty about that number. **Nothing was moved to P1 or P2 to make it smaller**;
reclassifying a frozen MVP requirement would be a scope change needing a change request. The
reduction comes entirely from recognising that 54 entries are states of a parent and 14 are
content variants of one interstitial family. And **71 is still a large MVP**. Five of them are
irreducible by requirement — FDD 5.7 mandates a distinct renderer per game, which is the
differentiator — and three merge candidates are flagged that could take it to 68 if M2 agrees.

Only two entries moved to P1: **DS-09** "Why am I seeing this?" (eligibility transparency, no
acceptance criterion depends on it) and **DT-18** "How did it go?" (post-date, low frequency,
nothing downstream reads it). Neither is load-bearing.

### Inventory changes

| ID | Change | Source |
|---|---|---|
| ON-22 | Added — Verify to continue | D-UX-02 |
| DS-11 | Added — unverified Discover posture | D-UX-02 |
| AC-15 | Added — unverified You posture, carries the retention notice | D-UX-02 |
| CN-15 | Added — temporary match conversation | CR-007 C-2 |
| DT-20 | Added — compare options and vote | CR-007 C-3 |
| PB-18 | Modified — routes to verification, not Discover | D-UX-02 |
| PL-25, DS-10 | Reclassified screen → variant | Classification |
| CN-02 | Reclassified screen → component | D-UX-01 |
| DS-09, DT-18 | Reprioritised P0 → P1 | Classification |

---

## 3. Walkthrough findings

Ten journeys. **100 taps, 89 screen traversals, 17 blockers, 1 backtrack, 2 dead ends.**

| # | Journey | Taps | Screens | Blockers | Backtrack | Dead ends |
|---|---|---|---|---|---|---|
| 1 | New user → first candidate | **38** | 31 | 4 | 0 | 0 |
| 2 | Discover → match | 3 | 3 | 1 | 0 | 0 |
| 3 | Match → game | 6 | 6 | 2 | 0 | 0 |
| 4 | Game → Keep Talking → connection | 14 | 12 | 3 | 0 | 0 |
| 5 | Connection → chat → call | 5 | 5 | 2 | 0 | 0 |
| 6 | Chat → plan date → confirm | 13 | 11 | 2 | **1** | 0 |
| 7 | Game Now → nobody available | 3 | 4 | 1 | 0 | 0 |
| 8 | Turn-based game | 7 | 6 | 1 | 0 | 0 |
| 9 | Jurisdiction unavailable → waitlist | 7 → **2** | 7 → 3 | 1 | 0 | **2** |
| 10 | Block / report / unmatch | 4 | 4 | 0 | 0 | 0 |

All 17 blockers are **unavoidable**: the other person, an OS permission, a provider, or a legal
gate. None is our sequencing. The two dead ends — under-18 and waitlist-confirmed — are legally
terminal by design.

**J1 at 38 taps is the real finding.** Category norms sit around 20–30 before the first
candidate. 9 taps are photos (irreducible — FDD 5.2 requires 2–6 moderated photos), 13 are the
preference block, and 4 blockers are external. Progressive onboarding does **not** reduce this
count; it moves the expensive nine-screen assurance step to after the user has built something
they value. That was the point, and it is the right trade, but it should not be mistaken for a
friction reduction.

### Defects found and fixed

**D-1 — drinking-age gate fired too late.** The only backtrack in the product. DT-02 offered
"drinks", the user chose a venue, and only then was told the type was unavailable. Fixed with a
conservative pre-filter at DT-02 against the more restrictive of the two home jurisdictions, plus
omission of stricter-jurisdiction venues at DT-04. The authoritative venue-jurisdiction check is
unchanged. The pre-filter can only withhold an option that would have been refused anyway — the
failure mode is a missing option, never an unlawful suggestion. **CR-010, approved.**

**D-2 — jurisdiction resolved after account creation.** Six taps of email, code and password were
spent before discovering the region was not `public`, after which the credentials were discarded
— M0 §7.2 forbids an account in a non-public jurisdiction. The gate order had been specified as a
*logical* sequence and transcribed into a screen order without re-examination. Fixed by resolving
jurisdiction before account creation. **J9 drops from 7 taps to 2.** Gate logic unchanged; only
the screen order now matches it. **Folded into CR-009, approved.**

### Friction opportunities

| # | Opportunity | Saves | Recommendation |
|---|---|---|---|
| F1 | Combine PB-09/10/11 into one preferences screen | 4 taps, 2 screens | **Recommend** |
| F6 | Merge ON-04/ON-07 into one account screen | 1 tap, 1 screen | **Recommend** |
| F8 | Skip PL-03 game detail on a repeat play | 1 tap per repeat | **Recommend** |
| F3 | Make PB-13 prompts skippable | 3 taps | Neutral — costs profile quality |
| F4 | Defer PB-12 interests | 4 taps | Neutral — weakens early matching |
| F7 | Inline the permission primers | 2 screens | Against |
| F2 | Combine PB-06 and PB-08 | 1 tap | **Against** — trans visibility deserves its own moment |
| F5 | Fold ON-02 into ON-03 | 1 screen | **Against** — only pre-signup explanation of the differentiator |

**F1 + F6 + F8 brings J1 from 38 taps to 33 and 31 screens to 28**, with no scope loss and no
counter-argument. That is the recommendation. Going further trades product quality for taps,
which should be a deliberate choice rather than a default. **These are not yet applied** — they
change the screen inventory, so they need your word.

---

## 4. Changes made

### Specifications

| Document | Change |
|---|---|
| **FDD v2.2** | Amendment B added: B1 progressive onboarding · B2 intensity ceiling · B3 temporary match conversation · B4 date options and voting · B5 Game Now empty case · B6 drinking-age pre-filter |
| **TDD v2.2** | Amendment B added: B13 `verification_state` and endpoint enforcement · B14 `reachable_ceiling` · B15 three immutable conversation scopes · B16 `date_plan_options` + `date_plan_option_votes` + `selected_option_id` · B17 testing |
| **Milestones v2.2** | CR-008 resolved: section 2 table rows swapped, section 3 headings renamed with their deliverable bullets, section 5 build order corrected, header note records it |

The three CR-007 resolutions you strengthened are implemented as directed: **C-2** is an
explicitly modelled `temporary_match` conversation scope with an immutable type — a connection
creates a *new* persistent conversation rather than mutating a temporary one, which keeps the
capability boundary auditable; **C-3** replaces the single `venue_ref` with a date-option set and
per-user votes, matching the `DatePlan → DateOption → Vote → SelectedOption` shape you sketched;
**C-1** makes comfort a ceiling with `reachable_ceiling = min(both comforts, both jurisdiction
ceilings)` and Icebreaker as the mandatory start for every new pairing.

One design note on C-3 worth flagging: **votes are visible to both users**, deliberately unlike
escalation and Keep Talking. Date planning is coordination, not consent — hiding votes would make
it impossible to converge.

### M1 deliverables

All eight v1.0 documents updated to v1.1, plus four new: screen classification, interest taxonomy,
walkthrough, this report. The prototype's flow map and onboarding screens now show the approved
order. Four change requests closed: CR-007 approved, CR-008 resolved, CR-009 and CR-010 approved.

### Governance

`CLAUDE.md` gains five settled UX rules (14–18) so a coding agent in M5 onward cannot
reintroduce a single `venue_ref`, a mutable conversation type, a hardcoded retention period, or a
session starting above Icebreaker.

---

## 5. Unresolved issues

| # | Issue | Owner | Blocking? |
|---|---|---|---|
| 1 | ~~F1/F6/F8 not applied~~ | — | **Closed** — approved and applied 2026-10-15 |
| 2 | **Three merge candidates** (PL-02+PL-03, DT-12+DT-13, PL-19+PL-21) could take 71 → 68 | M2/M3 | No |
| 3 | **Astrology tag excluded** — high engagement, but deriving a star sign from the age-assurance DOB is purpose creep. Recommend out of MVP | You, if you want it | No |
| 4 | **Temporary-match history on connection** — does the greeting carry into the persistent conversation? Default yes | M8 | No |
| 5 | **fr-CA labels for all 84 tags** plus 4 flagged chip-width risks that may need renaming in both languages | M4 translation sample | No |
| 6 | **No user validation.** The walkthrough measures designed path length, not comprehension | M11 closed beta | No |
| 7 | **French paths unverified.** Expansion rules specified, untested until M3 produces variants | M3 | No |
| 8 | **Error-branch taps uncounted.** A failing verification could add 5–10 taps via ON-19/20/21 | M3 | No |

Nothing on this list blocks M1 approval or M2 start. Items 1 and 2 are cheapest to settle now.

---

## 6. M1 exit criteria

| Criterion | Result |
|---|---|
| Map onboarding, home, discovery, Game Now, match, game, connection, calls, dates | **Met** |
| Design empty/loading/error/offline/blocked/reported/expired states | **Met** |
| Define private mutual-decision UX and consent escalation | **Met** |
| **Validate navigation with a clickable low-fidelity prototype** | **Met** — artefact delivered and walked through against 10 journeys; 2 defects found and fixed. Not user-validated, which M11 owns |
| Bilingual layout constraints | **Met** |
| Jurisdiction-conditional states | **Met** |
| Game Now empty/low-availability as first-class | **Met** |
| Waitlist flow | **Met** |
| Self-describe paired with a matching category | **Met** |
| **Interest taxonomy final list** | **Met** — 84 tags, 8 categories |
| Screen classification and P0 unique count | **Met** |
| FDD/TDD updated for approved resolutions | **Met** |
| CR-008 resolved | **Met** |

**13 of 13 met.** The prototype criterion is met in the sense the milestone can meet it — a
structured walkthrough that found and fixed two real defects. User validation is an M11 activity
and was never in M1's scope.

---

## 7. Recommendation

**M1 was approved on 2026-10-15 and is complete.** The recommendation below is retained as the
record of what was put forward.

**M1 is ready for final approval, and I recommend approving it.**

The architecture held up under the walkthrough: ten journeys, one backtrack, two intentional dead
ends, and no avoidable blockers. Both defects found were real, both were in sequencing rather than
structure, and both are fixed. The screen count resolved to a number you can plan against — 71
bespoke compositions, 61 of them M3's — without moving anything out of scope to get there. The
specifications now match the decisions rather than trailing them.

Two things I would not want approved silently. **J1 is 33 taps even with F1/F6/F8 applied**, which
is above category norms, and the reasons are mostly legitimate (photos, preferences, three legal
gates) but not entirely — it is worth watching in closed beta against the M0 §6.3 guardrail rather
than assuming it is fine. And **71 P0 uniques is a large MVP**; if the schedule reforecast at M4
exit comes back tight, this inventory is where the honest conversation about cutting will have to
happen, and it will be easier with the P0/P1 classification already in place.

F1, F6 and F8 were approved alongside M1 and are applied. The resulting baseline — 33 taps, 28
screens — is recorded in `M1-Walkthrough.md` §5.1 for guardrail monitoring rather than as an
endorsement.

M2 — Brand + Visual Design System — is now the active milestone.

---

## 8. Status

M1 deliverable 12. No M2 work, no application code, no scaffolding, no infrastructure, no vendor
approached.
