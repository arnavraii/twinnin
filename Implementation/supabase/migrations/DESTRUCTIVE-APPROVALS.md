# Destructive migrations — the authorization register

Destructive DDL is permitted only as the final step of an expand/contract
sequence, alone in its own migration (rule 53). It also requires a **deliberate
authorization by the product owner**, recorded here before `migration_lint.sh`
will pass.

This register exists so that authorization is **per migration**. A job-wide
`MIGRATION_DESTRUCTIVE_APPROVED=yes` would authorize every destructive change
that ever lands afterwards, including one nobody looked at — which is the
opposite of what the flag was for. The flag survives as an escape hatch for a
migration deliberately not registered, and a run that uses it says so in its
output.

Removing a row from here does not undo anything. It is a record of what was
authorized, not a switch.

| Migration | What it removes | Authorized by | Date | Reference |
|---|---|---|---|---|
| `0032_drop_is_correct_for.sql` | `app.prompt_option_slots.is_correct_for` — a catalogue-level "correct answer" pointer that no code ever read or wrote | Product owner | 2026-11-11 | M7 · G3 decision 2, `Milestones/M7/M7-G3-Guess-Me-Decisions.md` §2. A renderer-required domain correction under rule 78: Guess Me's truth is the **subject's own answer**, participant-specific and per round, which a column on an option slot cannot express at any value. Proof of non-use was taken before the drop and is asserted by `tests/sql/220_guess_me_subject.sql` §H **before** it asserts the column is gone. |
| `0117_remove_beta_invitations_drop.sql` | `app.beta_invitations` (0 rows on DEV, measured 2026-11-27), the invitation functions, and the `invitation_required` / `invitation_only` policy columns | Product owner | 2026-11-27 | CR-061: "remove and clean anything related to invitation" — the closed beta is controlled by store distribution. 0116 switched provisioning off first; the functions were redeployed before this ran. |
