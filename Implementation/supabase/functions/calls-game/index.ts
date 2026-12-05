/**
 * calls-game — in-call games, product owner decision 2026-11-26.
 *
 * POST `{ action: "state", call_id }` → `{ available, invitation, session }` for a call the caller is CONNECTED on:
 *   * `available` — whether a game may be offered now (one false for every refusal: a counterparty's eligibility or
 *     restriction is never readable, rule 64);
 *   * `invitation` — `{ id, game_type, mine }` for a pending invitation between the pair, or null;
 *   * `session` — `{ id, game_type }` for the pair's active session, or null.
 *
 * POST `{ action: "invite", call_id, game_type }` → `{ invitation_id }`. The ordinary invitation path
 * (app.invite_to_game), recorded with its call. Idempotent while one is pending.
 *
 * The game runs through the ordinary games-* functions; this endpoint never touches the call itself — no media key,
 * room, token or call state is read or written here, so E2EE and the call controls are exactly what M8-D shipped.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

const GAMES = new Set([
  "chemistry_cards",
  "would_you_rather",
  "who_is_more_likely",
  "guess_me",
  "red_green_flag",
]);

interface Body {
  action?: string;
  call_id?: string;
  game_type?: string;
}

interface StateRow {
  available: boolean;
  invitation_id: string | null;
  invitation_game: string | null;
  invited_by_me: boolean | null;
  session_id: string | null;
  session_game: string | null;
}

serve(
  { name: "calls-game", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const callId = requireUuid(b.call_id, "call_id");
    const action = b.action ?? "state";

    if (action === "state") {
      let rows: StateRow[] = [];
      try {
        rows = await db.callFn("app.call_game_state", { p_actor: caller.userId, p_call: callId });
      } catch (err) {
        classify(err, "calls.game_state", caller, {});
      }
      const r = rows[0];
      return json({
        available: r?.available === true,
        invitation: r?.invitation_id
          ? { id: r.invitation_id, game_type: r.invitation_game, mine: r.invited_by_me === true }
          : null,
        session: r?.session_id ? { id: r.session_id, game_type: r.session_game } : null,
      });
    }

    if (action !== "invite") throw Errors.invalid("unknown_action");
    if (typeof b.game_type !== "string" || !GAMES.has(b.game_type)) {
      throw Errors.invalid("game_type_invalid");
    }

    let id: string | null = null;
    try {
      const rows = await db.callFn<{ invite_in_call: string }>("app.invite_in_call", {
        p_actor: caller.userId,
        p_call: callId,
        p_game: b.game_type,
      });
      id = rows[0]?.invite_in_call ?? null;
    } catch (err) {
      classify(err, "calls.game_invite", caller, {
        [SqlState.noData]: new DomainError("call_not_live", 404),
        [SqlState.noDataStandard]: new DomainError("call_not_live", 404),
        [SqlState.insufficientPrivilege]: new DomainError("pair_cannot_start_game", 403),
        [SqlState.uniqueViolation]: new DomainError("already_in_progress", 409),
      });
    }
    log.info("calls.game_invited", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      call_id: callId,
    });
    return json({ invitation_id: id });
  },
);
