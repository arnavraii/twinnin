/**
 * dates-plan — M9-A. Opens a date plan on a connection, or returns the open one.
 *
 * **The eligibility boundary is the domain layer's.** `app.create_date_plan` asks
 * `app.date_plan_eligibility`, which delegates to the same gate chat and calls use: a
 * persistent, open conversation, the caller a participant, an active connection, both
 * participants interaction-eligible, and the pair not blocked (rule 16). This function has
 * no opinion about any of it and no parameter that could assert one.
 *
 * **Idempotent, because a double tap is normal.** A second call returns the plan already
 * open with `created: false`, whoever opened it — two people tapping "Plan a date" at the
 * same moment get ONE plan rather than two, which is the difference between a shared
 * surface and two people editing different documents.
 *
 * **The refusal carries no reason.** The gate collapses a blocked pair, an ineligible
 * counterparty and a closed conversation into one answer on purpose, and spelling out which
 * one applied would turn this endpoint into an oracle for whether somebody blocked you.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  conversation_id?: string;
}

interface PlanRow {
  plan_id: string;
  created: boolean;
}

serve(
  { name: "dates-plan", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const conversationId = requireUuid(b.conversation_id, "conversation_id");

    let rows: PlanRow[] = [];
    try {
      rows = await db.callFn("app.create_date_plan", {
        p_actor: caller.userId,
        p_conversation_id: conversationId,
      });
    } catch (err) {
      classify(err, "dates.plan", caller, {
        [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
        [SqlState.invalidParameter]: new DomainError("invalid_body", 400),
      });
    }

    const r = rows[0];
    if (!r) throw Errors.internal();

    log.info("dates.plan_opened", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      // An opaque id and whether this was a retry. No venue, no date, no note — a note is
      // something a person wrote to someone they like (rule 50).
      retry: !r.created,
    });

    return json({ plan_id: r.plan_id, created: r.created }, r.created ? 201 : 200);
  },
);
