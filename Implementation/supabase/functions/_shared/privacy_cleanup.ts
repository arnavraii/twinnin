/**
 * privacy_cleanup.ts — M11-B: one pass of Storage cleanup, independent of where its effects go, so it can be tested
 * with fakes. The DATABASE decides whether anything may run (`privacy.claim_storage_cleanup` refuses while
 * the `storage_cleanup` switch is off); this code only carries out claimed tasks and reports each outcome.
 *
 * A task is reported `removed` only for `removed` or `absent` (already gone — an idempotent retry);
 * everything else is reported FAILED with a code, so the deletion plan keeps blocking and no account
 * deletion can be reported complete while an object may remain.
 */

import type { RemoveOutcome } from "./storage.ts";

/** The buckets the cleanup may touch: public profile photos and private Secret Sparks. */
export const CLEANABLE_BUCKETS = new Set(["profile-media", "secret-spark"]);

export interface Task {
  task_id: string;
  bucket: string;
  object_path: string;
  attempt: number;
}

export interface WorkerDeps {
  claim: (limit: number) => Promise<Task[]>;
  complete: (taskId: string, removed: boolean, errorCode: string | null) => Promise<void>;
  remove: (path: string, bucket: string) => Promise<RemoveOutcome>;
}

export interface PassResult {
  disabled: boolean;
  claimed: number;
  removed: number;
  failed: number;
}

export async function runPass(deps: WorkerDeps, limit = 25): Promise<PassResult> {
  let tasks: Task[];
  try {
    tasks = await deps.claim(limit);
  } catch (e) {
    // The switch being off is the expected state, not an error.
    if (String((e as { message?: string })?.message ?? e).includes("storage_cleanup_disabled")) {
      return { disabled: true, claimed: 0, removed: 0, failed: 0 };
    }
    throw e;
  }
  let removed = 0;
  let failed = 0;
  for (const t of tasks) {
    // Only the two media buckets this app writes are ever cleaned (0127 added `secret-spark`); anything else is
    // refused, not attempted.
    const known = CLEANABLE_BUCKETS.has(t.bucket);
    const outcome: RemoveOutcome = known ? await deps.remove(t.object_path, t.bucket) : "failed";
    const ok = outcome === "removed" || outcome === "absent";
    await deps.complete(
      t.task_id,
      ok,
      ok ? null : (known ? "storage_error" : "bucket_refused"),
    );
    if (ok) removed++;
    else failed++;
  }
  return { disabled: false, claimed: tasks.length, removed, failed };
}
