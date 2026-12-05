# M6 — hosted evidence

Raw output from the hosted Canadian DEV runs, copied here because
`Implementation/hosted-evidence/` is gitignored and this is milestone evidence
rather than working output.

**Named `hosted-verification`, not `hosted-evidence`, on purpose.** `.gitignore`
excludes `hosted-evidence/` at any depth, and that rule is a secrets guard worth
leaving absolute rather than carving a negation into. These files were reviewed
individually before being copied; the directory name reflects that they are a
reviewed subset, not the working output.

| File | What it records |
|---|---|
| `authorization.txt` | The paired authorization controls — 19, 0 failures. Every negative has a positive counterpart, and the authorization negatives run as the `authenticated` role **with the schema in hand**, so none can pass by unreachability |
| `e2e-01-seed.txt` | Two synthetic users on `.invalid`, policy and application rows, one-time codes |
| `e2e-02-ten-steps.txt` | The ten required steps through the real client classes |
| `e2e-03-matches.txt` | The match row: one per pair, canonical order |
| `e2e-04-audit.txt` | The audit row, naming its policy version |
| `e2e-05-region.txt` | Function region headers, observed rather than assumed |

**Checked for credentials before copying.** No JWT, publishable key, secret key or
connection string appears in any of these files. The project reference does appear; it is
the DEV project and is not a secret, but it is also not worth publishing further.

**What these runs left on hosted DEV, deliberately:** the two E2E users
(`alice.e2e@` and `bob.e2e@`, both `.invalid`), their single match, and the append-only
audit rows. That is the evidence itself. The authorization probe user is created and
removed by its own script. No audit row is ever deleted — a test that could delete from
the ledger would be evidence the append-only guarantee is not real (rule 44).
