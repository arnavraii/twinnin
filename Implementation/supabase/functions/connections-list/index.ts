/**
 * connections-list — M8-A. The connections a user actually has.
 *
 * A connection is NOT a match (CN-03, M2-Surface-Language §3.1). A match grants play; a
 * connection grants the persistent conversation, and later calls and date plans. The two
 * live on separate endpoints because they are separate capabilities, and because a client
 * that had to infer one from the other would get it wrong the first time the server
 * changed its mind about either.
 *
 * **No distance.** `matches-list` serves a band because discovery is about who is nearby.
 * A connection is a relationship with someone already known, and adding a location
 * disclosure to a surface that has no need of one is how minimization erodes (rule 43).
 *
 * The row carries the conversation id and the level CARRIED from the originating session
 * (FDD C3): chat preserves the game it came from and the intensity it was played at. It
 * is not a game surface and carries no game chrome (rule 32).
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { featureAvailable } from "../_shared/features.ts";
import { log, logError } from "../_shared/log.ts";

serve(
  { name: "connections-list", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "GET" && req.method !== "POST") {
      throw Errors.invalid("method_not_allowed");
    }

    let rows: Array<{
      connection_id: string;
      counterparty_id: string;
      display_name: string;
      conversation_id: string | null;
      carried_level: string | null;
      origin_game_type: string | null;
      connected_at: string;
    }> = [];

    try {
      rows = await db.callFn("app.list_connections", { p_user: caller.userId });
    } catch (err) {
      logError("connections.list_failed", err, {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
      });
      throw Errors.internal();
    }

    log.info("connections.listed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      count: rows.length,
    });

    // R-1. The client offers the call action only on the server's word.
    const callsAvailable = await featureAvailable(db, "calls");

    return json({
      calls_available: callsAvailable,
      connections: rows.map((r) => ({
        id: r.connection_id,
        counterparty_id: r.counterparty_id,
        display_name: r.display_name,
        conversation_id: r.conversation_id,
        // The level this conversation carries, for the quiet context line. Never a score,
        // never game material (rule 32).
        carried_level: r.carried_level,
        origin_game_type: r.origin_game_type,
        connected_at: r.connected_at,
      })),
    });
  },
);
