# M9-A — Core Date Planning: the checkpoint

**Status: IMPLEMENTED, at the checkpoint, with the `custom` bypass FIXED (§6b).
M9-B and M9-C are NOT begun.**
Built 2026-11-15 against Milestones v2.4 §M9, FDD 5.12 / A5 / B4, M1 DT-01…DT-13 / DT-19,
M3 §2.6 / §2.7, and the approved decisions D-M9-01, D-M9-02, D-M9-03.

---

## 1. The chain, and where each decision is made

    connection -> Plan a date -> plan -> options -> independent votes
      -> SERVER confirms -> cancel

**The client cannot assert agreement, and there is no parameter by which it could.**
`app.vote_date_option` records one vote and then asks `app.try_confirm_date_plan`, which
counts **distinct** voters inside the same transaction and confirms only when every
participant has voted for the same option (rule 6). The request body carries an option id
and nothing else; there is no `confirmed` field anywhere in the stack to send.

**Confirmation is not only arithmetic.** An option confirms when all of these hold:

* every participant has voted for it;
* it is **currently** eligible — re-evaluated at confirmation, not trusted from the snapshot
  taken when it was proposed (D-M9-02, rule 78);
* and where the venue is in another country, **both** participants have acknowledged the
  travel notice.

---

## 2. Drinking age — policy data, versioned, and honest about what it is

`policy.drinking_age` is **append-only**. A change inserts a row and closes the previous
period; nothing is ever updated in place, so a confirmed plan stays explainable under the
rule that produced it (rule 45). Each gated option stores **the policy row and the minimum
age applied**, and `app.evaluate_date_option` is the single function both the propose path
and the confirm path call, so the two cannot drift.

**Three properties worth stating plainly:**

* **Both participants, against the VENUE's jurisdiction** — never the proposer alone, never
  either person's home jurisdiction. The 18+ account floor establishes nothing here.
* **Age at the time of the date**, not today. Somebody who turns 19 next week is not 19
  tonight.
* **The refusal names the rule, never the person.** `under_minimum_age` does not say which
  of the two is too young, because the surface is shown to both and one would otherwise
  learn the other's age from it.

**Fail closed:** a jurisdiction with no configured rule cannot establish eligibility. It
returns `no_policy` rather than assuming a default, because assuming one would be inventing
a legal position.

### What is NOT legally verified, and must not be reported as such

**Every row this milestone inserts is marked `provenance = 'dev_fixture'`.** The values are
consistent with every source consulted, and the Canadian sources are **secondary** — the
CCSA (2017) and an archived 2006 Health Canada page. **The authoritative sources are the
thirteen provincial and territorial liquor statutes, and those citations do not exist yet.**
`policy.drinking_age_verified()` lists every live rule that is not verified; it currently
returns **64 of 64**, and a production readiness gate should ask it rather than trust this
paragraph.

**One correction to the brief's wording, carried into the schema:** the US figure is a
**purchase and public-possession** age, not a general consumption age — most states permit
under-21 consumption in some circumstances. The number is right for our purpose (buying a
drink at a venue), and `restriction` now says which rule each row represents rather than
leaving a reader to assume.

---

## 3. The cross-border notice

Required when the venue's country differs from **either** participant's — so two Ontarians
proposing a New York bar both see it, and so does a cross-border pair whose venue happens to
be home for one of them.

**It states that crossing requires valid travel documents and says nothing else.** No
admissibility advice, no eligibility, no implication that either person can cross (FDD A5).
`locale_completeness_test.dart` checks the copy itself in **both** locales against a list of
phrases that would turn it into legal advice — so an "improvement" to the wording later has
to get past a test rather than a reviewer's memory.

**Acknowledgement is per person.** One cannot accept the notice for the other; mutual votes
do not confirm while either acknowledgement is outstanding. Acknowledging a notice that does
not apply is refused, because a stored acknowledgement for an option nobody was shown would
be a record of consent that never happened.

---

## 4. What the surfaces do

**DT-10 / C7-DateOptions — an editorial list, not a stack of cards** (M3 §2.6, AP-1, rule
33). Structure is typography, whitespace and hairlines; the option both people voted for
carries the emphasis by being the decision. Unselected options stay fully visible and
votable. **An ineligible option stays on screen with its reason** (CR-010) rather than
vanishing — silently filtering it would leave somebody wondering whether they imagined
proposing it.

**DT-12 / C8-DateConfirmed — time first, at display scale** (M3 §2.7), with **zero ember
fills** (D-M3-12): a confirmed plan has no primary action. **Booking is stated, not omitted:**
*"Not booked — walk in"*, because the plan is confirmed and nothing is reserved, and the two
are never conflated (FDD 5.12, FDD 7).

**Every date and time renders in each participant's own timezone and locale** (FDD A7). The
wire value is UTC; `jm` gives `11:00 AM` in en-US and `11 h 00` in fr-CA, which a hardcoded
`HH:mm` would get wrong for one of them.

**Venue prices are absent in M9-A** and when they arrive they travel with the venue's own
currency and are never converted (FDD A5). A price field with no currency beside it is how
an in-app conversion gets invented.

---

## 5. Evidence

| | |
|---|---|
| SQL suites | **271 assertions, 0 failures** across 62 migrations — `300_date_plans.sql` runs 65 checks in 13 counted sections |
| Hosted two-user E2E | **65 checks, 0 failures** through the deployed endpoints, real accounts, real auth |
| Flutter | **434 tests** (13 date-domain, 3 locale/notice, 3 goldens) |
| Deno | **39** |
| CI gates | all pass (`rollback_recovery` needs `psql`, absent locally; its container equivalent passes) |

**The 17 evidence items, and where each is proven:**

1–7 create / propose / counter / independent votes / no one-sided confirmation / mutual
confirmation / cancellation — hosted §1–5 and SQL §A–E, §J.
8–9 the 18 / 19 / 21 cases and an ineligible option that cannot confirm — hosted §6–7 and
SQL §F, with the policy snapshot in §G and fail-closed in §H.
10 the cross-border notice blocking confirmation until both acknowledge — hosted §8, SQL §I.
11 retries and idempotency — a second plan returns the same plan, a repeated vote is one
vote, cancelling twice succeeds: hosted §1, §3, §5 and SQL §A, §D, §J.
12–13 an unrelated user and a blocked pair, both refused **through the gateway with
disclosure parity** — hosted §9, §11 and SQL §B, §K.
14 offline / error / recovery — `dates_test.dart`: a failed action does not erase the plan
being read, and a failed venue list does not fail the plan.
15 accessibility — every control carries a semantic label through `ChoiceRow`/`Pill`; the
screens scroll rather than overflow.
16 180% text — a golden in **fr-CA at 1.8×**, chosen because French runs 15–25% longer and
the gate sentence carries a number, making it the string most likely to truncate.
17 locales structurally exercised — `locale_completeness_test.dart`.

---

## 6. Defects found, and what they say

**Two were in work this milestone touched; the rest were mine.**

1. **The gate asked for the wrong input, and two older suites proved it.** `evaluate_date_option`
   took a venue id and looked the jurisdiction up from it. Suites 040 and 080 predate venues
   and insert options with a `venue_jurisdiction_code` and no venue row — their mutually
   voted plans stopped confirming. The fix was not to repair the fixtures: the gate's real
   input **is** the jurisdiction, and taking the venue made it depend on a table it had no
   business needing. **Found because a regression suite covered a path the new code assumed
   away.**
2. **The date-plan surface overflowed a phone screen** with three options. Caught by a golden
   with a three-option fixture; a one-option fixture would have passed and shipped.
3. **A test whose "latest plan" was arbitrary.** Every row created inside one transaction
   shares `now()`, so `order by created_at desc limit 1` picked a plan at random and the
   policy-snapshot section failed against an option that was never in it.
4. **My suite reported 0 assertions** while running 47 checks, because the runner counts
   `PASS:` notices per section. Understating evidence is still misreporting it.
5. **A hidden `_lastPlanId` in the HTTP client** — removed. The plan id now travels
   explicitly, because a client that remembers "the last plan I looked at" is wrong the
   moment two surfaces exist.

---

## 6b. The `custom` bypass — FIXED (2026-11-15)

**The defect.** The gate keyed on `date_type = 'drinks'`, so describing a bar as `custom`
skipped the drinking-age rule entirely. A date type is a label for a kind of evening; the
legal rule is about buying or drinking alcohol at a venue. One column was answering two
different questions.

**The fix separates them.** `app.classify_alcohol` decides whether an option involves
alcohol, from **three inputs, strictest wins** — and no keyword matching, no classifier, and
nothing that reads the free-text note:

| Input | Effect | Can a client lower it? |
|---|---|---|
| **Date type** — `drinks` | restricted by definition | **No.** A declared `false` is never consulted |
| **Venue** — `alcohol_service = 'serves'` | restricted, for types that carry a declaration | **No.** The venue beats the declaration |
| **Declaration** — one boolean, `custom` only | as declared | It is the only input a client controls, and it can only RAISE |

**An undeclared `custom` option is REFUSED**, not assumed. Assuming `false` is the bypass;
assuming `true` would gate a picnic.

### Exact schema

```
app.venues.alcohol_service           app.venue_alcohol ('serves' | 'none' | 'unknown')
app.date_type_traits.requires_declaration  boolean   -- true for `custom` only
app.date_plan_options.alcohol_declared     boolean   -- what the person answered; null where N/A
app.date_plan_options.alcohol_involved     boolean   -- the effective classification
app.date_plan_options.alcohol_source       app.alcohol_source
                                     ('venue' | 'date_type' | 'declared' | 'none')
```

### Exact UX wording

> **Will this involve alcohol?**
> Buying or drinking alcohol at the venue. Local law sets a minimum age for that, and it
> applies to both of you.
> — *Yes, alcohol is involved* / *No alcohol*
>
> *(where the venue is known to serve)* **This venue serves alcohol, so the local minimum
> age applies.**

fr-CA: **Est-ce que cela implique de l'alcool?** — *Acheter ou consommer de l'alcool sur
place. La loi locale fixe un âge minimal pour cela, et il s'applique à vous deux.*

**The wording is the scope of the rule and no wider.** It asks about **buying or drinking**,
not about the venue being licensed and not about being present where alcohol is served. It
names **both of you** (FDD A5) without saying which one might be affected, because the
surface is shown to both. The send control stays disabled until it is answered, so the
refusal usually never happens.

### The narrowing this exposed

The first version let a known-serving venue force the classification for **any** type — so a
**coffee at a bar** became an alcohol option and was refused for an 18-year-old. **That is
broader than the law it represents.** The rule gates buying alcohol, not being present where
it is sold, and a gate that fires on things the law permits teaches people the gate is noise.
The venue override now applies **only where a declaration is the basis** — which is exactly
where it is needed to stop a client lowering the classification, and nowhere that widens the
rule. **Two existing assertions caught this** (`F10`, `I4`), neither written for it.

### Regression coverage

**SQL §L (14 checks) and §M (4):** `drinks` cannot be declared harmless · a declared custom
option IS gated · an undeclared-as-no custom option is NOT gated unnecessarily · the note
cannot raise or lower the classification in either direction · a known-serving venue
overrides the declaration and names itself as the source · an undeclared custom option is
refused · and **confirmation re-classifies**: an option proposed against an `unknown` venue
that later becomes known to serve alcohol does **not** confirm, with its stored
classification corrected.

**Hosted §8b (16 checks)** repeats each of those through the deployed endpoint, plus the
narrowing: a coffee at a licensed venue is **not** restricted and stays eligible.

**Flutter (3):** the declaration travels and the note does not; `custom` is the only type
that asks; a server override arrives as `AlcoholSource.venue` so the surface can say so
rather than showing an unexplained refusal.

**One false pass was caught and fixed on the way:** "an undeclared custom option is refused"
first passed because the plan had been confirmed by the previous section, not because of the
declaration rule. The paired positive controls around it failed, which is how it was
noticed — a negative that passes for the wrong reason is indistinguishable from one that
works (rule 74).

### A superseded signature, retired without a drop first

Adding the declaration with a DEFAULT created an **overload**, and PostgreSQL then refused
every six-argument call as ambiguous. The six-argument form was dropped in its own migration
(0061). **No entry was written in `DESTRUCTIVE-APPROVALS.md`**: that ledger records
authorized removal of **data-bearing** schema, and writing an authorization nobody gave
would make it worthless for the cases it exists for. This removed a function signature
created four migrations earlier in the same unreleased milestone, holding no data, whose
body lives on in the seven-argument form.

## 7. Genuine decisions discovered

1. **`custom` is not treated as alcohol-oriented**, and cannot be. A free-text date type is
   not classifiable server-side, and guessing from words would be unreliable and a content
   judgement we have no basis for. A person can therefore describe a bar as "custom" and
   escape the gate. **This is a real limitation of the approved type list, not an oversight,
   and it is raised here rather than patched silently.**
2. **The propose flow is one screen, not four.** M1 lists type, venue, time and review as
   separate screens; with a fixed list of DEV venues there is nothing to search, so four
   screens would be four taps for one sentence. **When M9-B brings real venue search, venue
   selection earns its own surface and this splits.**
3. **The emphasised option has no media band.** M3 §2.6 gives the mutually voted option a
   full-width media band with a scrim; that needs venue photography, which arrives with the
   venue provider in M9-B. Emphasis is currently carried by type scale alone.
4. **150 English strings across the project have no French**, found by the new locale test.
   **Not introduced by M9-A** — M9-A's own copy is complete in both — and **not fixed here**,
   because translating 150 strings without review is machine translation wearing a different
   hat (rule 9). The test is a **ratchet**: the backlog may shrink, never grow. It belongs to
   the fr-CA human tone review M8 already carries.
5. **DEV venue hours are English fixture data** and render as-is in French. Real venue data
   arrives with M9-B and brings its own localisation question with it.

---

## 8. What is deliberately NOT done

* **No venue provider.** No Google Places account, no key, no dependency (D-M9-01). The DEV
  fixtures deliberately cover an 18 province, a 19 province, a 21 state, a venue with no
  published hours and a non-CAD currency.
* **No booking.** `date-plan status` and `booking status` are kept separate by having no
  booking state at all yet, and nothing in the product implies a reservation exists.
* **No calendar, reminders, trusted-contact share, safety check-in or post-date feedback** —
  all M9-C, which also owns the approved Option B check-in design.
* **No location of any kind.** `dates-venues` takes no coordinate, no cell and no "near me",
  and `app.venues` has no coordinate column — rules 43 and 54, kept by construction rather
  than by intention.
* **No notifications for date events.** The classes exist in M8-C's model but no date
  producer enqueues one; that is M9-C's to add with the reminders.
