/**
 * media-remove — the owner takes their own photo down.
 *
 * Distinct from a rejection, and recorded as such: who decided is the whole
 * difference. The object is deleted from the bucket here; the row stays in
 * `removed` so the decision is auditable and so a second delete is a no-op.
 *
 * A NOT-APPROVED photo (owner, 2026-12-04; 0124) is DISMISSED rather than removed: it stays `rejected` (who decided
 * is kept) and stops being listed to its owner. Its object was already deleted at rejection.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { removeObject } from "../_shared/storage.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "media-remove", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const body = (await req.json().catch(() => ({}))) as { media_id?: string };
    if (typeof body.media_id !== "string") throw Errors.invalid("media_id_required");

    // The path is read BEFORE the state change, and only for a row this caller
    // owns — the query is the ownership check as well as the lookup.
    const rows = await db.query<{ storage_path: string; state: string }>(
      `select storage_path, state::text as state from app.profile_media
        where id = $1 and user_id = $2 and (state <> 'rejected' or retired_at is null)`,
      [body.media_id, caller.userId],
    );
    if (rows.length === 0) throw Errors.notFound();

    const ok = await db.callFn<{ remove_media: boolean }>("app.remove_media", {
      p_user_id: caller.userId,
      p_id: body.media_id,
    });
    if (!ok[0]?.remove_media) throw Errors.notFound();

    // Best effort, and deliberately after the state change: a removed photo must
    // stop being servable even if the object delete fails, and the retention job
    // sweeps what is left.
    if (rows[0].state !== "rejected") await removeObject(rows[0].storage_path);

    log.info("media.removed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      media_id: body.media_id,
    });

    return json({ removed: true });
  },
);
