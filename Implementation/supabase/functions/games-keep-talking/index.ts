/**
 * games-keep-talking — the private mutual-consent decision after a session (PL-27).
 *
 * **The response is `mutual` or `closed`, and `closed` covers four different realities:**
 * they declined, both declined, the caller declined, and they have not decided yet. They
 * are indistinguishable on purpose. PL-30 is non-attributing, and a `pending` value would
 * make the wait observable — on a private consent decision the length of a wait IS the
 * answer, which is why rule 29 forbids a "waiting for them to accept" state at all.
 *
 * So this endpoint returns no counterparty field, no timestamp, and no progress of any
 * kind, and the decision itself is never logged: a logged `keep = false` would disclose to
 * a log store outside Canada exactly what the product refuses to disclose to the other
 * participant. Rule 50 now denies the field name outright.
 *
 * **Rule 75 binds the copy to this result.** "You're both Twinnin!" may render only on
 * `mutual` from this server — never inferred client-side because two local states look
 * positive. "You've been buzzed off." must NEVER render on `closed`: `closed` is the
 * private non-mutual outcome, and that string there would disclose a declining
 * participant. Neither string is bound to a widget yet, and
 * `test/branded_outcome_copy_test.dart` fails if one is.
 *
 * **M8-A: a mutual decision now creates the connection and a NEW persistent conversation**
 * (migration 0043), in the same transaction as the decision. THE RESPONSE IS UNCHANGED —
 * still one word, still no connection id, no counterparty field and no timestamp — because
 * what a caller may learn about the other participant is exactly what it was. The client
 * reads its connections from `connections-list`, which is a separate request about the
 * caller's own state rather than an answer about somebody else's.
 *
 * A blocked pair reaching mutual gets `closed`, like every other non-connecting reality:
 * a distinguishable `blocked` would tell the blocked user they were blocked.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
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
  keep?: boolean;
}

serve(
  { name: "games-keep-talking", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);

    const sessionId = requireUuid(b.session_id, "session_id");
    if (typeof b.keep !== "boolean") throw Errors.invalid("keep_required_boolean");

    const session = await loadSession(db, caller, sessionId);

    let rows: Array<{ outcome: string }> = [];
    try {
      rows = await db.callFn("app.record_keep_talking", {
        p_session_id: sessionId,
        p_user_id: caller.userId,
        p_keep: b.keep,
      });
    } catch (err) {
      classify(err, "game.keep_talking", caller, {
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
        // Decided before the session completed, or an attempt to reverse a recorded
        // decision. Distinguished from state, never from a message.
        [SqlState.invalidParameter]: session.status === "complete"
          ? new DomainError("decision_final", 409)
          : new DomainError("session_not_complete", 409),
      });
    }

    // THE DECISION AND THE OUTCOME ARE BOTH ABSENT FROM THIS LOG LINE. That a decision was
    // recorded is operationally useful; which way it went, and whether the pair matched,
    // is the private part. The north-star metric is derived in the database from
    // app.keep_talking_decisions, which stays inside the primary region.
    log.info("game.keep_talking_recorded", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      session_id: sessionId,
    });

    return json({ outcome: rows[0]?.outcome ?? null });
  },
);
