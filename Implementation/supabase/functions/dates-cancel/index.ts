/**
 * dates-cancel — M9-A. Cancels a date plan.
 *
 * **Either participant may cancel, including a confirmed plan.** A date one person no
 * longer wants to attend is not a date, and requiring mutual agreement to cancel would make
 * leaving harder than arriving — the wrong direction for a product where somebody may be
 * cancelling because they no longer feel comfortable.
 *
 * **No reason is collected.** A cancellation reason would be free text about another
 * person, stored and eventually read by someone. The product does not need it, and a person
 * cancelling a date they are uneasy about should not be asked to explain themselves to the
 * app. Safety has its own surfaces — block and report, never paywalled — and they are
 * reachable from the same connection.
 *
 * **Idempotent.** Cancelling a cancelled plan is the state the caller asked for.
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  plan_id?: string;
}

serve(
  { name: "dates-cancel", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const planId = requireUuid(b.plan_id, "plan_id");

    try {
      await db.callFn("app.cancel_date_plan", {
        p_actor: caller.userId,
        p_plan_id: planId,
      });
    } catch (err) {
      classify(err, "dates.cancel", caller, {
        [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
      });
    }

    log.info("dates.cancelled", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
    });

    return json({ cancelled: true });
  },
);
