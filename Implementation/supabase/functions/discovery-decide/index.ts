/**
 * discovery-decide — pass, like, or invite to play.
 *
 * The one write path into `app.discovery_decisions` and `app.matches` (rule 42), and it
 * does not decide anything itself: it forwards to `app.record_discovery_decision`, which
 * is where the match rule, the audit write and the policy versioning live, in one
 * transaction (rule 44).
 *
 * **Disclosure parity is the subtle requirement here.** A decision against a subject who
 * does not exist, is not eligible, or is in a jurisdiction that does not permit
 * discovery, returns exactly what a non-match returns: `{ matched: false }`. A
 * distinguishable error would let anyone holding a user id learn whether that account
 * exists and whether it is gated — which in a dating product is a safety problem, not
 * just an information leak (TDD E2).
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { sqlState } from "../_shared/game.ts";
import { log, logError } from "../_shared/log.ts";

interface Body {
  subject_id?: string;
  decision?: string;
}

const DECISIONS = new Set(["pass", "like", "invite_to_play"]);
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

serve(
  { name: "discovery-decide", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const body = (await req.json().catch(() => ({}))) as Body;

    // Shape validation only. A malformed request is the caller's mistake and may be
    // named; a well-formed request about a subject they may not act on may not.
    if (!body.subject_id || !UUID.test(body.subject_id)) {
      throw Errors.invalid("subject_id_required_uuid");
    }
    if (!body.decision || !DECISIONS.has(body.decision)) {
      throw Errors.invalid("decision_invalid");
    }
    if (body.subject_id === caller.userId) {
      throw Errors.invalid("cannot_decide_on_self");
    }

    let rows: Array<{
      matched: boolean;
      match_id: string | null;
      effective_ceiling: string | null;
    }> = [];

    try {
      rows = await db.callFn("app.record_discovery_decision", {
        p_actor: caller.userId,
        p_subject: body.subject_id,
        p_decision: body.decision,
      });
    } catch (err) {
      // 0137: a Spark is a REQUEST and needs the caller's own six profile essentials. The refusal is about the
      // caller's OWN profile (never the subject's), so it may name itself; a pass never reaches it.
      if (sqlState(err) === "TWE01") {
        throw new DomainError("profile_essentials_incomplete", 403);
      }
      logError("discovery.decide_failed", err, {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
      });
      throw Errors.internal();
    }

    const row = rows[0];

    const matched = row?.matched === true;

    // The decision itself is not logged — which way someone swiped is a
    // dating-preference payload, and rule 50 denies those by name. Only that a decision
    // happened, and whether it produced a match, which the audit ledger already holds.
    log.info("discovery.decision_recorded", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      matched,
    });

    try {
      await db.callFn("app.record_metric", {
        p_metric: matched ? "discovery.match_created" : "discovery.decision_recorded",
        p_jurisdiction: caller.jurisdictionCode,
        p_locale: caller.locale,
        p_count: 1,
      });
    } catch {
      // A counter must never fail a decision the user already made.
    }

    // Constant shape. `matched: false` is returned for a decline, for an ineligible
    // subject, for a subject in a closed jurisdiction and for a subject that does not
    // exist — all four are indistinguishable from here, by design.
    return json({
      matched,
      match_id: matched ? row?.match_id ?? null : null,
      effective_ceiling: matched ? row?.effective_ceiling ?? null : null,
    });
  },
);
