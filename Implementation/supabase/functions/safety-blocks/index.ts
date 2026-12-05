/**
 * safety-blocks — functional completion (2026-11-25). M1 SF-05 Blocked accounts.
 *
 * POST `{ action: "list" }` (or GET) lists the caller's OWN blocks: whom they blocked and when. Never who blocked them.
 * POST `{ action: "unblock", user_id }` unblocks. That removes the block row and NOTHING else: no match, connection
 * or conversation the block ended comes back (`app.unblock_user`, suite 530 B5). It is the same
 * answer whether or not a block existed, so it cannot probe for accounts.
 *
 * Never refused by a restriction (a person may always manage their own safety controls), and
 * audited in the same transaction (rule 44).
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requireUuid } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Row {
  user_id: string;
  display_name: string | null;
  blocked_at: string;
}

serve(
  { name: "safety-blocks", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "GET" && req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const b = req.method === "GET" ? {} : await body<{ action?: string; user_id?: string }>(req);
    const action = (b as { action?: string }).action ?? "list";
    if (action === "list") {
      const rows = await db.callFn<Row>("app.list_blocks", { p_actor: caller.userId });
      return json({ blocks: rows });
    }
    if (action !== "unblock") throw Errors.invalid("unknown_action");
    const subject = requireUuid((b as { user_id?: string }).user_id, "user_id");
    try {
      await db.callFn("app.unblock_user", { p_actor: caller.userId, p_subject: subject });
    } catch (err) {
      classify(err, "safety.unblock", caller, {});
    }
    log.info("safety.unblock_recorded", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
    });
    return json({ unblocked: true });
  },
);
