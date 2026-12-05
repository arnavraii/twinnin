/**
 * privacy-storage-cleanup — M11-B. Removes the Storage objects of an account-deletion request, one claimed
 * task at a time. A JOB: authenticated by the shared job secret (no user JWT), so the region guard is called
 * here explicitly, as in `jobs-maintenance`.
 *
 * DISABLED BY DEFAULT: the database refuses every claim while the `storage_cleanup` switch is off, and this
 * function then answers `{ disabled: true }` having touched nothing. It never deletes a database row and never
 * marks a deletion complete — that stays with `privacy.execute_account_deletion`, which re-plans and refuses
 * while any object is not `removed`.
 *
 * Logged: counts and a correlation id only — never a path (it names a person's photo, rule 50).
 */

import { assertRegionPinned } from "../_shared/domain.ts";
import { callFn } from "../_shared/db.ts";
import { log, newCorrelationId } from "../_shared/log.ts";
import { jobRefusal, jobSecretValid } from "../_shared/secret.ts";
import { removeObjectOutcomeIn } from "../_shared/storage.ts";
import { runPass, type Task } from "../_shared/privacy_cleanup.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  const correlationId = newCorrelationId();
  try {
    assertRegionPinned("privacy-storage-cleanup");
  } catch {
    return new Response(JSON.stringify({ error: "region_not_pinned" }), {
      status: 503,
      headers: { "content-type": "application/json" },
    });
  }
  if (!(await jobSecretValid(req))) {
    log.warn("privacy_cleanup.unauthenticated", { correlation_id: correlationId });
    return jobRefusal();
  }

  const result = await runPass({
    claim: (limit) => callFn<Task>("privacy.claim_storage_cleanup", { p_limit: limit }),
    complete: async (taskId, removed, errorCode) => {
      await callFn("privacy.complete_storage_cleanup", {
        p_task: taskId,
        p_removed: removed,
        p_error_code: errorCode,
      });
    },
    remove: (path, bucket) => removeObjectOutcomeIn(bucket, path),
  });

  log.info("privacy_cleanup.pass", {
    correlation_id: correlationId,
    disabled: result.disabled,
    claimed: result.claimed,
    removed: result.removed,
    failed: result.failed,
  });
  return new Response(JSON.stringify(result), { headers: { "content-type": "application/json" } });
});
