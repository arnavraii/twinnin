/**
 * games-invitation-respond — accept or decline an invitation to play.
 *
 * Acceptance is what creates the session, and the session's starting intensity is not a
 * parameter anywhere in this path: rule 15 makes every new pairing start at Icebreaker,
 * and `app.respond_to_game_invitation` has no argument through which a client could ask
 * for anything else.
 *
 * `403 not_permitted` covers two cases on purpose — the caller is the inviter rather than
 * the invitee, and a participant is no longer age eligible. Separating them would let a
 * caller probe the other account's eligibility.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  invitation_id?: string;
  accept?: boolean;
}

serve(
  { name: "games-invitation-respond", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);

    const invitationId = requireUuid(b.invitation_id, "invitation_id");
    if (typeof b.accept !== "boolean") throw Errors.invalid("accept_required_boolean");

    let rows: Array<{ status: string; session_id: string | null }> = [];
    try {
      rows = await db.callFn("app.respond_to_game_invitation", {
        p_actor_id: caller.userId,
        p_invitation_id: invitationId,
        p_accept: b.accept,
      });
    } catch (err) {
      classify(err, "game.invitation_respond", caller, {
        [SqlState.noData]: Errors.notFound(),
        [SqlState.noDataStandard]: Errors.notFound(),
        [SqlState.insufficientPrivilege]: new DomainError("not_permitted", 403),
        // Already answered the other way. Repeating the SAME response is idempotent in the
        // database and does not reach here.
        [SqlState.invalidParameter]: new DomainError("already_answered", 409),
      });
    }

    const row = rows[0];

    log.info("game.invitation_answered", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      // The status is a lifecycle state, not content. The session id is an opaque id.
      status: row?.status ?? "unknown",
      session_id: row?.session_id ?? undefined,
    });

    return json({ status: row?.status ?? null, session_id: row?.session_id ?? null });
  },
);
