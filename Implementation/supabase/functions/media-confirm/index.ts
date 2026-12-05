/**
 * media-confirm — the bytes have arrived.
 *
 * **Confirming is not approving.** After confirming, `app.publish_on_upload` (0129, CR-070) decides whether the photo
 * is published at once, by the photo publication policy (`app.policy_may_publish`): `dev_all_auto` (CR-071) publishes
 * ANY account's upload, but only in a database marked `dev`; `synthetic_auto` (CR-070) only synthetic accounts. Never
 * when the person has an open report, or the client asked for review. Otherwise it stays `pending_review` and
 * a human decides. `hold_for_review` is the client's PhotoGuard outcome reduced to one bit
 * (flagged, or the check could not run); it can only ADD review. It is NOT a security control: on DEV a
 * modified app that omits it publishes its own photo, which is the documented residual risk of CR-071; outside a database
 * marked `dev` no real person's photo is published by policy at all. The score is never sent (CR-068). This endpoint exists so that a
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
    const body = (await req.json().catch(() => ({}))) as { media_id?: string; hold_for_review?: unknown };
    if (typeof body.media_id !== "string") throw Errors.invalid("media_id_required");
    if (body.hold_for_review !== undefined && typeof body.hold_for_review !== "boolean") {
      throw Errors.invalid("hold_for_review_must_be_boolean");
    }
    // Absent means no hold was asked for (an older client); the policy still decides everything else.
    const hold = body.hold_for_review === true;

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

    // Publication is decided AFTER the swap committed. If it fails, the photo simply stays waiting for a human.
    let state = "pending_review";
    try {
      const pub = await db.callFn("app.publish_on_upload", {
        p_user_id: caller.userId,
        p_id: body.media_id,
        p_hold: hold,
      }) as Array<{ publish_on_upload: string }>;
      state = pub[0]?.publish_on_upload ?? "pending_review";
    } catch {
      state = "pending_review";
    }

    log.info("media.upload_confirmed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      media_id: body.media_id,
      ...(retired ? { replaced_media_id: retired } : {}),
    });

    return json({
      confirmed: true,
      state,
      ...(retired ? { replaced: retired } : {}),
    });
  },
);
