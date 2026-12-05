/**
 * games-invite — invite a match to play a specific game.
 *
 * The caller is the inviter, always: the actor is `caller.userId` and there is no field in
 * the body through which a client could name one. "No client-controlled identity" is
 * therefore a property of this handler's inputs rather than a validation it performs.
 *
 * It creates no session. A session exists when the invitee accepts (0027), because a
 * session created on one person's intent would consume prompts from the catalogue for a
 * game the other has not agreed to play.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  match_id?: string;
  game_type?: string;
}

/** FDD 5.7: five MVP games, each with its own renderer. Validated as a shape, not a count. */
const GAME_TYPES = new Set([
  "would_you_rather",
  "red_green_flag",
  "guess_me",
  "who_is_more_likely",
  "chemistry_cards",
]);

serve(
  { name: "games-invite", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);

    const matchId = requireUuid(b.match_id, "match_id");
    if (!b.game_type || !GAME_TYPES.has(b.game_type)) {
      throw Errors.invalid("game_type_invalid");
    }

    let rows: Array<{ invitation_id: string }> = [];
    try {
      rows = await db.callFn("app.invite_to_game", {
        p_actor_id: caller.userId,
        p_match_id: matchId,
        p_game_type: b.game_type,
      });
    } catch (err) {
      classify(err, "games.invite", caller, {
        // A match that does not exist, has ended, or is not the caller's. One code.
        [SqlState.noData]: Errors.notFound(),
        [SqlState.noDataStandard]: Errors.notFound(),
        // Either participant is not age eligible. ONE code for both, because a
        // distinguishable refusal would make a counterparty's eligibility readable
        // (rule 64) — the database already refuses with one message for the same reason.
        [SqlState.insufficientPrivilege]: new DomainError("pair_cannot_start_game", 403),
        // A pending invitation or an active session already exists for this pair.
        [SqlState.uniqueViolation]: new DomainError("already_in_progress", 409),
      });
    }

    log.info("game.invitation_created", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      game_type: b.game_type,
    });

    return json({ invitation_id: rows[0]?.invitation_id ?? null }, 201);
  },
);
