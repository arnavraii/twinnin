/**
 * safety-report — M8-A. Report a user, and optionally block them in the same step.
 *
 * **Never paywalled.** As with `safety-block`: no entitlement lookup here or in
 * `app.report_user`.
 *
 * **The narrative never reaches a log.** Rule 50 names report narratives explicitly, and
 * the reason is not hygiene: platform logs are stored outside Canada, so a logged
 * narrative is an international transfer of someone's account of an incident. It is
 * written once, to `app.user_reports`, and this file never puts it in a log call — not
 * even its length, which for a short report is close to its content.
 *
 * **Reporting and blocking are separate decisions offered together**, because a person
 * who needs one usually wants the other. A report is never silently a block.
 *
 * The reason is a stable key from `app.report_reason`, never a rendered string: a
 * translation change must not alter what was reported (the discipline of rule 35).
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

const REASONS = new Set([
  "harassment",
  "inappropriate_content",
  "fake_or_impersonation",
  "underage",
  "spam_or_scam",
  "off_platform_pressure",
  "safety_concern",
  "other",
]);

const NARRATIVE_MAX = 2000;

interface Body {
  user_id?: string;
  reason?: string;
  narrative?: string;
  conversation_id?: string;
  session_id?: string;
  also_block?: boolean;
}

serve(
  { name: "safety-report", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const subjectId = requireUuid(b.user_id, "user_id");

    if (subjectId === caller.userId) throw Errors.invalid("cannot_report_self");
    if (typeof b.reason !== "string" || !REASONS.has(b.reason)) {
      throw Errors.invalid("reason_required");
    }

    const narrative = typeof b.narrative === "string" ? b.narrative : null;
    if (narrative !== null && narrative.length > NARRATIVE_MAX) {
      // Refused rather than truncated: silently cutting someone's account of an incident
      // in half is worse than asking them to shorten it.
      throw Errors.invalid("narrative_too_long");
    }

    let rows: Array<{ report_id: string; blocked: boolean }> = [];

    try {
      rows = await db.callFn("app.report_user", {
        p_actor: caller.userId,
        p_subject: subjectId,
        p_reason: b.reason,
        p_narrative: narrative,
        p_conversation_id: b.conversation_id == null
          ? null
          : requireUuid(b.conversation_id, "conversation_id"),
        p_session_id: b.session_id == null ? null : requireUuid(b.session_id, "session_id"),
        p_also_block: b.also_block === true,
      });
    } catch (err) {
      // CR-051 (F3). No interaction with this person — and an id that does not exist, which can
      // have none — is ONE refusal. The former 404 for an unknown id told any account whether
      // an id existed; nothing here may distinguish the two again.
      classify(err, "safety.report", caller, {
        [SqlState.insufficientPrivilege]: new DomainError("report_context_required", 403),
        [SqlState.checkViolation]: new DomainError("cannot_report_self", 400),
      });
    }

    // NO NARRATIVE, NO SUBJECT, NO REASON. That a report was filed is operationally
    // useful — a spike matters to whoever runs triage. What it said, who it was about and
    // what it was for belong in the database, inside the primary region.
    log.info("safety.report_recorded", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      report_id: rows[0]?.report_id ?? null,
    });

    return json({
      report_id: rows[0]?.report_id ?? null,
      blocked: rows[0]?.blocked ?? false,
    });
  },
);
