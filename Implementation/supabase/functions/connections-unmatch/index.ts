/**
 * connections-unmatch — functional completion (2026-11-25). FDD 5.4 / 5.13, M1 CN-13/14 and T7.
 *
 * POST `{ user_id }` ends the connection, its conversation, the match, any live call, pending game
 * invitations and unfinished sessions for the pair, in one transaction (`app.unmatch`). It is
 * irreversible. It records no block and tells the other person nothing: their surfaces simply stop
 * offering the pairing, exactly as after any other ending.
 *
 * It is the same answer whether or not a pairing existed, so it cannot probe for accounts. It is a
 * LEAVING path, so a restriction never refuses it and no counter throttles it.
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "connections-unmatch", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<{ user_id?: string }>(req);
    const subject = requireUuid(b.user_id, "user_id");

    let rows: Array<{ connection_ended: boolean; match_ended: boolean }> = [];
    try {
      rows = await db.callFn("app.unmatch", { p_actor: caller.userId, p_subject: subject });
    } catch (err) {
      classify(err, "connections.unmatch", caller, {
        [SqlState.checkViolation]: new DomainError("cannot_unmatch_self", 400),
      });
    }
    log.info("connections.unmatch_recorded", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      connection_ended: rows[0]?.connection_ended ?? false,
    });
    // One answer, whatever existed: what the CALLER's own surfaces must drop is "this pairing".
    return json({ unmatched: true });
  },
);
