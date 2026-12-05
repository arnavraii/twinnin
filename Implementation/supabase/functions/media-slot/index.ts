/**
 * media-slot — claims a photo slot and returns a short-lived upload URL.
 *
 * The ROW IS THE PERMISSION. A slot is claimed before any bytes exist, and the
 * only object key this server will ever sign for writing is the one it just
 * generated — so a client cannot upload to a path of its choosing, and an object
 * cannot appear in the bucket without a row that says whose it is.
 *
 * The slot arrives `pending_review`. Confirming the upload does not change that;
 * only `media-review` does (`app.review_media`).
 *
 * REPLACE (owner, 2026-12-04; 0124): with `replaces`, the slot is a replacement for one of the caller's own photos
 * that is waiting for review or was not approved. Claiming it changes nothing anybody can see — the original keeps
 * its place until `media-confirm` swaps them in one transaction — and the replacement inherits nothing.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { extensionFor, objectKey, signUpload } from "../_shared/storage.ts";
import { log } from "../_shared/log.ts";

interface Body {
  content_type?: string;
  byte_size?: number;
  replaces?: string;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

serve(
  // Before discoverability on purpose: uploading a photo is part of BUILDING the
  // profile that makes an account discoverable.
  { name: "media-slot", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const body = (await req.json().catch(() => ({}))) as Body;
    const extension = extensionFor(body.content_type ?? "");
    if (!extension) throw Errors.invalid("content_type_unsupported");
    if (
      !Number.isInteger(body.byte_size) ||
      (body.byte_size as number) <= 0 ||
      (body.byte_size as number) > 8 * 1024 * 1024
    ) {
      throw Errors.invalid("byte_size_invalid");
    }

    if (body.replaces !== undefined && (typeof body.replaces !== "string" || !UUID.test(body.replaces))) {
      throw Errors.invalid("replaces_invalid");
    }

    const path = objectKey(caller.userId, extension);

    let id: string;
    let slot: number;
    try {
      const rows = body.replaces === undefined
        ? await db.callFn<{ id: string; slot: number }>(
          "app.claim_media_slot",
          {
            p_user_id: caller.userId,
            p_storage_path: path,
            p_content_type: body.content_type,
            p_byte_size: body.byte_size,
          },
        )
        : await db.callFn<{ id: string; slot: number }>(
          "app.claim_media_replacement",
          {
            p_user_id: caller.userId,
            p_replaces: body.replaces,
            p_storage_path: path,
            p_content_type: body.content_type,
            p_byte_size: body.byte_size,
          },
        );
      if (rows.length === 0) throw Errors.internal();
      id = rows[0].id;
      slot = rows[0].slot;
    } catch (err) {
      const code = (err as { code?: string })?.code;
      if (code === "23514") throw new DomainError("media_limit_reached", 409);
      // A stranger's photo and a nonexistent one get the SAME answer.
      if (code === "P0002") throw Errors.notFound();
      // Approved, never uploaded, or already replaced: only a waiting or not-approved photo is replaced.
      if (code === "55000") throw Errors.conflict("not_replaceable");
      throw err;
    }

    const upload = await signUpload(path);
    if (!upload) {
      // The row exists but nothing can be written to it. Left `pending_review`
      // with no `uploaded_at`, where it is served to nobody and the retention
      // job will clear it — rather than deleted here, which would hide a
      // storage fault behind a clean-looking failure.
      throw new DomainError("upload_unavailable", 503);
    }

    // The URL is NOT logged: it is a bearer credential for writing into this
    // user's media (rule 50). Only that one was issued.
    log.info("media.slot_claimed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      media_id: id,
      replacement: body.replaces !== undefined,
    });

    return json({ media_id: id, slot, upload_url: upload });
  },
);
