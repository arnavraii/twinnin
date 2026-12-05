/**
 * media-reorder — the owner sets the order of their own photos (owner, 2026-12-04; 0125). The first is the MAIN photo.
 *
 * ORDER IS NEVER APPROVAL. Moving a photo changes nothing about its review: another person is still served APPROVED
 * photos only (`app.servable_media`), in this order. The list must name exactly the caller's live photos, each once;
 * anything else is refused and nothing moves. The ids are opaque and are logged as a count only.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log } from "../_shared/log.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

serve(
  // Before discoverability, like every photo operation: ordering is part of BUILDING the profile.
  { name: "media-reorder", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const body = (await req.json().catch(() => ({}))) as { order?: unknown };
    const order = body.order;
    if (
      !Array.isArray(order) || order.length === 0 || order.length > 6 ||
      !order.every((x) => typeof x === "string" && UUID.test(x))
    ) {
      throw Errors.invalid("order_invalid");
    }

    try {
      // An explicit uuid[] cast: an untyped array parameter would leave the overload to guess.
      await db.query(`select app.reorder_media($1::uuid, $2::uuid[])`, [caller.userId, order]);
    } catch (err) {
      // Not exactly the caller's live photos: someone else's, a removed one, a duplicate or a partial list.
      if ((err as { code?: string })?.code === "22023") throw Errors.invalid("order_invalid");
      throw err;
    }

    log.info("media.reordered", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      count: order.length,
    });

    return json({ reordered: true });
  },
);
