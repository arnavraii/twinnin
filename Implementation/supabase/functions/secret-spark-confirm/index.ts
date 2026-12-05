/**
 * secret-spark-confirm — the bytes arrived. Then `app.publish_secret_spark_on_upload` (0130, CR-071) decides whether
 * it is approved at once by the photo publication policy — approved means SHAREABLE, never visible (a grant after chat
 * unlock is still the only way anyone sees it). `hold_for_review` (PhotoGuard flagged it, or could not run) only adds
 * human review. Otherwise it waits for a human. The previous image (if any) is retired and
 * its shares REVOKED in the same transaction (0127) — a replacement inherits no approval and no share. The retired
 * object is deleted afterwards, best effort, as every photo removal is.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { removeObjectOutcomeIn, SECRET_BUCKET } from "../_shared/storage.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "secret-spark-confirm", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const body = (await req.json().catch(() => ({}))) as { media_id?: string; hold_for_review?: unknown };
    if (typeof body.media_id !== "string") throw Errors.invalid("media_id_required");
    if (body.hold_for_review !== undefined && typeof body.hold_for_review !== "boolean") {
      throw Errors.invalid("hold_for_review_must_be_boolean");
    }
    const hold = body.hold_for_review === true;
    const rows = await db.query<{ confirmed: boolean; retired_path: string | null }>(
      `select * from app.confirm_secret_spark($1::uuid, $2::uuid)`,
      [caller.userId, body.media_id],
    );
    if (!rows[0]?.confirmed) throw Errors.notFound();
    if (rows[0].retired_path) await removeObjectOutcomeIn(SECRET_BUCKET, rows[0].retired_path);
    // Decided after the confirmation committed; a failure leaves it waiting for a human.
    let state = "pending_review";
    try {
      const pub = await db.query<{ state: string }>(
        `select app.publish_secret_spark_on_upload($1::uuid, $2::uuid, $3::boolean) as state`,
        [caller.userId, body.media_id, hold],
      );
      state = pub[0]?.state ?? "pending_review";
    } catch {
      state = "pending_review";
    }
    log.info("secret_spark.confirmed", { user_id: caller.userId, correlation_id: caller.correlationId, media_id: body.media_id });
    return json({ confirmed: true, state });
  },
);
