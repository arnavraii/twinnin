/**
 * games-abandon — the exit from a session that can no longer be played.
 *
 * It exists because the lifecycle had a dead end: every game endpoint is gated on age
 * eligibility (rule 14), so a participant who loses it with a round open cannot answer,
 * `games-complete` refuses a session with an open round, and the session therefore stays
 * active for ever — blocking the pair from ever starting another.
 *
 * **It does not report why, and the refusal is not a disclosure either.** A call that could
 * only succeed when the counterparty is ineligible would make success a reliable test of
 * another account's eligibility (rule 64). The permitting condition is "this session cannot
 * continue", which covers a lost eligibility and a dropped ceiling alike, and the response
 * names neither. `409 session_can_continue` tells the caller only that their own session is
 * fine, which `games-round` succeeding would have told them anyway.
 *
 * **It is not "quit this game".** Leaving a session that can still be played is a separate
 * product decision, with its own screens and its own rules about a half-answered round, and
 * it is not settled here. The session is marked `abandoned`, never `complete`, so it does
 * not reach the Keep Talking decision — an account that is not age eligible is inert, and
 * a connection to it is precisely what rule 14 forbids.
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import {
  body,
  classify,
  loadSession,
  requirePost,
  requireUuid,
  SqlState,
} from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  session_id?: string;
}

serve(
  { name: "games-abandon", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const sessionId = requireUuid(b.session_id, "session_id");

    const session = await loadSession(db, caller, sessionId);

    let rows: Array<{ status: string }> = [];
    try {
      rows = await db.callFn("app.abandon_unplayable_session", {
        p_session_id: sessionId,
        p_actor_id: caller.userId,
      });
    } catch (err) {
      classify(err, "game.abandon", caller, {
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
        // For an ACTIVE session this is the "it can still be played" refusal; for any
        // other status it is the status. Classified from state, never from a message.
        [SqlState.invalidParameter]: session.status === "active"
          ? new DomainError("session_can_continue", 409)
          : new DomainError(`session_${session.status}`, 409),
      });
    }

    log.info("game.session_abandoned", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      session_id: sessionId,
      status: rows[0]?.status ?? "unknown",
    });

    return json({ status: rows[0]?.status ?? null });
  },
);
