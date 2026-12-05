/**
 * games-ready — confirm the caller is at the stage, before the first prompt is built.
 *
 * Own readiness only. `app.set_session_ready` takes the session and the actor and nothing
 * else, so there is no on-behalf-of path even in principle.
 *
 * The response is a boolean and never a timestamp: who arrived first is not information
 * either player needs, and it is the material a progress indicator would be built from —
 * which rule 29 forbids while waiting on another player.
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import {
  body,
  classify,
  loadSession,
  requireActive,
  requirePost,
  requireUuid,
  SqlState,
} from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  session_id?: string;
}

serve(
  { name: "games-ready", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const sessionId = requireUuid(b.session_id, "session_id");

    // Read the state first, so the refusal names the state rather than being derived from
    // a database message. The domain function performs the same checks itself.
    const session = await loadSession(db, caller, sessionId);
    requireActive(session);

    let rows: Array<{ both_ready: boolean }> = [];
    try {
      rows = await db.callFn("app.set_session_ready", {
        p_session_id: sessionId,
        p_user_id: caller.userId,
      });
    } catch (err) {
      classify(err, "game.ready", caller, {
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
        [SqlState.invalidParameter]: new DomainError(`session_${session.status}`, 409),
      });
    }

    log.info("game.ready_recorded", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      session_id: sessionId,
    });

    return json({ both_ready: rows[0]?.both_ready === true });
  },
);
