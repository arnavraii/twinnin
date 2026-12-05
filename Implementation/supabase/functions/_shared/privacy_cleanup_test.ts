/**
 * privacy_cleanup_test.ts — M11-B. One cleanup pass, with fakes for the database and Storage.
 *
 * The rule under test: a task is reported removed ONLY when the object is removed or already absent;
 * any other outcome is reported FAILED — so the deletion plan keeps blocking and nothing can be reported
 * complete while an object may remain. Paired positive controls throughout (rule 74).
 */

import { assertEquals, assertRejects } from "jsr:@std/assert@1";
import type { RemoveOutcome } from "./storage.ts";
import { runPass, type Task } from "./privacy_cleanup.ts";

function harness(tasks: Task[], outcomes: Record<string, RemoveOutcome>, claimError?: Error) {
  const completed: { id: string; removed: boolean; code: string | null }[] = [];
  const removedPaths: string[] = [];
  return {
    completed,
    removedPaths,
    deps: {
      claim: (_limit: number) => (claimError ? Promise.reject(claimError) : Promise.resolve(tasks)),
      complete: (id: string, removed: boolean, code: string | null) => {
        completed.push({ id, removed, code });
        return Promise.resolve();
      },
      remove: (path: string) => {
        removedPaths.push(path);
        return Promise.resolve(outcomes[path] ?? "failed");
      },
    },
  };
}

const t = (id: string, path: string, bucket = "profile-media"): Task => ({
  task_id: id,
  bucket,
  object_path: path,
  attempt: 1,
});

Deno.test("switched off: nothing is attempted and the pass says so", async () => {
  const h = harness([t("1", "u/a.jpg")], {}, new Error("storage_cleanup_disabled"));
  const r = await runPass(h.deps);
  assertEquals(r, { disabled: true, claimed: 0, removed: 0, failed: 0 });
  assertEquals(h.removedPaths, []);
  assertEquals(h.completed, []);
});

Deno.test("positive control: a removed object is reported removed", async () => {
  const h = harness([t("1", "u/a.jpg")], { "u/a.jpg": "removed" });
  const r = await runPass(h.deps);
  assertEquals(r.removed, 1);
  assertEquals(h.completed, [{ id: "1", removed: true, code: null }]);
});

Deno.test("an object already gone counts as removed — an idempotent retry", async () => {
  const h = harness([t("1", "u/a.jpg")], { "u/a.jpg": "absent" });
  await runPass(h.deps);
  assertEquals(h.completed[0].removed, true);
});

Deno.test("a FAILED removal is reported failed, never removed", async () => {
  const h = harness([t("1", "u/a.jpg"), t("2", "u/b.jpg")], {
    "u/a.jpg": "removed",
    "u/b.jpg": "failed",
  });
  const r = await runPass(h.deps);
  assertEquals([r.removed, r.failed], [1, 1]);
  assertEquals(h.completed[1], { id: "2", removed: false, code: "storage_error" });
});

Deno.test("only the media bucket is ever cleaned; another bucket is refused, not attempted", async () => {
  const h = harness([t("1", "x/secret", "some-other-bucket")], { "x/secret": "removed" });
  await runPass(h.deps);
  assertEquals(h.removedPaths, []);
  assertEquals(h.completed[0], { id: "1", removed: false, code: "bucket_refused" });
});

Deno.test("any other claim error is NOT swallowed", async () => {
  const h = harness([], {}, new Error("connection reset"));
  await assertRejects(() => runPass(h.deps));
});
