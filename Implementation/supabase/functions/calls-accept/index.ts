/**
 * calls-accept — M8-D. The recipient answers.
 *
 * **Eligibility is re-read at the accept, and that is the check that earns its place.** The
 * gap between a phone ringing and somebody answering it is exactly where a block, a
 * connection ending or a loss of eligibility lands. `app.accept_call` ENDS the call as the
 * collapsed `unavailable` in that case and returns the ended state rather than raising —
 * raising would roll the update back and leave it ringing (0053, suite 290 §E).
 *
 * So an `ended` result here is not an error to swallow: it is the authoritative outcome,
 * returned as a 409 with no room and no key. The client's incoming screen dismisses.
 *
 * **Idempotent.** A retried accept returns the same room. A tap that times out on the
 * network must not make an answered call unanswerable.
 */

import { requireCallsAvailable } from "../_shared/features.ts";
import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { issueJoinToken } from "../_shared/calls.ts";
import { log } from "../_shared/log.ts";

interface Body {
  call_id?: string;
}

interface AcceptRow {
  call_id: string;
  room_name: string | null;
  medium: "voice" | "video";
  e2ee_key: string | null;
  state: "ringing" | "connected" | "ended";
}

serve(
  { name: "calls-accept", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    // R-1: refused before any work when calls are switched off (policy data, 403 — never a 5xx).
    await requireCallsAvailable(db);
    const b = await body<Body>(req);
    const callId = requireUuid(b.call_id, "call_id");

    let rows: AcceptRow[] = [];
    try {
      rows = await db.callFn("app.accept_call", {
        p_actor: caller.userId,
        p_call_id: callId,
      });
    } catch (err) {
      classify(err, "call.accept", caller, {
        // An initiator trying to answer their own call.
        [SqlState.insufficientPrivilege]: new DomainError("not_the_recipient", 403),
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
        [SqlState.invalidParameter]: new DomainError("call_over", 409),
      });
    }

    const r = rows[0];
    if (!r) throw Errors.internal();

    if (r.state === "ended") {
      // The pair stopped being callable between the ring and the answer. One code, no
      // reason: the domain function has already collapsed a block with an ineligible
      // counterparty and this must not re-split it.
      log.info("call.accept_refused", {
        user_id: caller.userId,
        call_id: callId,
        correlation_id: caller.correlationId,
        state: r.state,
      });
      throw new DomainError("call_over", 409);
    }

    const join = await issueJoinToken(db, caller, callId);

    log.info("call.accepted", {
      user_id: caller.userId,
      call_id: callId,
      correlation_id: caller.correlationId,
      medium: r.medium,
      state: r.state,
    });

    return json({
      call_id: r.call_id,
      state: r.state,
      medium: r.medium,
      join,
    });
  },
);
