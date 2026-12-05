/**
 * media-review — the moderation decision.
 *
 * **The minimum safety control for profile media, and it does not wait for
 * operations tooling.** A photo is `pending_review` until a human decides; only
 * `approved` media is servable to another user (`app.servable_media`).
 *
 * **Who may call this is deliberately narrow.** Moderator accounts and a
 * moderation console are M10; until then this endpoint accepts only a caller
 * holding the reviewer secret, which lives in the function's environment and
 * never reaches a client. That is a DEV and early-operations arrangement, and it
 * is stated plainly here rather than being mistaken for a finished authorization
 * model — `app.review_media` already refuses an unnamed reviewer, so the
 * decision is attributable whatever calls it.
 *
 * A rejection deletes the object. A rejected photo is not kept as evidence of
 * somebody's taste; the row remains so the decision is auditable.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { removeObject } from "../_shared/storage.ts";
import { log } from "../_shared/log.ts";

interface Body {
  media_id?: string;
  approve?: boolean;
  reviewer?: string;
  reason?: string;
  secret?: string;
}

serve(
  { name: "media-review", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const body = (await req.json().catch(() => ({}))) as Body;

    const expected = Deno.env.get("TWINNIN_REVIEWER_SECRET") ?? "";
    if (expected.length === 0 || body.secret !== expected) {
      // Deliberately `forbidden` rather than a detail: a caller who is not a
      // reviewer learns only that they are not one.
      throw Errors.forbidden();
    }
    if (typeof body.media_id !== "string") throw Errors.invalid("media_id_required");
    if (typeof body.approve !== "boolean") throw Errors.invalid("approve_required");
    if (typeof body.reviewer !== "string" || body.reviewer.trim().length === 0) {
      throw Errors.invalid("reviewer_required");
    }

    const rows = await db.query<{ storage_path: string; user_id: string }>(
      `select storage_path, user_id from app.profile_media where id = $1`,
      [body.media_id],
    );
    if (rows.length === 0) throw Errors.notFound();

    // A REVIEWER IS NEVER THE OWNER. Nothing self-asserted grants access — the
    // same reasoning that forbids a user verifying themselves (rule 55).
    if (rows[0].user_id === caller.userId) throw Errors.forbidden();

    const ok = await db.callFn<{ review_media: boolean }>("app.review_media", {
      p_id: body.media_id,
      p_approve: body.approve,
      p_reviewer: body.reviewer,
      p_reason: body.approve ? null : (body.reason ?? null),
    });
    if (!ok[0]?.review_media) throw Errors.conflict("not_reviewable");

    if (!body.approve) await removeObject(rows[0].storage_path);

    // The REASON is not logged. It is a reviewer's statement about a specific
    // person's photograph; the decision and who made it are the operational
    // facts (rule 50).
    log.info("media.reviewed", {
      correlation_id: caller.correlationId,
      media_id: body.media_id,
      approved: body.approve,
      reviewer: body.reviewer,
    });

    return json({ reviewed: true, approved: body.approve });
  },
);
