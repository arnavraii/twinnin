# Handover — moving this project to a Mac

**Operational note, not a milestone deliverable.** Governance lives in `CLAUDE.md`; project
state lives in `Milestones/MILESTONE-TRACKER.md`. This file only covers moving machines, and
can be deleted once the move is done.

Written 2026-10-31. Total project size: **2.4 MB**.

---

## 1. What to copy

Copy the **whole project folder**. That is everything:

| | |
|---|---|
| `CLAUDE.md` | 62 governance rules. Read automatically at the start of every session |
| `Milestones/` | 56 documents, 24 change requests, the tracker |
| `Docs/` | 17 .docx specs. **Only three are current:** FDD v2.5, TDD v2.6, Milestones v2.3 |
| `Implementation/` | 45 code files — 14 migrations, the domain layer, 9 test suites |

**Nothing else is needed.** The `~/.claude/projects/.../memory/` directory on the Windows
machine is empty, and the scratchpad scripts in the temp directory are disposable.

### Rename the folder while you are at it

The app is now **Twinnin** (CR-022). The folder is still `Narrate D & C`. Renaming it in
place on Windows would have broken paths mid-session; copying to a new machine has no such
problem, so this is the natural moment:

```
~/Projects/Twinnin
```

Everything inside already says Twinnin except the frozen M0–M4 baselines, which keep the old
name deliberately — a frozen baseline records what was approved at the time.

---

## 2. Prerequisites on the Mac

| Tool | Needed for | Note |
|---|---|---|
| **Docker Desktop** | Running the test suites | The suites run against a throwaway `postgres:15` container. **Currently down on Windows**, which is why one verification is outstanding — see §3 |
| **Xcode** | iOS builds | From the App Store. The reason for the Mac (CR-023) |
| **Flutter** | The client, once CR-024 is approved | Fresh install; the Windows one does not transfer |
| Deno | Optional | The unit tests run through the `denoland/deno` Docker image, so a local install is not required |

No database, Postgres or Supabase CLI install is needed to run the suites — Docker covers it.

---

## 3. The acceptance test for the move

Run this first. It confirms the migration worked **and** closes the one verification still
outstanding from the Narrate → Twinnin rename, which could not be run on Windows because
Docker Desktop was down.

```bash
cd ~/Projects/Twinnin/Implementation

docker run -d --name twinnin-pg -e POSTGRES_PASSWORD=postgres postgres:15
docker cp . twinnin-pg:/work

docker exec -e PGPASSWORD=postgres twinnin-pg bash -c '
  cd /work
  psql -v ON_ERROR_STOP=1 -U postgres -q -f tests/ci/platform_shim.sql
  for f in supabase/migrations/*.sql; do psql -v ON_ERROR_STOP=1 -U postgres -q -f "$f"; done
  psql -v ON_ERROR_STOP=1 -U postgres -q -f tests/ci/two_user_fixtures.sql
  for f in tests/sql/*.sql; do
    printf "%-40s" "$(basename $f)"
    psql -v ON_ERROR_STOP=1 -U postgres -q -f "$f" 2>&1 | grep -c PASS
  done'
```

**Expected: 14 migrations apply, 9 suites, 57 assertion groups, zero failures.**

Then the unit tests:

```bash
docker run --rm -v "$PWD:/w" -w /w --entrypoint deno denoland/deno:latest \
  test --allow-env --quiet supabase/functions/
```

**Expected: 21 passed, 0 failed.**

If both match, the move is clean and the rename is verified. If anything fails, it is a
migration problem, not a code problem — the same commands passed on Windows on 2026-10-15.

---

## 4. Will the chat history come across?

**No.** Conversation history is stored per-machine and keyed to the project's path. On the
Windows machine this conversation is a single 13 MB file:

```
C:\Users\arnav\.claude\projects\d--Narrate-D---C\<session-id>.jsonl
```

**You do not need it.** A fresh session on the Mac reads `CLAUDE.md` and the tracker and
knows exactly where the project stands — that is what the documentation discipline has been
for. The work never lived in the chat.

**If you want the transcript anyway:** the folder name is the project path with separators
and special characters replaced by dashes, so it differs on macOS. Do not guess it — open
Claude in the project on the Mac once, let it create the folder, then copy the `.jsonl` in
beside whatever it created.

---

## 5. Where the project actually stands

Full detail is in the tracker. The short version:

- **M0–M4 complete and frozen.** Scope, UX, brand, screens, games.
- **M5 — Backend Foundation is ACTIVE.** Engineering implementation **approved**; the
  milestone is **not closed**.
- **M6 is prohibited** until you approve final M5 closure.

**Three things block M5 closure, and none is engineering:**

| Blocker | Status |
|---|---|
| Counsel's biometric opinion (C3) + retention periods (C16) | **Not commissioned.** 4–8 weeks lead time. The critical path |
| Vendor DPA answer — database and backup residency, Realtime failover, subprocessor list | **Not sent** |
| DEV environment provisioning | **Not done.** Harness is written and ready: `Implementation/tests/hosted/` |

**Awaiting your decision:**

- **CR-024** — scoped exception to begin the Flutter client shell before M5 closes.
  **Proposed, not approved. No Dart is written until you approve it.**
- **Apple Developer Program**, US$99/yr — now needed for device testing and TestFlight
  (CR-023). A paid commitment, so it needs explicit approval.

**Recently decided:** CR-022 renamed the app to Twinnin. CR-023 set iOS-first release
sequencing with Android deferred, **with M0 geography unchanged** — Canada + USA both remain
MVP and fr-CA stays non-deferrable.

---

## 6. First message to send on the Mac

Something like:

> Read CLAUDE.md and Milestones/MILESTONE-TRACKER.md. We have moved to a Mac. Run the
> verification in HANDOVER.md §3 and tell me whether the move is clean.

That gets a new session oriented and gives it a concrete first task whose result is
independently checkable.
