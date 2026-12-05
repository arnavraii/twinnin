/**
 * matches-list — CN-01, and the CN-03 matched-not-connected row.
 *
 * A match grants **play**, not chat, calls or date plans. `connected` is reported
 * separately and is false throughout M6, because connections are M8 and FDD B3 keeps the
 * three conversation scopes immutable. The client renders the difference (CN-03: avatar
 * at 70%, a "Play" pill in place of the preview) — the visual difference states the
 * capability difference.
 *
 * Reporting one `connected` flag per match rather than inferring it from the presence of
 * a conversation is deliberate: inferring it would make a UI capability depend on a row
 * that M8 has not created yet, and the first M8 migration would silently change what
 * this endpoint claims.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log, logError } from "../_shared/log.ts";

serve(
  { name: "matches-list", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "GET" && req.method !== "POST") {
      throw Errors.invalid("method_not_allowed");
    }

    let rows: Array<{
      match_id: string;
      counterparty_id: string;
      display_name: string;
      matched_at: string;
      distance_band: string | null;
      effective_ceiling: string;
      connected: boolean;
    }> = [];

    try {
      rows = await db.callFn("app.list_matches", { p_user: caller.userId });
    } catch (err) {
      logError("matches.list_failed", err, {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
      });
      throw Errors.internal();
    }

    log.info("matches.listed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      count: rows.length,
    });

    return json({
      matches: rows.map((r) => ({
        id: r.match_id,
        counterparty_id: r.counterparty_id,
        display_name: r.display_name,
        matched_at: r.matched_at,
        // Band key or null. Null covers both "unknown" and "they hid it" (D-M5-10), and
        // the client is not told which.
        distance_band: r.distance_band,
        effective_ceiling: r.effective_ceiling,
        // CN-03. False for every match in M6.
        connected: r.connected,
      })),
    });
  },
);
