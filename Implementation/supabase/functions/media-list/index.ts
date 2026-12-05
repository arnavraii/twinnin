/**
 * media-list — a person's photos, as short-lived signed URLs.
 *
 * Who may see what is `app.servable_media`'s decision, not this endpoint's: own
 * media including unreviewed, anyone else's only once approved, and nothing at
 * all to a viewer who is not interactive (rule 14).
 *
 * **URLs are minted per request and expire in minutes** (rule 47). They are not
 * cached, not stored and not logged: a signed URL is a bearer credential for a
 * photograph of a real person.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { READ_TTL, signRead } from "../_shared/storage.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "media-list", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const body = (await req.json().catch(() => ({}))) as { user_id?: string };
    const subject = typeof body.user_id === "string" ? body.user_id : caller.userId;

    const rows = await db.callFn<{
      id: string;
      storage_path: string;
      slot: number;
    }>("app.servable_media", {
      p_viewer_id: caller.userId,
      p_subject_id: subject,
    });

    // State is returned for the OWNER only, so they can see that a photo is
    // still waiting on review. A viewer learns nothing about another person's
    // moderation history — it is not theirs to know.
    const own = subject === caller.userId;
    const states = own
      ? await db.query<{ id: string; state: string }>(
        `select id, state from app.profile_media where user_id = $1`,
        [caller.userId],
      )
      : [];
    const stateById = new Map(states.map((s) => [s.id, s.state]));

    const photos = [];
    for (const row of rows) {
      const url = await signRead(row.storage_path);
      if (!url) continue;
      photos.push({
        id: row.id,
        slot: row.slot,
        url,
        ...(own ? { state: stateById.get(row.id) ?? "pending_review" } : {}),
      });
    }

    // The owner's NOT-APPROVED photos (owner, 2026-12-04; 0124): a state and a place, never a URL or a path — the
    // object was deleted at rejection — so the person can see it was not approved and replace or dismiss it.
    const rejected = own
      ? await db.callFn<{ id: string; slot: number }>("app.own_rejected_media", { p_user_id: caller.userId })
      : [];

    log.info("media.listed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      own,
      count: photos.length,
    });

    return json({
      photos,
      ...(own ? { rejected: rejected.map((r) => ({ id: r.id, slot: r.slot })) } : {}),
      expires_in: READ_TTL,
    });
  },
);
