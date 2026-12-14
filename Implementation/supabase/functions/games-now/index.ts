/**
 * games-now — functional completion (2026-11-25). FDD 5.5, M0 S2 (baseline only), M1 PL-04..PL-07, PL-10.
 *
 * POST `{ action: "enter", game_type }` joins the availability pool and pairs at once if a compatible person is
 *   waiting (app.game_now_enter: eligibility never weaker than Discover's, both ways).
 * POST `{ action: "status" }` reports the CALLER's state: idle | searching | unavailable | found | decided |
 *   started | closed. Before the decision window ends the caller sees only their OWN decision; a pairing that did
 *   not start is `closed` for both alike, and only once the window is over (rule 29).
 * POST `{ action: "respond", pairing_id, accept }` records the caller's PRIVATE, final answer: `{ recorded: true }`
 *   whatever happens next.
 * POST `{ action: "leave" }` leaves the pool. Leaving is never refused by a restriction or a throttle.
 *
 * Never logged: the answer, the counterparty, the game state. Opaque ids only (rule 50).
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

const GAMES = new Set([
  "would_you_rather",
  "red_green_flag",
  "guess_me",
  "chemistry_cards",
  "who_is_more_likely",
]);

interface Body {
  action?: string;
  game_type?: string;
  pairing_id?: string;
  accept?: boolean;
}

interface Row {
  state: string;
  pairing_id: string | null;
  game_type: string | null;
  counterparty_name: string | null;
  decided: boolean;
  session_id: string | null;
}

function shape(r: Row | undefined) {
  const state = r?.state ?? "idle";
  return {
    state,
    pairing_id: r?.pairing_id ?? null,
    game_type: r?.game_type ?? null,
    // Named only on the card itself and once started; never on `closed` (non-attributing, PL-10).
    counterparty_name: state === "found" || state === "decided" || state === "started"
      ? (r?.counterparty_name ?? null)
      : null,
    session_id: state === "started" ? (r?.session_id ?? null) : null,
  };
}

serve(
  { name: "games-now", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const action = b.action ?? "status";
    const errors = {
      [SqlState.noData]: new DomainError("not_found", 404),
      [SqlState.noDataStandard]: new DomainError("not_found", 404),
      [SqlState.insufficientPrivilege]: Errors.notEligible(),
      [SqlState.checkViolation]: new DomainError("decision_final", 409),
      [SqlState.invalidParameter]: new DomainError("decision_window_ended", 409),
      // 0137: joining Game Now is a request and needs the caller's own six profile essentials.
      TWE01: new DomainError("profile_essentials_incomplete", 403),
    };

    let rows: Row[] = [];
    try {
      switch (action) {
        case "status":
          rows = await db.callFn<Row>("app.game_now_status", { p_user: caller.userId });
          break;
        case "enter":
          if (typeof b.game_type !== "string" || !GAMES.has(b.game_type)) {
            throw Errors.invalid("game_type_invalid");
          }
          rows = await db.callFn<Row>("app.game_now_enter", {
            p_user: caller.userId,
            p_game: b.game_type,
          });
          break;
        case "leave":
          await db.callFn("app.game_now_leave", { p_user: caller.userId });
          rows = await db.callFn<Row>("app.game_now_status", { p_user: caller.userId });
          break;
        case "respond": {
          const pairing = requireUuid(b.pairing_id, "pairing_id");
          if (typeof b.accept !== "boolean") throw Errors.invalid("accept_required_boolean");
          await db.callFn("app.game_now_respond", {
            p_user: caller.userId,
            p_pairing: pairing,
            p_accept: b.accept,
          });
          log.info("game.now_responded", {
            user_id: caller.userId,
            correlation_id: caller.correlationId,
          });
          return json({ recorded: true });
        }
        default:
          throw Errors.invalid("unknown_action");
      }
    } catch (err) {
      if (err instanceof DomainError) throw err;
      classify(err, "game.now", caller, errors);
    }
    return json(shape(rows[0]));
  },
);
