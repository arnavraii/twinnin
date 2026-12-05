/**
 * admin-support — M10-D. The internal admin tool's door to support cases. Same operator wrapper
 * as `admin-moderation`: verified token → active operator → action.
 *
 * Actions: `queue` (triage facts, never a body), `case` (the thread — READING IS AUDITED),
 * `take`, `reply` (optionally asking the person for something back), `note` (internal),
 * `escalate` (reason required, audited), `deescalate` (safety lead, reason), `resolve`
 * (a fixed resolution), `diagnostics` (privacy-safe states and counts of the requester's own
 * account — audited with the case as purpose) and `resources` (the requester's jurisdiction's
 * safety resources, for the safety runbook). M11-A: `decide_appeal` (a safety lead who did not
 * apply the restriction upholds or lifts it, with a reason; audited).
 *
 * **There is no search.** An operator reaches a person only through a case that person opened.
 * **Every permission is checked in the database function, on every call.**
 *
 * **NEVER LOGGED:** bodies, notes, reasons, categories. The wrapper logs the operator id and the
 * outcome of the request (rule 50).
 */

import { signExport } from "../_shared/storage.ts";
import { DomainError } from "../_shared/domain.ts";
import { SqlState, sqlState } from "../_shared/game.ts";
import { operatorJson, serveOperator } from "../_shared/operator.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const RESOLUTIONS = new Set([
  "answered",
  "fixed",
  "routed_to_data_rights",
  "routed_to_safety_resources",
  "no_response",
  "duplicate",
]);

interface Body {
  action?: string;
  case_id?: string;
  body?: string;
  wait?: boolean;
  reason?: string;
  resolution?: string;
  include_resolved?: boolean;
  lift?: boolean;
  method?: string;
  evidence_ref?: string;
  verification_id?: string;
  request_id?: string;
}

function caseId(b: Body): string {
  if (typeof b.case_id !== "string" || !UUID.test(b.case_id)) {
    throw new DomainError("invalid_case_id", 400);
  }
  return b.case_id;
}

function text(b: Body): string {
  if (typeof b.body !== "string" || b.body.trim() === "" || b.body.length > 4000) {
    throw new DomainError("body_invalid", 400);
  }
  return b.body;
}

function reason(b: Body): string {
  if (typeof b.reason !== "string" || b.reason.trim() === "" || b.reason.length > 300) {
    throw new DomainError("reason_required", 400);
  }
  return b.reason;
}

serveOperator({ name: "admin-support" }, async (req, op, db) => {
  if (req.method !== "POST") throw new DomainError("method_not_allowed", 405);
  const b = await req.json().catch(() => ({})) as Body;
  const base = { p_operator: op.operatorId };

  try {
    switch (b.action) {
      case "queue":
        return operatorJson(req, {
          cases: await db.callFn("app.support_queue", {
            ...base,
            p_include_resolved: b.include_resolved === true,
          }),
        });
      case "case": {
        const rows = await db.callFn<{ support_case: unknown }>("app.support_case", {
          ...base,
          p_case: caseId(b),
        });
        return operatorJson(req, { case: rows[0]?.support_case ?? null });
      }
      case "take":
        await db.callFn("app.support_take", { ...base, p_case: caseId(b) });
        return operatorJson(req, { ok: true });
      case "reply":
      case "note":
        await db.callFn("app.support_operator_message", {
          ...base,
          p_case: caseId(b),
          p_body: text(b),
          p_internal: b.action === "note",
          p_wait: b.action === "reply" && b.wait === true,
        });
        return operatorJson(req, { ok: true }, 201);
      case "escalate":
        await db.callFn("app.support_escalate", {
          ...base,
          p_case: caseId(b),
          p_reason: reason(b),
        });
        return operatorJson(req, { ok: true });
      case "deescalate":
        await db.callFn("app.support_deescalate", {
          ...base,
          p_case: caseId(b),
          p_reason: reason(b),
        });
        return operatorJson(req, { ok: true });
      case "resolve":
        if (typeof b.resolution !== "string" || !RESOLUTIONS.has(b.resolution)) {
          throw new DomainError("resolution_required", 400);
        }
        await db.callFn("app.support_resolve", {
          ...base,
          p_case: caseId(b),
          p_resolution: b.resolution,
        });
        return operatorJson(req, { ok: true });
      case "decide_appeal":
        if (typeof b.lift !== "boolean") throw new DomainError("decision_required", 400);
        await db.callFn("app.decide_appeal", {
          ...base,
          p_case: caseId(b),
          p_lift: b.lift,
          p_reason: reason(b),
        });
        return operatorJson(req, { ok: true });
      case "diagnostics": {
        const rows = await db.callFn<{ support_diagnostics: unknown }>("app.support_diagnostics", {
          ...base,
          p_case: caseId(b),
        });
        return operatorJson(req, { diagnostics: rows[0]?.support_diagnostics ?? null });
      }
      case "resources":
        return operatorJson(req, {
          resources: await db.callFn("app.support_case_resources", { ...base, p_case: caseId(b) }),
        });
      // M11-B: the operator entry point for a verified data-rights deletion request. DISABLED by default:
      // the database refuses both actions while `operator_deletion_requests` is off, and only a role holding
      // `data_rights.request_deletion` (none, today) may use them. The subject is the case's own account —
      // there is no search. Recording a request deletes nothing.
      case "verify_identity": {
        if (
          typeof b.method !== "string" || b.method.trim() === "" || b.method.length > 200 ||
          typeof b.evidence_ref !== "string" || b.evidence_ref.trim() === "" ||
          b.evidence_ref.length > 300
        ) {
          throw new DomainError("verification_incomplete", 400);
        }
        const rows = await db.callFn<{ record_identity_verification: string }>(
          "privacy.record_identity_verification",
          { ...base, p_case: caseId(b), p_method: b.method, p_evidence_ref: b.evidence_ref },
        );
        return operatorJson(req, { verification_id: rows[0]?.record_identity_verification }, 201);
      }
      case "request_deletion": {
        if (typeof b.verification_id !== "string" || !UUID.test(b.verification_id)) {
          throw new DomainError("verification_required", 400);
        }
        const rows = await db.callFn<{ operator_request_account_deletion: string }>(
          "privacy.operator_request_account_deletion",
          { ...base, p_case: caseId(b), p_verification: b.verification_id },
        );
        return operatorJson(req, { request_id: rows[0]?.operator_request_account_deletion }, 201);
      }
      // M11-B: the operator front door of the shared export service. DISABLED by default (switches
      // `export_requests` and `export_delivery` OFF; `data_rights.request_export` held by no role). A link is
      // signed only after the database has authorized and RECORDED the one-time delivery.
      case "export_request": {
        if (typeof b.verification_id !== "string" || !UUID.test(b.verification_id)) {
          throw new DomainError("verification_required", 400);
        }
        const rows = await db.callFn<{ operator_request_data_export: string }>(
          "privacy.operator_request_data_export",
          { ...base, p_case: caseId(b), p_verification: b.verification_id },
        );
        return operatorJson(req, { request_id: rows[0]?.operator_request_data_export }, 201);
      }
      case "export_link": {
        if (typeof b.request_id !== "string" || !UUID.test(b.request_id)) {
          throw new DomainError("invalid_request_id", 400);
        }
        const rows = await db.callFn<{ object_path: string; link_ttl_seconds: number }>(
          "privacy.issue_export_link",
          { ...base, p_request: b.request_id },
        );
        const url = rows[0]
          ? await signExport(rows[0].object_path, rows[0].link_ttl_seconds)
          : null;
        if (!url) throw new DomainError("export_link_unavailable", 503);
        return operatorJson(req, { url, expires_in: rows[0].link_ttl_seconds });
      }
      default:
        throw new DomainError("unknown_action", 400);
    }
  } catch (err) {
    if (err instanceof DomainError) throw err;
    const state = sqlState(err);
    const message = (err as { message?: string })?.message ?? "";
    // The named independence refusal FIRST: it shares the privilege SQLSTATE.
    if (message.includes("appeal_not_independent")) {
      throw new DomainError("appeal_not_independent", 403);
    }
    // M11-B: a disabled entry point is its own answer, not a generic forbidden.
    if (message.includes("operator_entry_disabled")) {
      throw new DomainError("operator_entry_disabled", 403);
    }
    for (
      const code of [
        "export_requests_disabled",
        "export_delivery_disabled",
        "export_link_ttl_undefined",
      ]
    ) {
      if (message.includes(code)) throw new DomainError(code, 403);
    }
    if (message.includes("export_request_unverified")) {
      throw new DomainError("verification_required", 403);
    }
    if (message.includes("export_ownership_unverified")) {
      throw new DomainError("verification_required", 403);
    }
    for (const code of ["export_already_delivered", "export_not_ready", "export_expired"]) {
      if (message.includes(code)) throw new DomainError(code, 409);
    }
    if (message.includes("deletion_request_unverified")) {
      throw new DomainError("verification_required", 403);
    }
    if (state === SqlState.insufficientPrivilege) throw new DomainError("operator_forbidden", 403);
    if (state === SqlState.noData || state === SqlState.noDataStandard) {
      throw new DomainError("not_found", 404);
    }
    for (
      const code of [
        "support_transition",
        "resolution_required",
        "reason_required",
        "case_resolved",
        "body_invalid",
        "use_appeal_decision",
        "not_an_appeal",
        "resolution_invalid",
        "verification_incomplete",
      ]
    ) {
      if (message.includes(code)) throw new DomainError(code, 422);
    }
    throw err;
  }
});
