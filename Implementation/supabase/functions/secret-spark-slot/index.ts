/**
 * secret-spark-slot — claims an upload for the caller's Secret Spark and returns a 2-minute upload URL into the
 * PRIVATE `secret-spark` bucket (0127). The object key is generated here; the client never names a path. PhotoGuard
 * has already screened the image ON THE DEVICE (advisory only — its result is never sent); a human reviews it.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { extensionFor, objectKey, signSecretUpload } from "../_shared/storage.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "secret-spark-slot", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const body = (await req.json().catch(() => ({}))) as { content_type?: string; byte_size?: number };
    const extension = extensionFor(body.content_type ?? "");
    if (!extension) throw Errors.invalid("content_type_unsupported");
    if (!Number.isInteger(body.byte_size) || (body.byte_size as number) <= 0 || (body.byte_size as number) > 8 * 1024 * 1024) {
      throw Errors.invalid("byte_size_invalid");
    }
    const path = objectKey(caller.userId, extension);
    const rows = await db.query<{ id: string }>(
      `select app.claim_secret_spark($1::uuid, $2, $3, $4) as id`,
      [caller.userId, path, body.content_type, body.byte_size],
    );
    const upload = await signSecretUpload(path);
    if (!upload) throw new DomainError("upload_unavailable", 503);
    log.info("secret_spark.slot_claimed", { user_id: caller.userId, correlation_id: caller.correlationId, media_id: rows[0]?.id });
    return json({ media_id: rows[0]?.id, upload_url: upload });
  },
);
