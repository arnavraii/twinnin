/**
 * media-confirm — the bytes have arrived.
 *
 * **Confirming is not approving.** The row stays `pending_review`; a human
 * decides whether another person ever sees it. This endpoint exists so that a
 * row whose upload silently failed is distinguishable from one whose upload
 * worked, and so the first kind is never shown to anybody — including its owner.
 *
 * REPLACE (owner, 2026-12-04; 0124): for a replacement, confirming SWAPS it in for the original in one transaction
 * (`app.complete_media_upload`). The original is retired — never served again, its row kept — and its object is then
 * deleted here, best effort and after the state change, exactly as `media-remove` does. If the original changed
 * meanwhile nothing is swapped: the new upload is served to nobody and its object is deleted.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { removeObject } from "../_shared/storage.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "media-confirm", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const body = (await req.json().catch(() => ({}))) as { media_id?: string };
    if (typeof body.media_id !== "string") throw Errors.invalid("media_id_required");

    let rows: {
      confirmed: boolean;
      retired_id: string | null;
      retired_path: string | null;
      retired_object_exists: boolean | null;
    }[];
    try {
      rows = await db.callFn("app.complete_media_upload", { p_user_id: caller.userId, p_id: body.media_id });
    } catch (err) {
      const code = (err as { code?: string })?.code;
      if (code === "55000" || code === "23505" || code === "23P01") {
        // NOTHING WAS SWAPPED (the transaction rolled back): the original stays exactly as it was. The new upload is
        // served to nobody; its object is deleted so it is not left behind. The query is the ownership check.
        const own = await db.query<{ storage_path: string }>(
          `select storage_path from app.profile_media
            where id = $1 and user_id = $2 and uploaded_at is null`,
          [body.media_id, caller.userId],
        );
        if (own.length > 0) await removeObject(own[0].storage_path);
        throw new DomainError("replacement_stale", 409);
      }
      throw err;
    }
    if (!rows[0]?.confirmed) throw Errors.notFound();

    const retired = rows[0].retired_id;
    // Best effort, and deliberately after the swap: the retired photo is already unservable even if this fails.
    if (retired && rows[0].retired_object_exists && rows[0].retired_path) {
      await removeObject(rows[0].retired_path);
    }

    log.info("media.upload_confirmed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      media_id: body.media_id,
      ...(retired ? { replaced_media_id: retired } : {}),
    });

    return json({
      confirmed: true,
      state: "pending_review",
      ...(retired ? { replaced: retired } : {}),
    });
  },
);
