/**
 * calls-incoming — M8-D. "Is anybody calling me?"
 *
 * **Polled, and that is a recorded limitation rather than a design preference.** There is
 * no push: C17 register entry X5 (FCM) is open, so nothing reaches a lock screen. A ring
 * has to appear within a second or two of being placed, so the client asks. This is the
 * same delivery question as CR-046 for chat, and it is carried to the same M11 decision —
 * a ringing call is in fact the strongest argument in that CR, because polling for a
 * 45-second event is the case where the interval is most visible to the person waiting.
 *
 * **Eligibility is re-read on every poll** (0053). A call placed before a block must not
 * ring after it, and the row cannot know that happened: stored is not current (rule 78).
 *
 * **The initiator is never rung by their own call.** Obvious, asserted anyway (suite 290
 * §A), because the query that returns "the live call on my connections" would do it.
 */

import { type Caller, type Db, json, serve } from "../_shared/domain.ts";
import { classify } from "../_shared/game.ts";

interface IncomingRow {
  call_id: string;
  connection_id: string;
  conversation_id: string;
  medium: "voice" | "video";
  counterparty_id: string;
  counterparty_name: string | null;
  ring_expires_at: string;
}

serve(
  { name: "calls-incoming", requiresAgeEligibility: true },
  async (_req: Request, caller: Caller, db: Db): Promise<Response> => {
    let rows: IncomingRow[] = [];
    try {
      rows = await db.callFn("app.incoming_call", { p_actor: caller.userId });
    } catch (err) {
      classify(err, "call.incoming", caller, {});
    }

    const r = rows[0];

    // NOT LOGGED, at either outcome. The overwhelmingly common answer is "nobody", and a
    // line per poll per user would be noise; the rarer answer is a record that two
    // particular people were in contact at a particular second, written to a store outside
    // Canada. `calls-start` already logs that the call exists.

    return json({
      // An explicit null rather than a 404: "nobody is calling" is the normal answer, and
      // a client that had to treat it as an error would log one every few seconds.
      call: r
        ? {
          call_id: r.call_id,
          connection_id: r.connection_id,
          conversation_id: r.conversation_id,
          medium: r.medium,
          counterparty_id: r.counterparty_id,
          counterparty_name: r.counterparty_name,
          ring_expires_at: r.ring_expires_at,
        }
        : null,
    });
  },
);
