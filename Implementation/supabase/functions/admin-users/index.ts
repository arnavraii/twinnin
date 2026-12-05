/**
 * admin-users — CR-062 (approved by the product owner 2026-11-27). The admin portal's user directory.
 * Same operator wrapper as `admin-support`: verified token → active operator → action.
 *
 * Actions:
 *   * `search`        exact email, phone or user id, or a display-name prefix; at most 50 results. AUDITED.
 *   * `list`          EVERY account, 50 a page, sorted by created date or login, ascending or descending,
 *                     with the total. AUDITED per page; a reason is optional (0121).
 *   * `record`        one account: login identifier, account state, an age BAND, profile, photos' states,
 *                     restrictions, counts, support cases. AUDITED.
 *   * `correct`       display name / bio (clear or trim only) / locale. AUDITED, same transaction.
 *   * `reject_photo`  take a photo down. AUDITED.
 *   * `require_age_check`  remove age eligibility (to additional_required). There is NO way to grant it here.
 *   * `delete_test_account`  DEV ONLY, and only for a SYNTHETIC account (.invalid email / 555-01xx phone).
 *
 * Every action needs a reason. Every permission (`users.*`, held by `owner` only) is checked in the database
 * function, on every call. A REAL person's account is deleted only through the audited data-rights path
 * (the M11-B request, plan and execute steps), which stays OFF until retention is decided (C16).
 *
 * **NEVER LOGGED:** queries, names, emails, phones, bios, reasons (rule 50). The wrapper logs the operator id and
 * the outcome only.
 */

import { DomainError } from "../_shared/domain.ts";
import { SqlState, sqlState } from "../_shared/game.ts";
import { operatorJson, serveOperator } from "../_shared/operator.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
/** The DEV project. The test-account delete is refused on any other project (a beta or production one). */
const DEV_PROJECT_REF = "xzscnstibtjcdgsygqlt";

interface Body {
  action?: string;
  query?: string;
  offset?: number;
  sort?: string;
  dir?: string;
  user_id?: string;
  photo_id?: string;
  field?: string;
  value?: string;
  reason?: string;
}

function id(v: unknown, code: string): string {
  if (typeof v !== "string" || !UUID.test(v)) throw new DomainError(code, 400);
  return v;
}

function reason(b: Body): string {
  if (typeof b.reason !== "string" || b.reason.trim() === "" || b.reason.length > 300) {
    throw new DomainError("reason_required", 400);
  }
  return b.reason;
}

function isDevProject(): boolean {
  const url = Deno.env.get("SUPABASE_URL") ?? "";
  return url.startsWith(`https://${DEV_PROJECT_REF}.`);
}

serveOperator({ name: "admin-users" }, async (req, op, db) => {
  if (req.method !== "POST") throw new DomainError("method_not_allowed", 405);
  const b = await req.json().catch(() => ({})) as Body;
  const base = { p_operator: op.operatorId };

  try {
    switch (b.action) {
      case "search": {
        if (typeof b.query !== "string" || b.query.trim().length < 2 || b.query.length > 200) {
          throw new DomainError("query_invalid", 400);
        }
        const rows = await db.callFn("app.users_search", {
          ...base,
          p_query: b.query,
          p_reason: reason(b),
        }) as Array<{ users_search: unknown }>;
        return operatorJson(req, { users: rows[0]?.users_search ?? [] });
      }
      case "list": {
        // 0121: the reason is OPTIONAL for the list (owner decision); every page is still audited.
        const offset = Number.isInteger(b.offset) && (b.offset as number) >= 0
          ? b.offset as number
          : 0;
        const sort = b.sort === "login" ? "login" : "created";
        const dir = b.dir === "asc" ? "asc" : "desc";
        if (typeof b.reason === "string" && b.reason.length > 300) {
          throw new DomainError("reason_required", 400);
        }
        const rows = await db.callFn("app.users_list", {
          ...base,
          p_reason: typeof b.reason === "string" ? b.reason : null,
          p_offset: offset,
          p_sort: sort,
          p_dir: dir,
        }) as Array<{ users_list: unknown }>;
        return operatorJson(
          req,
          rows[0]?.users_list ?? { users: [], total: 0, offset, page_size: 50 },
        );
      }
      case "record": {
        const rows = await db.callFn("app.user_record", {
          ...base,
          p_user: id(b.user_id, "invalid_user_id"),
          p_reason: reason(b),
        }) as Array<{ user_record: Record<string, unknown> }>;
        const record = rows[0]?.user_record ?? null;
        return operatorJson(req, { user: record, dev_test_delete_available: isDevProject() });
      }
      case "correct":
        if (typeof b.field !== "string" || typeof b.value !== "string" || b.value.length > 1000) {
          throw new DomainError("value_invalid", 400);
        }
        await db.callFn("app.user_correct", {
          ...base,
          p_user: id(b.user_id, "invalid_user_id"),
          p_field: b.field,
          p_value: b.value,
          p_reason: reason(b),
        });
        return operatorJson(req, { corrected: true });
      case "reject_photo":
        await db.callFn("app.user_reject_photo", {
          ...base,
          p_photo: id(b.photo_id, "invalid_photo_id"),
          p_reason: reason(b),
        });
        return operatorJson(req, { rejected: true });
      case "require_age_check":
        await db.callFn("app.user_require_age_check", {
          ...base,
          p_user: id(b.user_id, "invalid_user_id"),
          p_reason: reason(b),
        });
        return operatorJson(req, { age_eligibility_state: "additional_required" });
      case "delete_test_account":
        if (!isDevProject()) throw new DomainError("dev_only", 403);
        await db.callFn("app.delete_test_account", {
          ...base,
          p_user: id(b.user_id, "invalid_user_id"),
          p_reason: reason(b),
        });
        return operatorJson(req, { deleted: true });
      default:
        throw new DomainError("unknown_action", 400);
    }
  } catch (err) {
    if (err instanceof DomainError) throw err;
    const state = sqlState(err);
    const message = String((err as { message?: string })?.message ?? "");
    if (message.includes("not_a_test_account")) throw new DomainError("not_a_test_account", 403);
    if (state === SqlState.insufficientPrivilege) throw new DomainError("operator_forbidden", 403);
    if (state === SqlState.noData || state === SqlState.noDataStandard) {
      throw new DomainError("not_found", 404);
    }
    for (
      const code of [
        "reason_required",
        "query_invalid",
        "value_invalid",
        "bio_may_only_be_cleared_or_trimmed",
        "field_not_correctable",
      ]
    ) {
      if (message.includes(code)) throw new DomainError(code, 422);
    }
    // An age-eligibility edge the state machine does not permit (e.g. already additional_required).
    if (message.toLowerCase().includes("transition")) {
      throw new DomainError("transition_not_permitted", 422);
    }
    throw err;
  }
});
