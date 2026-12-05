/**
 * games-reactions — PL-22, product owner decision 2026-11-26.
 *
 * POST `{ action: "list", session_id, round_index }` → `{ mine, theirs }`: the caller's own reaction to a round and
 * the other person's, each one of the four approved keys or null. Neither exists before the round is revealed.
 *
 * POST `{ action: "send", session_id, round_index, reaction }` → `{ recorded: true }`. Refused 409
 * `round_not_revealed` until BOTH people have answered, so a reaction can never hint at an answer before the reveal.
 * Changing a reaction replaces it.
 *
 * Four fixed TEXT reactions, never emoji (rule 29) and never free text: free-text messaging belongs to the persistent
 * chat that a mutual Keep Talking creates. The reaction itself is never logged (rule 50; log.ts denies the family).
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

const REACTIONS = new Set(["surprised", "see_your_point", "keep_going", "was_fun"]);

interface Body {
  action?: string;
  session_id?: string;
  round_index?: number;
  reaction?: string;
}

serve(
  { name: "games-reactions", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const sessionId = requireUuid(b.session_id, "session_id");
    if (
      typeof b.round_index !== "number" || !Number.isInteger(b.round_index) || b.round_index < 0
    ) {
      throw Errors.invalid("round_index_invalid");
    }
    const notFound = {
      [SqlState.noData]: new DomainError("not_found", 404),
      [SqlState.noDataStandard]: new DomainError("not_found", 404),
    };

    const action = b.action ?? "list";
    if (action === "list") {
      let rows: Array<{ mine: string | null; theirs: string | null }> = [];
      try {
        rows = await db.callFn("app.round_reactions_for", {
          p_actor: caller.userId,
          p_session: sessionId,
          p_round: b.round_index,
        });
      } catch (err) {
        classify(err, "game.reactions_list", caller, notFound);
      }
      return json({ mine: rows[0]?.mine ?? null, theirs: rows[0]?.theirs ?? null });
    }

    if (action !== "send") throw Errors.invalid("unknown_action");
    if (typeof b.reaction !== "string" || !REACTIONS.has(b.reaction)) {
      throw Errors.invalid("reaction_invalid");
    }
    try {
      await db.callFn("app.react_to_round", {
        p_actor: caller.userId,
        p_session: sessionId,
        p_round: b.round_index,
        p_reaction: b.reaction,
      });
    } catch (err) {
      classify(err, "game.reactions_send", caller, {
        ...notFound,
        [SqlState.invalidParameter]: new DomainError("round_not_revealed", 409),
        [SqlState.insufficientPrivilege]: new DomainError("session_not_permitted", 403),
      });
    }
    log.info("game.reaction_recorded", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      session_id: sessionId,
    });
    return json({ recorded: true });
  },
);
