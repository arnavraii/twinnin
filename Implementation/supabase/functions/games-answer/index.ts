/**
 * games-answer — submit the caller's own answer to the current round.
 *
 * What this endpoint cannot be asked to do, by the shape of its inputs rather than by a
 * check it performs:
 *
 *   * **submit for the other participant** — the actor is `caller.userId`; there is no
 *     user field in the body;
 *   * **supply a score, a relevance weight, a chemistry dimension or a reveal flag** —
 *     `app.submit_answer` has no such parameter, so "client-provided scoring values are
 *     ignored" is not a validation that could be forgotten;
 *   * **name the prompt** — the round determines the prompt; a source or version in the
 *     body would be meaningless, and any extra field is simply unread.
 *
 * The response carries `revealed` and never the counterparty's answer. Reading the other
 * answer is `games-reveal`'s job, and it releases nothing until the server says so.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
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
  round_index?: number;
  option_key?: string;
}

serve(
  { name: "games-answer", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);

    const sessionId = requireUuid(b.session_id, "session_id");
    if (!Number.isInteger(b.round_index) || (b.round_index as number) < 0) {
      throw Errors.invalid("round_index_required_integer");
    }
    // Shape only. Whether the key is an option on the prompt actually served is the
    // server's question, answered in the domain function AND by a table trigger.
    if (
      typeof b.option_key !== "string" || b.option_key.length === 0 ||
      b.option_key.length > 64
    ) {
      throw Errors.invalid("option_key_required");
    }

    const session = await loadSession(db, caller, sessionId);
    requireActive(session);

    let rows: Array<{ accepted: boolean; revealed: boolean }> = [];
    try {
      rows = await db.callFn("app.submit_answer", {
        p_session_id: sessionId,
        p_round_index: b.round_index,
        p_user_id: caller.userId,
        p_option_key: b.option_key,
      });
    } catch (err) {
      classify(err, "game.answer", caller, {
        // No such round in this session. The session itself was already resolved.
        [SqlState.noData]: Errors.notFound(),
        [SqlState.noDataStandard]: Errors.notFound(),
        // The key is not an option on the prompt that was served.
        [SqlState.checkViolation]: new DomainError("invalid_option", 400),
        // The session is active (checked above), so this is the other meaning: an answer
        // locks once committed. A retry of the SAME key is idempotent and never arrives
        // here — which is the distinction that keeps someone who has seen a reveal from
        // changing their answer afterwards.
        [SqlState.invalidParameter]: new DomainError("answer_locked", 409),
      });
    }

    const row = rows[0];

    // The ANSWER IS NEVER LOGGED. Rule 50 denies it by field name, and platform logs are
    // stored outside Canada — a logged option key is an international transfer of intimate
    // personal data. Only that an answer was recorded, and whether the round is now
    // revealed, which is a server fact about both participants rather than either answer.
    log.info("game.answer_recorded", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      session_id: sessionId,
      round_index: b.round_index,
      revealed: row?.revealed === true,
    });

    return json({ accepted: row?.accepted === true, revealed: row?.revealed === true });
  },
);
