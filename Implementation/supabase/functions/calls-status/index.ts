/**
 * calls-status — M8-D. The authoritative state of one call.
 *
 * **The client never decides a call is connected, missed or over** (rule 6). It polls this.
 * A renderer that inferred "connected" from its own media state would show a connection
 * while the server still called it ringing, and — the case that actually matters — would
 * keep showing a call after a block took it down.
 *
 * This is also the path that carries a block to the other participant's screen. 0054 ends a
 * live call inside `app.block_user`'s transaction; both clients learn about it here, within
 * one poll interval, rather than whenever a provider token happened to expire.
 *
 * **Both participants see byte-identical output** for a call a block ended: the same state,
 * the same reason, no actor. Asserted in suite 290 §F, because a single differing field
 * would be the side channel that tells a blocked user which of them acted.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";

interface Body {
  call_id?: string;
}

interface StatusRow {
  call_id: string;
  connection_id: string;
  conversation_id: string;
  state: "ringing" | "connected" | "ended";
  medium: "voice" | "video";
  end_reason: string | null;
  is_initiator: boolean;
  counterparty_id: string;
  counterparty_name: string | null;
  created_at: string;
  connected_at: string | null;
  ended_at: string | null;
  ring_expires_at: string;
}

serve(
  { name: "calls-status", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const callId = requireUuid(b.call_id, "call_id");

    let rows: StatusRow[] = [];
    try {
      rows = await db.callFn("app.call_status", {
        p_actor: caller.userId,
        p_call_id: callId,
      });
    } catch (err) {
      classify(err, "call.status", caller, {
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
      });
    }

    const r = rows[0];
    if (!r) throw Errors.notFound();

    // Deliberately quiet. This is a poll: logging every tick at info would bury the lines
    // that matter and would record a minute-by-minute trace of a private conversation's
    // duration in a store outside Canada. The transitions are logged where they happen —
    // started, accepted, ended.

    return json({
      call_id: r.call_id,
      connection_id: r.connection_id,
      conversation_id: r.conversation_id,
      state: r.state,
      medium: r.medium,
      // Returned to the participant, who is entitled to know their own call was declined
      // or missed — and `unavailable` is already the collapsed value wherever naming it
      // would disclose a block (0053). It is never LOGGED, which is a different question
      // (log.ts, M8-D family 2).
      end_reason: r.end_reason,
      is_initiator: r.is_initiator,
      counterparty_id: r.counterparty_id,
      counterparty_name: r.counterparty_name,
      created_at: r.created_at,
      connected_at: r.connected_at,
      ended_at: r.ended_at,
      ring_expires_at: r.ring_expires_at,
    });
  },
);
