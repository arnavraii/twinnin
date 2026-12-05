/**
 * chat-header — M8-B. The conversation's context, and whether the composer may be used.
 *
 * The second half of that is the point. A client that decided for itself when to disable
 * the composer would be deciding eligibility (rule 6), and the way it would get it wrong
 * is the common one: eligibility was removed, or the pair was blocked, while the screen
 * was already open. `can_send` and `reason` come from the same function the send path
 * enforces with, so the composer's state and the server's refusal cannot disagree.
 *
 * The context line is the SERVER's — the originating game and the carried level (FDD C3,
 * rule 32). Chat is not a game surface, so this is one quiet line of context, never a
 * score and never game chrome.
 *
 * **A conversation that does not exist and one that is not the caller's both answer 404.**
 * The domain function returns no row for either, so "exists but not yours" is not
 * distinguishable from "does not exist" (TDD E2).
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { requireUuid } from "../_shared/game.ts";
import { log, logError } from "../_shared/log.ts";

interface HeaderRow {
  conversation_id: string;
  connection_id: string | null;
  counterparty_id: string | null;
  display_name: string | null;
  carried_level: string | null;
  origin_game_type: string | null;
  scope: string;
  closed: boolean;
  can_send: boolean;
  reason: string | null;
  /** A bigint: a string from the driver. Converted on the way out. */
  latest_seq: number | string | null;
  match_id: string | null;
}

serve(
  { name: "chat-header", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "GET" && req.method !== "POST") {
      throw Errors.invalid("method_not_allowed");
    }

    const url = new URL(req.url);
    const fromBody = req.method === "POST"
      ? ((await req.json().catch(() => ({}))) as { conversation_id?: string })
      : {};
    const conversationId = requireUuid(
      fromBody.conversation_id ?? url.searchParams.get("conversation_id"),
      "conversation_id",
    );

    let rows: HeaderRow[] = [];
    try {
      rows = await db.callFn("app.conversation_header", {
        p_actor: caller.userId,
        p_conversation_id: conversationId,
      });
    } catch (err) {
      logError("chat.header_failed", err, {
        user_id: caller.userId,
        conversation_id: conversationId,
        correlation_id: caller.correlationId,
      });
      throw Errors.internal();
    }

    if (rows.length === 0) throw Errors.notFound();
    const h = rows[0];

    // OPAQUE IDS AND A REASON CODE. No display name, no counterparty id, no message —
    // the reason vocabulary is a fixed set of six words and carries nothing about either
    // person (rule 50).
    log.info("chat.header_read", {
      user_id: caller.userId,
      conversation_id: conversationId,
      correlation_id: caller.correlationId,
      can_send: h.can_send,
      refusal_reason: h.reason,
    });

    return json({
      conversation_id: h.conversation_id,
      connection_id: h.connection_id,
      counterparty_id: h.counterparty_id,
      display_name: h.display_name,
      carried_level: h.carried_level,
      origin_game_type: h.origin_game_type,
      scope: h.scope,
      closed: h.closed,
      can_send: h.can_send,
      reason: h.reason,
      latest_seq: h.latest_seq === null || h.latest_seq === undefined ? null : Number(h.latest_seq),
      // The live match for the restrained Play again action, or null. Opaque, and
      // shared: both participants are already in this match.
      match_id: h.match_id,
    });
  },
);
