/**
 * admin-verification — 0140 (CR-085). MANUAL VIDEO VERIFICATION in the admin portal. Owner only
 * (`verification.review`, checked in the database on every call; a trigger refuses it to any other role).
 *
 *   * `queue`   captures waiting for a decision, oldest first, at most 50: each with a SIGNED read link to the capture
 *               (120 s) and to up to three of the person's APPROVED photos (the profile-media link lifetime), and the
 *               prompts in the order they were asked. Paths never leave the server. AUDITED.
 *   * `decide`  approve, or reject with a reason code. Since CR-087 the capture is KEPT; where every training key is
 *               in place (none is) and the person opted in, it is also COPIED into the training bucket. Each storage
 *               outcome is reported, never assumed (rule 58). AUDITED in the same transaction.
 *   * `library` (CR-087) every KEPT capture part — selfie and video — with whether the person currently ALLOWS it for
 *               AI training (a live consent given no later than the capture), each with a signed 120 s link. AUDITED.
 *
 * **NEVER LOGGED:** names, prompts, links, paths or the decision (rule 50).
 */
import { DomainError } from "../_shared/domain.ts";
import { SqlState, sqlState } from "../_shared/game.ts";
import { operatorJson, serveOperator } from "../_shared/operator.ts";
import { copyToTraining, signRead, signVerificationRead } from "../_shared/storage.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const REASONS = new Set([
  "face_not_visible",
  "not_matching",
  "prompts_not_followed",
  "poor_quality",
  "other",
]);

interface LibraryRow {
  attempt_id: string;
  user_id: string;
  display_name: string | null;
  part: "selfie" | "video";
  content_type: string;
  byte_size: number | null;
  captured_at: string;
  attempt_state: string;
  training_allowed: boolean;
  storage_path: string;
}

interface QueueRow {
  attempt_id: string;
  user_id: string;
  display_name: string | null;
  prompts: string[];
  captured_at: string;
  capture_path: string;
  capture_content_type: string;
  selfie_path: string | null;
  synthetic: boolean;
  training_allowed: boolean;
  reference_paths: string[];
}

serveOperator({ name: "admin-verification" }, async (req, op, db) => {
  if (req.method !== "POST") throw new DomainError("method_not_allowed", 405);
  const b = await req.json().catch(() => ({})) as {
    action?: string;
    attempt_id?: string;
    approve?: boolean;
    reason?: string;
  };
  try {
    switch (b.action) {
      case "queue": {
        const rows = await db.callFn("app.verification_review_queue", {
          p_operator: op.operatorId,
        }) as Array<
          { verification_review_queue: QueueRow[] }
        >;
        const queue = rows[0]?.verification_review_queue ?? [];
        const items = [];
        for (const q of queue) {
          const references = [];
          for (const p of q.reference_paths) references.push(await signRead(p));
          items.push({
            attempt_id: q.attempt_id,
            user_id: q.user_id,
            display_name: q.display_name,
            prompts: q.prompts,
            captured_at: q.captured_at,
            content_type: q.capture_content_type,
            synthetic: q.synthetic,
            capture_url: await signVerificationRead(q.capture_path),
            // CR-086: the automatically taken reference selfie, beside the guided video.
            selfie_url: q.selfie_path ? await signVerificationRead(q.selfie_path) : null,
            training_allowed: q.training_allowed === true,
            reference_urls: references,
          });
        }
        return operatorJson(req, { attempts: items });
      }
      case "decide": {
        if (typeof b.attempt_id !== "string" || !UUID.test(b.attempt_id)) {
          throw new DomainError("invalid_attempt_id", 400);
        }
        if (typeof b.approve !== "boolean") throw new DomainError("decision_required", 400);
        if (!b.approve && (typeof b.reason !== "string" || !REASONS.has(b.reason))) {
          throw new DomainError("reason_required", 400);
        }
        const rows = await db.query<
          { action: string; bucket: string; object_path: string; target_path: string | null }
        >(
          `select * from app.verification_review_decide($1::uuid, $2::uuid, $3, $4)`,
          [op.operatorId, b.attempt_id, b.approve, b.approve ? null : b.reason],
        );
        // CR-087: nothing is deleted. Copies happen only where every training key is in place (none is).
        let copied: boolean | null = null;
        for (const r of rows.filter((x) => x.action === "copy" && x.target_path)) {
          const ok = await copyToTraining(r.object_path, r.target_path as string);
          copied = (copied ?? true) && ok;
        }
        return operatorJson(req, { decided: true, approved: b.approve, capture: "kept", copied });
      }
      case "library": {
        const rows = await db.callFn("app.verification_capture_library", {
          p_operator: op.operatorId,
        }) as Array<
          { verification_capture_library: LibraryRow[] }
        >;
        const items = [];
        for (const c of rows[0]?.verification_capture_library ?? []) {
          items.push({
            attempt_id: c.attempt_id,
            user_id: c.user_id,
            display_name: c.display_name,
            part: c.part,
            content_type: c.content_type,
            byte_size: c.byte_size,
            captured_at: c.captured_at,
            attempt_state: c.attempt_state,
            training_allowed: c.training_allowed === true,
            url: await signVerificationRead(c.storage_path),
          });
        }
        return operatorJson(req, { captures: items });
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
