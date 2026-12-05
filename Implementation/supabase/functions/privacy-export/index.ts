/**
 * privacy-export — M11-B. Builds and stores data-rights exports, one claimed request at a time. A JOB:
 * shared job secret (no user JWT), region guard called explicitly, as in `jobs-maintenance`.
 *
 * DISABLED BY DEFAULT: the database refuses every claim while `export_execution` is off or the object
 * lifetime is undefined, and this function then answers `{ disabled: true }` having built nothing. It never
 * delivers anything — a link is issued only by an authorized operator (`admin-support` `export_link`),
 * behind its own switch.
 *
 * Logged: counts and a correlation id only — never a request's content or path (rule 50).
 */

import { assertRegionPinned } from "../_shared/domain.ts";
import { callFn } from "../_shared/db.ts";
import { log, newCorrelationId } from "../_shared/log.ts";
import { runExportPass } from "../_shared/privacy_export.ts";
import { jobRefusal, jobSecretValid } from "../_shared/secret.ts";
import { uploadExport } from "../_shared/storage.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  const correlationId = newCorrelationId();
  try {
    assertRegionPinned("privacy-export");
  } catch {
    return new Response(JSON.stringify({ error: "region_not_pinned" }), {
      status: 503,
      headers: { "content-type": "application/json" },
    });
  }
  if (!(await jobSecretValid(req))) {
    log.warn("privacy_export.unauthenticated", { correlation_id: correlationId });
    return jobRefusal();
  }

  const result = await runExportPass({
    claim: (limit) =>
      callFn<{ request_id: string; attempt: number }>("privacy.claim_export_build", {
        p_limit: limit,
      }),
    build: async (id) =>
      (await callFn<{ build_export_document: unknown }>("privacy.build_export_document", {
        p_request: id,
      }))[0]
        ?.build_export_document,
    upload: uploadExport,
    complete: async (id, ok, path, sha, bytes, code) => {
      await callFn("privacy.complete_export_build", {
        p_request: id,
        p_ok: ok,
        p_object_path: path,
        p_sha256: sha,
        p_bytes: bytes,
        p_error_code: code,
      });
    },
  });

  log.info("privacy_export.pass", {
    correlation_id: correlationId,
    disabled: result.disabled,
    claimed: result.claimed,
    ready: result.ready,
    failed: result.failed,
  });
  return new Response(JSON.stringify(result), { headers: { "content-type": "application/json" } });
});
