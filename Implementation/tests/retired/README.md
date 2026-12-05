# Retired test harnesses

A retired harness is kept, unedited, so that the evidence it once produced can still be traced (no git history exists
in this workspace). It is **not run** and is **not evidence** for any current checkpoint.

## `hosted/e2e_matching.sh` — retired 2026-11-20 (product owner, M11-E verdict, decision 3)

**Why.** The M6 hosted runner of `app/test_e2e/matching_e2e_test.dart` assumed an EMPTY DEV project: it counted every
live match in the database (expected 1; DEV held 260) and expected its fixture in a 20-candidate feed that now holds other
synthetic people. On a shared DEV it fails for reasons that say nothing about matching. Isolating it would have
duplicated `tests/hosted/new_user_match_e2e.py`, which was built isolated.

**Replacement coverage — `tests/hosted/new_user_match_e2e.py`, every check scoped to its OWN pair** (80/80 hosted,
2026-11-20). `tests/ci/matching_coverage.sh` fails CI if any row below loses its check.

| M6 requirement (legacy step) | Replacement check |
|---|---|
| 1 two synthetic users sign in through the real auth path | `an Auth account could be created`, `the account provisions` (built from nothing through the endpoints) |
| 2 A likes B | `the first like does NOT report a match` |
| 3 … and no match is created | `M6-3 after ONE like, no match row exists for the pair` |
| 4 B likes A | `THE SECOND LIKE IS A MUTUAL MATCH` |
| 5 exactly one match, canonical order | `M6-5 exactly ONE live match row for the pair, stored in canonical order` |
| 6 both clients reference the same match id | `M6-6 both sessions reference ONE match id` |
| 7 each sees the other, with a name | `M6-7 … sees the match, describing the OTHER person by name` |
| 8 a match is not a connection; one pair ceiling | `M6-8 a match is NOT a connection`, `M6-8b the pair ceiling is identical on both sides` |
| 9 audited once, naming its policy, same transaction, append-only | `M6-9`, `M6-9b` (same xmin), `M6-9c` (update refused) |
| 10 repeating the decisions is inert | `M6-10`, `M6-10b` (same single id), `M6-10c` (no second audit row) |
| boundary: the client cannot insert a match | `M6-B` with its positive control |
| no coordinate leaves the feed | `no coordinate, cell or jurisdiction leaves the feed` |

The Dart test itself stays in `app/test_e2e/` for the LOCAL stack (`tests/e2e/run.sh`), where a fresh database makes its
whole-database counts valid. Its hosted use is what is retired.

## `sql/500_beta_invitations.sql` and `hosted/beta_invitation_e2e.py` — retired 2026-11-27 (product owner, CR-061)

**Why.** CR-061 removed server-side beta invitations (CR-057) and the invitation screen (CR-059): the closed beta is
controlled by store distribution (Google Play closed testing, Apple TestFlight). 0116 switched provisioning off them and
0117 dropped the table, functions and policy columns, so there is nothing left for these suites to reach.

**Replacement coverage.** What must stay true after the removal is asserted in the live suites:
* `tests/sql/520` A1-A7: `beta_operations` holds nothing; no role may be given an invitation permission (insert and
  update); an ordinary grant still passes (positive control); the table and every invitation function are gone.
* `tests/sql/510` C4: the invitation decision no longer exists; the closed_beta gates (C1-C3) are unchanged.
* `tests/sql/570` A2/A6: the owner holds no invitation permission, and any role is refused one.
