/**
 * calls-end — M8-D. Hang up, or decline.
 *
 * One endpoint for both, because they are the same transition and the difference is already
 * known server-side: a recipient ending a ringing call declined it, an initiator ending a
 * ringing call cancelled it, and either ending a connected call completed it.
 *
 * **The reason is derived, never supplied.** `decline` is accepted as a statement of intent
 * and `app.end_call` still derives the outcome from the state and the actor. A client that
 * could name the reason could write "declined" against a call it placed itself, or
 * "completed" against one that was never answered — a call history it did not live.
 *
 * **Idempotent, and this is the endpoint where that matters most.** "End call" is the
 * control somebody taps twice on a slow network, and the one a reconnecting client fires on
 * teardown. A second end returns the FIRST outcome rather than overwriting it.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  call_id?: string;
  decline?: boolean;
}

interface EndRow {
  call_id: string;
  state: "ringing" | "connected" | "ended";
  end_reason: string | null;
}

serve(
  { name: "calls-end", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const callId = requireUuid(b.call_id, "call_id");

    let rows: EndRow[] = [];
    try {
      rows = await db.callFn("app.end_call", {
        p_actor: caller.userId,
        p_call_id: callId,
        p_decline: b.decline === true,
      });
    } catch (err) {
      classify(err, "call.end", caller, {
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
      });
    }

    const r = rows[0];
    if (!r) throw Errors.internal();

    log.info("call.ended", {
      user_id: caller.userId,
      call_id: callId,
      correlation_id: caller.correlationId,
      state: r.state,
      // `end_reason` IS NOT LOGGED. It takes the value `unavailable`, which is the
      // collapsed reason the product shows so that a blocked user cannot learn a block
      // happened — and a log store outside Canada is a worse place to disclose it than the
      // other participant's screen (log.ts, M8-D family 2).
    });

    return json({
      call_id: r.call_id,
      state: r.state,
      end_reason: r.end_reason,
    });
  },
);
