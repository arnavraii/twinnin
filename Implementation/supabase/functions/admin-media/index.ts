/**
 * admin-media — CR-066 (approved by the product owner 2026-11-28). PHOTO REVIEW in the admin portal.
 * Same operator wrapper as `admin-users`: verified token → active operator → action. Owner only (`media.review`,
 * checked in the database function on every call).
 *
 * Actions:
 *   * `queue`   the photos waiting for review (upload completed), oldest first, at most 50. Each carries a SIGNED,
 *               short-lived read link (5 minutes, `_shared/storage.ts`); the storage path itself never leaves the
 *               server. AUDITED with the photo ids shown.
 *   * `decide`  approve or reject one photo through `app.review_media` (the same rule as `media-review`). A rejection
 *               needs a reason and DELETES the object — a rejected photo is not kept — and the answer says whether
 *               the delete succeeded rather than assuming it (rule 58). AUDITED in the same transaction.
 *
 * **NEVER LOGGED:** names, reasons, links or paths (rule 50). The wrapper logs the operator id and the outcome only.
 */

import { DomainError } from "../_shared/domain.ts";
import { SqlState, sqlState } from "../_shared/game.ts";
import { operatorJson, serveOperator } from "../_shared/operator.ts";
import { removeObjectOutcomeIn, SECRET_BUCKET, signRead, signSecretRead } from "../_shared/storage.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

interface Body {
  action?: string;
  photo_id?: string;
  approve?: boolean;
  reason?: string;
}

interface QueueRow {
  photo_id: string;
  user_id: string;
  display_name: string | null;
  position: number;
  uploaded_at: string;
  content_type: string;
  storage_path: string;
  // 0127: a public profile photo, or a PRIVATE Secret Spark (reviewed by the same rule, held in its own bucket).
  kind: "profile" | "secret_spark";
  bucket: string;
  // 0129 (CR-070): a policy-published photo sent back to a human because the person was reported. Still visible.
  rereview: boolean;
  waiting: number;
}

serveOperator({ name: "admin-media" }, async (req, op, db) => {
  if (req.method !== "POST") throw new DomainError("method_not_allowed", 405);
  const b = await req.json().catch(() => ({})) as Body;

  try {
    switch (b.action) {
      case "queue": {
        const rows = await db.callFn("app.media_review_queue_all", {
          p_operator: op.operatorId,
        }) as Array<{ media_review_queue_all: QueueRow[] }>;
        const queue = rows[0]?.media_review_queue_all ?? [];
        const photos = [];
        for (const q of queue) {
          // The path is signed here and dropped: the page gets a link that expires, never the object key.
          const url = q.bucket === SECRET_BUCKET ? await signSecretRead(q.storage_path) : await signRead(q.storage_path);
          photos.push({
            photo_id: q.photo_id,
            kind: q.kind,
            rereview: q.rereview === true,
            user_id: q.user_id,
            display_name: q.display_name,
            position: q.position,
            uploaded_at: q.uploaded_at,
            url,
          });
        }
        return operatorJson(req, { photos, waiting: queue[0]?.waiting ?? 0 });
      }
      case "decide": {
        if (typeof b.photo_id !== "string" || !UUID.test(b.photo_id)) {
          throw new DomainError("invalid_photo_id", 400);
        }
        if (typeof b.approve !== "boolean") throw new DomainError("decision_required", 400);
        if (b.reason !== undefined && (typeof b.reason !== "string" || b.reason.length > 300)) {
          throw new DomainError("reason_required", 400);
        }
        const rows = await db.callFn("app.media_review_decide_any", {
          p_operator: op.operatorId,
          p_photo: b.photo_id,
          p_approve: b.approve,
          p_reason: b.reason ?? null,
        }) as Array<{ bucket: string; rejected_path: string | null }>;
        const path = rows[0]?.rejected_path ?? null;
        const bucket = rows[0]?.bucket ?? "profile-media";
        // A REJECTED photo is deleted. The decision is already recorded; the delete's own outcome is reported, never
        // assumed — "absent" means there was nothing left to delete.
        const object = b.approve ? "kept" : (path ? await removeObjectOutcomeIn(bucket, path) : "absent");
        return operatorJson(req, { decided: true, approved: b.approve, object });
      }
      default:
        throw new DomainError("unknown_action", 400);
    }
  } catch (err) {
    if (err instanceof DomainError) throw err;
    const state = sqlState(err);
    const message = String((err as { message?: string })?.message ?? "");
    if (state === SqlState.insufficientPrivilege) throw new DomainError("operator_forbidden", 403);
    if (state === SqlState.noData || state === SqlState.noDataStandard) {
      throw new DomainError("not_found", 404);
    }
    if (message.includes("not_reviewable")) throw new DomainError("not_reviewable", 409);
    for (const code of ["reason_required", "decision_required"]) {
      if (message.includes(code)) throw new DomainError(code, 422);
    }
    throw err;
  }
});
