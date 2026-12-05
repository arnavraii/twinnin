/**
 * calls-token — M8-D. A fresh join token for a call already in progress.
 *
 * **This exists for the reconnect, and it is why the token can be short-lived.** A join
 * token is minted for five minutes. A call that outlasts that, or a client that loses its
 * network and comes back, needs another one — and the alternative to this endpoint is a
 * token that lives as long as the longest call anybody might have, which is a credential
 * nobody can revoke.
 *
 * **It is not a refresh.** Nothing about the old token is presented, read or trusted. The
 * path runs `app.call_join_grant` from scratch, so every check runs again:
 *
 *   * the call must still be live — an ended call is never joinable again;
 *   * the caller must still be a participant;
 *   * the pair must STILL be eligible, so a block placed mid-call stops the next reconnect
 *     (suite 290 §D asserts exactly this, in both directions).
 *
 * That last one is the whole value of the design. A block cannot reach into a media session
 * that is already established — the provider has no idea what a TWINNIN block is — so what
 * takes the call down is `app.call_status` reporting `ended` to both clients (0054 ends it
 * inside the block's transaction). This endpoint is the second lock: even if a client
 * ignored its own status poll, it could not renew.
 */

import { requireCallsAvailable } from "../_shared/features.ts";
import { type Caller, type Db, json, serve } from "../_shared/domain.ts";
import { body, requirePost, requireUuid } from "../_shared/game.ts";
import { issueJoinToken } from "../_shared/calls.ts";

interface Body {
  call_id?: string;
}

serve(
  { name: "calls-token", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    // R-1: refused before any work when calls are switched off (policy data, 403 — never a 5xx).
    await requireCallsAvailable(db);
    const b = await body<Body>(req);
    const callId = requireUuid(b.call_id, "call_id");

    // The log line for a mint is written inside mintJoinToken, once, for all three paths
    // that reach it — so a reconnect storm is visible as a count of mints rather than as
    // whatever each endpoint remembered to record.
    const join = await issueJoinToken(db, caller, callId);

    return json({ call_id: callId, join });
  },
);
