# Review brief — the one page pasted to the external reviewer

Claude rewrites this file at every checkpoint. Paste **only this file** to the reviewer.
Detailed evidence stays in the checkpoint document it links to. Keep it short enough that
nothing gets skimmed: about 30 lines.

Standing invariants are **not** repeated here: they are binding rules in `CLAUDE.md`
(80 M8 · 81 M9-A · 82 M9-B/B.1). Cite rule numbers; list only what is new or changed.

---

## Checkpoint: CR-060, single-operator mode — 2026-11-26

**Status:** built on DEV, at review · **Detail:** `Milestones/M11/M11H-Checkpoint.md` §11 · CR-060 in `CHANGE-REQUESTS.md`
DEV only. No beta, billing or real participant.

**Done:**
- **One `owner` login with every permission** (18), replacing five role logins. The old logins are deactivated, never deleted.
- **The owner decides appeals on its own restrictions only while no other operator is active.** Each such decision is recorded as not independent, on the case and in the audit ledger. The exception switches off by itself when a second lead exists.
- **Nothing else loosened:** other roles are refused as before, the export permissions stay ungranted, the data-rights switches stay OFF, and users see nothing about who decided.

**PASSED:**
- All 15 CI gates by name (§11).
- SQL 570: 24/24, plus every other suite.
- Hosted `owner_e2e`: 19/19.

**NOT RUN:**
- Flutter tests (no app change).
- A browser check of the console's new warning line.

**Decision needed:** approve 1 fr-CA admin string (`Implementation/l10n/fr-review/Twinnin-frCA-cr060-1.md`).
