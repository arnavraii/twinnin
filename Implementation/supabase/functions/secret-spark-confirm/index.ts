/**
 * secret-spark-confirm — the bytes arrived. The new image waits for a human; the previous one (if any) is retired and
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
    const body = (await req.json().catch(() => ({}))) as { media_id?: string };
    if (typeof body.media_id !== "string") throw Errors.invalid("media_id_required");
    const rows = await db.query<{ confirmed: boolean; retired_path: string | null }>(
      `select * from app.confirm_secret_spark($1::uuid, $2::uuid)`,
      [caller.userId, body.media_id],
    );
    if (!rows[0]?.confirmed) throw Errors.notFound();
    if (rows[0].retired_path) await removeObjectOutcomeIn(SECRET_BUCKET, rows[0].retired_path);
    log.info("secret_spark.confirmed", { user_id: caller.userId, correlation_id: caller.correlationId, media_id: body.media_id });
    return json({ confirmed: true, state: "pending_review" });
  },
);
