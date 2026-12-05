/**
 * games-escalation — functional completion (2026-11-25). FDD 5.9, M1 PL-23/PL-24, TDD E2.
 *
 * POST `{ session_id, action: "state" }` answers ONLY about the caller: whether THEY are being asked to go up a
 * level, from which level to which. It never depends on the other participant's decision.
 *
 * POST `{ session_id, action: "decide", from_level, raise }` records the caller's PRIVATE, final decision and
 * answers `{ recorded: true }` — the SAME body whether it raised the level, the other person declined, or the
 * other person has not answered (TDD E2: constant in shape between declined, not yet answered and never offered).
 * The pair learns of a raise only from the level the next round is served at.
 *
 * Never logged: neither the decision nor whether the level rose (rule 50; log.ts denies the decision/consent
 * families by name).
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

const LEVEL = /^(icebreaker|romantic|flirty|chemistry|spicy)$/;

interface Body {
  session_id?: string;
  action?: string;
  from_level?: string;
  raise?: boolean;
}

serve(
  { name: "games-escalation", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const sessionId = requireUuid(b.session_id, "session_id");
    const notFound = {
      [SqlState.noData]: new DomainError("not_found", 404),
      [SqlState.noDataStandard]: new DomainError("not_found", 404),
    };

    if ((b.action ?? "state") === "state") {
      let rows: Array<{ offered: boolean; from_level: string; to_level: string | null }> = [];
      try {
        rows = await db.callFn("app.escalation_state", {
          p_session_id: sessionId,
          p_user_id: caller.userId,
        });
      } catch (err) {
        classify(err, "game.escalation_state", caller, notFound);
      }
      const r = rows[0];
      return json({
        offered: r?.offered === true,
        from_level: r?.from_level ?? null,
        to_level: r?.offered === true ? r.to_level : null,
      });
    }

    if (b.action !== "decide") throw Errors.invalid("unknown_action");
    if (typeof b.from_level !== "string" || !LEVEL.test(b.from_level)) {
      throw Errors.invalid("from_level_invalid");
    }
    if (typeof b.raise !== "boolean") throw Errors.invalid("raise_required_boolean");

    try {
      await db.callFn("app.record_escalation", {
        p_session_id: sessionId,
        p_user_id: caller.userId,
        p_from_level: b.from_level,
        p_raise: b.raise,
      });
    } catch (err) {
      classify(err, "game.escalation_decide", caller, {
        ...notFound,
        // Not offered from this level (not yet, already decided at another, or above the ceiling). Depends only on
        // the caller's own state and the session's visible level, never on the other person's decision.
        [SqlState.invalidParameter]: new DomainError("escalation_not_offered", 409),
        [SqlState.checkViolation]: new DomainError("decision_final", 409),
        [SqlState.insufficientPrivilege]: Errors.notEligible(),
      });
    }

    log.info("game.escalation_recorded", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      session_id: sessionId,
    });
    return json({ recorded: true });
  },
);
