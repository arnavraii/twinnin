/**
 * profile-onboarding-complete — the server records that the caller finished onboarding (CR-075, 2026-12-05).
 *
 * Refused (`profile_incomplete`, 409) unless the caller has a profile, three interests and the profile minimums —
 * six public photos (approved or waiting for review) and three answered questions — as `app.complete_onboarding`
 * counts them. The client never decides it (rule 6). Idempotent: finishing twice returns the same answer.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "profile-onboarding-complete", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    try {
      await db.query(`select app.complete_onboarding($1::uuid)`, [caller.userId]);
    } catch (err) {
      if ((err as { code?: string })?.code === "23514") throw new DomainError("profile_incomplete", 409);
      throw err;
    }
    log.info("profile.onboarding_completed", { user_id: caller.userId, correlation_id: caller.correlationId });
    return json({ completed: true });
  },
);
