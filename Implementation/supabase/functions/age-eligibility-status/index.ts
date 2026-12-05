/**
 * age-eligibility-status — report the distinct verification concepts separately.
 *
 * CR-027 is explicit: do not use one generic `verified` badge or state for everything, and
 * do not imply that age eligibility establishes identity.
 *
 * This endpoint therefore returns named, independent fields and NEVER a single boolean
 * called `verified`. A client that wants one badge has to decide that for itself, from
 * facts that are each labelled for what they are.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "age-eligibility-status", requiresAgeEligibility: false },
  // Not async: every field is already on the caller, resolved by the shared handler.
  // Re-reading them would be a second trip for data we hold.
  (req: Request, caller: Caller, _db: Db): Promise<Response> => {
    if (req.method !== "GET" && req.method !== "POST") {
      throw Errors.invalid("method_not_allowed");
    }

    log.info("age_eligibility.status_read", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
    });

    return Promise.resolve(json({
      // Concept 1 — age eligible. The interaction gate, and nothing more.
      age_eligibility: {
        state: caller.ageEligibilityState,
        can_interact: caller.ageEligibilityState === "eligible",
        additional_verification_required: caller.ageEligibilityState === "additional_required",
      },

      // Concept 2 — account verified. Independent of the above, in both directions.
      account_verification: {
        verified: caller.accountVerified,
      },

      // Concept 3 — photo verified. NOT IMPLEMENTED IN MVP (CR-027 decision C).
      // Reported as a named, unimplemented capability rather than omitted, so a client
      // cannot mistake its absence for a false value.
      photo_verification: {
        available: false,
        reason: "not_implemented_in_mvp",
      },

      // Concept 4 — identity verified. NOT IMPLEMENTED IN MVP.
      // Explicitly separate: age eligibility does NOT establish identity.
      identity_verification: {
        available: false,
        reason: "not_implemented_in_mvp",
      },
      // Deliberately absent: any field named `verified`, any single rolled-up boolean,
      // and the platform age signal itself, which is never exposed to any client
      // (CR-027 decision D).
    }));
  },
);
