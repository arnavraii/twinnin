/**
 * conversations-archive — the route to a blocked pair's history.
 *
 * The product owner's decision, 2026-11-14: *"A blocker may continue to access historical
 * conversation content for safety/evidence purposes... Do not delete history merely
 * because a block occurred."* A block ends the connection, so the conversation leaves
 * `connections-list` and the client holds no id for it. This is the id.
 *
 * **A SEPARATE ENDPOINT, never a flag on the live list.** An ended relationship appearing
 * among current connections is the interaction resurrection the decision forbids, and a
 * client scanning one list should not have to check a boolean to know which relationships
 * still exist.
 *
 * **It carries no end reason**, so the archive cannot tell a block from any other ending —
 * and it serves the same rows to both participants, so which of them acted is not
 * inferable from who can see what. Reading is not interacting: sending, calling and every
 * path that could resurrect the relationship stay refused in
 * `app.conversation_send_eligibility`.
 *
 * **Nothing records that a history was read.** There is no read receipt anywhere in this
 * schema and no log line here naming a conversation's counterparty, so "did they look at
 * it" has no answer to leak.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log, logError } from "../_shared/log.ts";

serve(
  { name: "conversations-archive", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "GET" && req.method !== "POST") {
      throw Errors.invalid("method_not_allowed");
    }

    let rows: Array<{
      conversation_id: string;
      counterparty_id: string;
      display_name: string;
      origin_game_type: string | null;
      ended_at: string;
      message_count: number;
    }> = [];

    try {
      rows = await db.callFn("app.list_archived_conversations", {
        p_user: caller.userId,
      });
    } catch (err) {
      logError("conversations.archive_failed", err, {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
      });
      throw Errors.internal();
    }

    log.info("conversations.archive_listed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      count: rows.length,
    });

    return json({
      conversations: rows.map((r) => ({
        conversation_id: r.conversation_id,
        counterparty_id: r.counterparty_id,
        display_name: r.display_name,
        origin_game_type: r.origin_game_type,
        ended_at: r.ended_at,
        message_count: r.message_count,
      })),
    });
  },
);
