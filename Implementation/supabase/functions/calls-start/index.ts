/**
 * calls-start — M8-D. Places a voice or video call on a connection.
 *
 * **The eligibility boundary is the domain layer's, not this function's.**
 * `app.start_call` asks `app.call_eligibility` (0046) — active connection + persistent
 * conversation + both users interaction-eligible — and this endpoint has no opinion about
 * any of the three. There is no parameter that could assert one.
 *
 * **Idempotent, because a double tap is normal.** A second start on the same connection
 * returns the call already in flight with `reused: true`, whoever placed it. Two people
 * tapping at the same instant therefore produce ONE call rather than two rooms with one
 * person in each — and the second tapper is told `is_initiator: false`, so their client
 * shows the incoming screen instead of the outgoing one.
 *
 * **The refusal carries no reason.** `unavailable` already collapses a blocked pair with an
 * ineligible counterparty inside 0046, and returning the distinction here would undo that
 * for the sake of a nicer error message. A caller who is told only "no" cannot use the
 * endpoint as an oracle for whether they have been blocked.
 *
 * Nothing here logs the room, the media key or the token: all three are denied families in
 * log.ts, and the token is never in a variable this file can see — `issueJoinToken` returns
 * it straight into the response body.
 */

import { requireCallsAvailable } from "../_shared/features.ts";
import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { issueJoinToken } from "../_shared/calls.ts";
import { log } from "../_shared/log.ts";

interface Body {
  connection_id?: string;
  medium?: string;
}

interface StartRow {
  call_id: string;
  room_name: string;
  medium: "voice" | "video";
  state: "ringing" | "connected" | "ended";
  is_initiator: boolean;
  counterparty_id: string;
  e2ee_key: string | null;
  ring_expires_at: string;
  reused: boolean;
}

serve(
  { name: "calls-start", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    // R-1: refused before any work when calls are switched off (policy data, 403 — never a 5xx).
    await requireCallsAvailable(db);
    const b = await body<Body>(req);

    const connectionId = requireUuid(b.connection_id, "connection_id");

    // REQUIRED AND VALIDATED HERE, so an unknown value is a 400 with a stable code rather
    // than a database enum error classified after the fact. Voice and video are separate
    // decisions, so there is no default: a client that forgot to say is asked, not guessed
    // at.
    if (b.medium !== "voice" && b.medium !== "video") {
      throw Errors.invalid("medium_required_voice_or_video");
    }

    let rows: StartRow[] = [];
    try {
      rows = await db.callFn("app.start_call", {
        p_actor: caller.userId,
        p_connection_id: connectionId,
        p_medium: b.medium,
      });
    } catch (err) {
      classify(err, "call.start", caller, {
        [SqlState.insufficientPrivilege]: new DomainError("call_unavailable", 403),
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
        [SqlState.invalidParameter]: new DomainError("invalid_body", 400),
        [SqlState.checkViolation]: new DomainError("invalid_body", 400),
      });
    }

    const r = rows[0];
    if (!r) throw Errors.internal();

    // The initiator joins while it rings — somebody has to be in the room for the answerer
    // to connect to. The grant re-runs every check, which is why this is a call to
    // `issueJoinToken` rather than a token minted from what `start_call` just returned.
    const join = await issueJoinToken(db, caller, r.call_id);

    log.info("call.started", {
      user_id: caller.userId,
      call_id: r.call_id,
      correlation_id: caller.correlationId,
      // The medium and the state are operational. The room, the key, the token and the end
      // reason are all denied families — see log.ts, M8-D.
      medium: r.medium,
      state: r.state,
      retry: r.reused,
    });

    return json({
      call_id: r.call_id,
      state: r.state,
      medium: r.medium,
      is_initiator: r.is_initiator,
      counterparty_id: r.counterparty_id,
      ring_expires_at: r.ring_expires_at,
      // Tells the client "your retry worked" apart from "you started two calls", and is
      // what routes a glare collision to the incoming screen.
      reused: r.reused,
      join,
    }, r.reused ? 200 : 201);
  },
);
