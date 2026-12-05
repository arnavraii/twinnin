/**
 * dates-feedback — M9-C. DT-18: "How did it go?", privately.
 *
 * One answer — would you like a second date: yes, no, not sure — open only after a confirmed
 * date has happened, final once given, and visible to NOBODY but the person who gave it. It
 * feeds the second-date-intent measure (FDD 8) and nothing else: no notification, no change
 * to the connection, no signal to the other person.
 *
 * **NEVER LOGGED.** The answer is a private decision about another person, and platform logs
 * leave Canada (rules 29, 50). The log line says that feedback was recorded, not what it was.
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  action?: "view" | "record";
  plan_id?: string;
  intent?: "again" | "not_again" | "unsure";
}

serve(
  { name: "dates-feedback", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const planId = requireUuid(b.plan_id, "plan_id");

    try {
      if ((b.action ?? "view") === "view") {
        const rows = await db.callFn<{ eligible: boolean; intent: string | null }>(
          "app.date_feedback_for",
          { p_actor: caller.userId, p_plan_id: planId },
        );
        return json({ eligible: rows[0]?.eligible === true, intent: rows[0]?.intent ?? null });
      }

      if (b.intent !== "again" && b.intent !== "not_again" && b.intent !== "unsure") {
        throw new DomainError("intent_required", 400);
      }
      const rows = await db.callFn<{ record_date_feedback: string }>("app.record_date_feedback", {
        p_actor: caller.userId,
        p_plan_id: planId,
        p_intent: b.intent,
      });
      // THAT, NEVER WHAT.
      log.info("dates.feedback_recorded", {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
        plan_id: planId,
      });
      return json({ intent: rows[0]?.record_date_feedback ?? null });
    } catch (err) {
      if (err instanceof DomainError) throw err;
      if (((err as { message?: string })?.message ?? "").includes("feedback_not_open")) {
        throw new DomainError("feedback_not_open", 422);
      }
      classify(err, "dates.feedback", caller, {
        [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
      });
    }
  },
);
