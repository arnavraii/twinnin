# CR-042 — UX Amendment: the approved onboarding order (D-UX-02 / rule 14)

**Status** BINDING. Approved by the product owner, 2026-11-14, at the M8 decision gate.
**Supersedes** the ordering clause of D-UX-02 and of CLAUDE.md rule 14 **only**.
**Does not edit** the M1 or M3 baselines. A frozen baseline records what was approved at
the time; where it and this document differ, **this document governs**.

---

## 1. What changed, and only what changed

D-UX-02 said: *"Jurisdiction resolves before account creation; account and profile are built
before age assurance; assurance is required before discoverability or any interaction."*

The **amended approved order** is:

    jurisdiction -> account -> DOB / age eligibility -> profile -> interests / photos /
    location -> discoverability

The clause **"account and profile are built before age assurance"** is replaced by
**"account is built before age eligibility; the profile is built after it."** Every other
part of D-UX-02 is unchanged and remains binding — in particular:

* **jurisdiction still resolves before account creation**;
* **an account that is not age eligible is inert and invisible** — no discoverability,
  likes, matching, Game Now, play, chat, calls or date plans (rule 14, rule 63);
* **enforcement is at the service boundary, never in the client**;
* **abandoned unverified accounts are deleted on a policy-driven schedule** — never a
  hardcoded retention period.

## 2. Why the amendment, rather than restoring the approved order

The implementation has always run eligibility before the profile. That inversion was the
root cause of CR-042: `app.profiles.birth_date` is `not null`, no real date existed when the
profile row was created, and every new profile stored `1900-01-01` — a person aged 125, which
`app.discovery_feed`'s age filter excluded from every feed. Every genuinely new account was
silently invisible while `profile-readiness` correctly called it discoverable.

Restoring the approved order would edit a frozen M1 screen sequence and change the onboarding
step count recorded in CR-039, in order to retire one tested derived column. The product
owner decided against that. The inverted order is also the better product behaviour: the date
of birth is collected once, at the gate that needs it, rather than after building a profile
that may turn out to be ineligible.

**The amendment is a correction of the record to match a deliberate, working implementation
— not a licence to let implementation diverge from an approved baseline.** Where an
implementation and a baseline disagree in future, the baseline still governs until amended
here or in an equivalent record.

## 3. Binding consequences of the amended order

Because the profile is now built **after** eligibility:

1. **`app.users.declared_birth_date` is the authoritative date of birth.** It is written by
   `app.record_declared_birth_date` inside the transaction that records the eligibility
   decision (migration 0041), so the claimed date and the decision made on it cannot come
   apart (rule 44, rule 45).
2. **`app.profiles.birth_date` is a DERIVED DISPLAY COPY.** It is sourced from the declared
   column by `profile-upsert` and exists because the column is `not null` and predates this
   change.
3. **No independent mutation, and no drift.** Nothing may edit the profile copy to a value
   the declared column does not hold, and nothing may treat the profile copy as evidence of
   anything. A decision cites the declared value and its policy version, never the copy.
4. **The declared column stays unreadable by `authenticated`.** Migration 0040 narrowed
   0004's table-level SELECT grant on `app.users` by enumerating the remaining columns.
   Nothing exposes the `app` schema today (rule 73); the narrowed grant exists so that a
   claimed date of birth cannot reach a future client-readable surface as a side effect of
   this migration.
5. **The age-evidence and policy-version model is unchanged** (FDD E4, rule 45). This
   amendment changes the ORDER of two screens. It changes no rule about what age eligibility
   is, who may grant it, or how it fails closed (rule 67).
6. **The placeholder date remains only as a last-resort fallback** in `profile-upsert`, and
   `tests/sql/250_new_account_visibility.sql` keeps it as the paired negative control proving
   the visibility assertion is about the date (rule 74).

## 4. What is NOT amended

* **Rule 19's onboarding baseline, 33 taps / 28 screens**, is a guardrail measurement and is
  not restated by this change. Steps are still not added to onboarding without a CR.
* **F5 stands:** the welcome screen explaining the game differentiator before signup is not
  removed.
* **Rule 63 stands:** age ELIGIBILITY is the interaction gate; the assurance-attempt state
  machine remains step-up only and is never the gate.
* **Rule 64 stands:** five independent concepts, never one rolled-up `verified`.

## 5. Evidence

* Migrations `0040_declared_birth_date.sql`, `0041_eligibility_records_declared_dob.sql`.
* `tests/sql/250_new_account_visibility.sql` — builds an account in the client's order and
  asserts it appears in a feed, with the placeholder restored as the paired control.
* `tests/hosted/new_user_match_e2e.py` and `tests/hosted/new_user_journey.sh` — the full
  fresh-user path in the amended order, ending in a server-confirmed mutual match.
