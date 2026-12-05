/**
 * admin-moderation — M10-B. The internal admin tool's ONLY door to report review.
 *
 * Actions: `whoami` (the operator's role and permissions, from the server), `queue`, `report`
 * (one report in full — READING IT IS AUDITED), `review` (a fixed outcome and an optional
 * internal note) and `reopen` (safety lead, with a reason). M11-A (CR-047): `restrictions` (the
 * report subject's restrictions), `restrict` (only after a review that found a violation; the
 * kind decides the permission) and `lift` (safety lead, with a reason).
 *
 * **Every permission is checked in the database function, on every call** — this file only
 * shapes requests and maps refusals. The browser holds a short-lived operator session and
 * nothing else: no service key, no database access, no way to name another operator.
 *
 * **NEVER LOGGED:** the narrative, the internal note, the reason key, the people in a report.
 * The wrapper logs the operator id and the outcome of the request (rule 50).
 *
 * Not consumer surface: a consumer account is refused as `not_an_operator` before any action.
 */

import { DomainError } from "../_shared/domain.ts";
import { SqlState, sqlState } from "../_shared/game.ts";
import { operatorJson, serveOperator } from "../_shared/operator.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const OUTCOMES = new Set(["no_violation", "violation_noted", "escalated", "duplicate"]);
const KINDS = new Set(["temporary_restriction", "suspension", "permanent"]);
const CATEGORIES = new Set([
  "harassment",
  "inappropriate_content",
  "fake_or_impersonation",
  "spam_or_scam",
  "safety",
  "age_requirement",
  "other_policy",
]);

interface Body {
  action?: string;
  report_id?: string;
  outcome?: string;
  note?: string;
  reason?: string;
  include_reviewed?: boolean;
  restriction_id?: string;
  kind?: string;
  category?: string;
  days?: number | null;
  rationale?: string;
}

function reportId(b: Body): string {
  if (typeof b.report_id !== "string" || !UUID.test(b.report_id)) {
    throw new DomainError("invalid_report_id", 400);
  }
  return b.report_id;
}

serveOperator({ name: "admin-moderation" }, async (req, op, db) => {
  if (req.method !== "POST") throw new DomainError("method_not_allowed", 405);
  const b = await req.json().catch(() => ({})) as Body;

  try {
    switch (b.action ?? "whoami") {
      case "whoami":
        return operatorJson(req, {
          display_name: op.displayName,
          role: op.role,
          permissions: op.permissions,
        });

      case "queue": {
        const rows = await db.callFn("app.moderation_queue", {
          p_operator: op.operatorId,
          p_include_reviewed: b.include_reviewed === true,
          p_limit: 100,
        });
        return operatorJson(req, { reports: rows });
      }

      case "report": {
        const rows = await db.callFn("app.moderation_report", {
          p_operator: op.operatorId,
          p_report_id: reportId(b),
        });
        if (!rows[0]) throw new DomainError("not_found", 404);
        // CR-051 (F2): merged submissions and additional statements sit beside the report
        // (audited read, like the narrative).
        const extra = await db.callFn<
          { repeat_count: number; last_repeated_at: string | null; additions: unknown }
        >(
          "app.moderation_report_additions",
          { p_operator: op.operatorId, p_report_id: reportId(b) },
        );
        return operatorJson(req, {
          report: {
            ...rows[0],
            repeat_count: extra[0]?.repeat_count ?? 1,
            last_repeated_at: extra[0]?.last_repeated_at ?? null,
            additional_statements: extra[0]?.additions ?? [],
          },
        });
      }

      case "review": {
        if (typeof b.outcome !== "string" || !OUTCOMES.has(b.outcome)) {
          throw new DomainError("outcome_required", 400);
        }
        if (b.note !== undefined && (typeof b.note !== "string" || b.note.length > 1000)) {
          throw new DomainError("note_too_long", 400);
        }
        const rows = await db.callFn<{ review_report: string }>("app.review_report", {
          p_operator: op.operatorId,
          p_report_id: reportId(b),
          p_outcome: b.outcome,
          p_note: b.note ?? null,
        });
        return operatorJson(req, { review_id: rows[0]?.review_report ?? null }, 201);
      }

      case "reopen": {
        if (typeof b.reason !== "string" || b.reason.trim() === "" || b.reason.length > 300) {
          throw new DomainError("reason_required", 400);
        }
        await db.callFn("app.reopen_report", {
          p_operator: op.operatorId,
          p_report_id: reportId(b),
          p_reason: b.reason,
        });
        return operatorJson(req, { reopened: true });
      }

      case "restrictions": {
        const rows = await db.callFn("app.restrictions_for_report", {
          p_operator: op.operatorId,
          p_report_id: reportId(b),
        });
        return operatorJson(req, { restrictions: rows });
      }

      case "restrict": {
        if (typeof b.kind !== "string" || !KINDS.has(b.kind)) {
          throw new DomainError("kind_required", 400);
        }
        if (typeof b.category !== "string" || !CATEGORIES.has(b.category)) {
          throw new DomainError("category_required", 400);
        }
        if (
          typeof b.rationale !== "string" || b.rationale.trim() === "" || b.rationale.length > 1000
        ) {
          throw new DomainError("rationale_required", 400);
        }
        const days = b.days === undefined || b.days === null ? null : b.days;
        if (days !== null && !Number.isInteger(days)) {
          throw new DomainError("duration_invalid", 400);
        }
        const rows = await db.callFn<{ apply_restriction: string }>("app.apply_restriction", {
          p_operator: op.operatorId,
          p_report_id: reportId(b),
          p_kind: b.kind,
          p_category: b.category,
          p_days: days,
          p_rationale: b.rationale,
        });
        return operatorJson(req, { restriction_id: rows[0]?.apply_restriction ?? null }, 201);
      }

      case "lift": {
        if (typeof b.restriction_id !== "string" || !UUID.test(b.restriction_id)) {
          throw new DomainError("invalid_restriction_id", 400);
        }
        if (typeof b.reason !== "string" || b.reason.trim() === "" || b.reason.length > 300) {
          throw new DomainError("reason_required", 400);
        }
        await db.callFn("app.lift_restriction", {
          p_operator: op.operatorId,
          p_restriction_id: b.restriction_id,
          p_reason: b.reason,
        });
        return operatorJson(req, { lifted: true });
      }

      default:
        throw new DomainError("unknown_action", 400);
    }
  } catch (err) {
    if (err instanceof DomainError) throw err;
    const state = sqlState(err);
    const message = (err as { message?: string })?.message ?? "";
    // The named independence refusal FIRST: it is raised with the privilege SQLSTATE, and the
    // generic mapping below would otherwise swallow its name.
    if (message.includes("appeal_not_independent")) {
      throw new DomainError("appeal_not_independent", 403);
    }
    if (state === SqlState.insufficientPrivilege) throw new DomainError("operator_forbidden", 403);
    if (state === SqlState.noData || state === SqlState.noDataStandard) {
      throw new DomainError("not_found", 404);
    }
    for (
      const code of [
        "already_reviewed",
        "not_reviewed",
        "reason_required",
        "outcome_required",
        "review_required",
        "duration_invalid",
        "already_restricted",
        "already_lifted",
        "rationale_required",
      ]
    ) {
      if (message.includes(code)) throw new DomainError(code, 422);
    }
    throw err;
  }
});
