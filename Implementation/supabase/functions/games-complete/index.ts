/**
 * games-complete — close a finished session.
 *
 * Idempotent, and either participant may cause it: both clients reach the end of the
 * last round at roughly the same moment, so a second call must be a no-op rather than a
 * conflict.
 *
 * A session with an OPEN round is refused rather than recorded as abandoned. `abandoned`
 * carries unsettled questions about what happens to a half-answered round, and deciding
 * them here to make one call succeed would decide them by accident.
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
  { name: "games-complete", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const sessionId = requireUuid(b.session_id, "session_id");

    const session = await loadSession(db, caller, sessionId);

    let rows: Array<{ status: string; rounds_played: number }> = [];
    try {
      rows = await db.callFn("app.complete_game_session", {
        p_session_id: sessionId,
        p_actor_id: caller.userId,
      });
    } catch (err) {
      classify(err, "game.complete", caller, {
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
        // An already-complete session returns normally, so for an ACTIVE session this is
        // the open-round case; for anything else it is the status.
        [SqlState.invalidParameter]: session.status === "active"
          ? new DomainError("round_still_open", 409)
          : new DomainError(`session_${session.status}`, 409),
      });
    }

    const row = rows[0];

    log.info("game.session_completed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      session_id: sessionId,
      status: row?.status ?? "unknown",
      count: row?.rounds_played ?? 0,
    });

    return json({ status: row?.status ?? null, rounds_played: row?.rounds_played ?? 0 });
  },
);
