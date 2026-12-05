/**
 * games-reveal — the round's answers, once the server releases them.
 *
 * **The response shape is identical before and after reveal.** Three fields either way,
 * with `other_option_key` null until both answers are committed. A field that appeared
 * only on reveal, or a 204 before it, would make the shape itself the disclosure — which
 * is the mistake this endpoint exists to not make.
 *
 * There is no counterparty timestamp in the response and none in the domain function:
 * knowing WHEN the other answered discloses who answered first, and rule 29's ban on a
 * progress indicator while waiting on another player is there precisely because the
 * duration leaks.
 *
 * A mismatch is CONTENT, not failure (rule 24). Two option keys come back and nothing
 * about agreement, correctness or score. For a preference game there is no correct answer
 * to report, and reporting one would teach strategic answering.
 *
 * `role` is the caller's authoritative role in the round (`subject`, `predictor`, or
 * null for a game with no subject). It is the same value before and after the reveal
 * and is the same value `games-round` returned, so it adds no information about the
 * other participant's progress. It is here so the client can INTERPRET two option keys
 * — whose key is the truthful answer and whose is the prediction — from one
 * authoritative response instead of from state it remembered. **Accuracy is still not
 * reported**: for Guess Me the response remains two keys and a role, and no verdict.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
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
  round_index?: number;
}

serve(
  { name: "games-reveal", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);

    const sessionId = requireUuid(b.session_id, "session_id");
    if (!Number.isInteger(b.round_index) || (b.round_index as number) < 0) {
      throw Errors.invalid("round_index_required_integer");
    }

    // A complete session's rounds stay readable — the reveal is the result the players
    // look back at — so this is deliberately not gated on `active`.
    await loadSession(db, caller, sessionId);

    let rows: Array<{
      revealed: boolean;
      own_option_key: string | null;
      other_option_key: string | null;
    }> = [];
    try {
      rows = await db.callFn("app.round_reveal", {
        p_session_id: sessionId,
        p_round_index: b.round_index,
        p_user_id: caller.userId,
      });
    } catch (err) {
      classify(err, "game.reveal", caller, {
        [SqlState.noData]: Errors.notFound(),
        [SqlState.noDataStandard]: Errors.notFound(),
      });
    }

    const row = rows[0];
    const revealed = row?.revealed === true;

    // The round exists and the caller is a participant — `round_reveal` just proved
    // both — so this cannot raise for a reason the classification above did not cover.
    const role = await db.queryOne<{ role: "subject" | "predictor" | null }>(
      `select app.round_role_for_user($1, $2, $3) as role`,
      [sessionId, b.round_index, caller.userId],
    );

    log.info("game.reveal_read", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      session_id: sessionId,
      round_index: b.round_index,
      revealed,
    });

    // ONE shape, both branches. `other_option_key` is null until the server releases it,
    // and the key set does not change.
    return json({
      revealed,
      role: role?.role ?? null,
      own_option_key: row?.own_option_key ?? null,
      other_option_key: revealed ? row?.other_option_key ?? null : null,
    });
  },
);
