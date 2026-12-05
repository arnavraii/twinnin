/**
 * admin-analytics — M10-C. The internal admin tool's door to product analytics and experiment
 * flags. Same operator wrapper as `admin-moderation`: verified token → active operator → action.
 *
 * Actions: `dashboard` (segment totals over a closed range; small cells come back SUPPRESSED,
 * with no value), `flags`, `flag_create`, `flag_start`, `flag_stop` (each needs a reason and is
 * audited) and `flag_population` (people per variant, suppressed like the dashboard).
 *
 * **Every permission is checked in the database function, on every call**: `analytics.read`,
 * `flags.read`, `flags.manage` (0078). This file only shapes requests and maps refusals. No
 * personal data passes through it — the dashboard is counts, and a flag is policy.
 *
 * **NEVER LOGGED:** reasons, descriptions, flag contents. The wrapper logs the operator id and
 * the outcome of the request (rule 50).
 */

import { DomainError } from "../_shared/domain.ts";
import { SqlState, sqlState } from "../_shared/game.ts";
import { operatorJson, serveOperator } from "../_shared/operator.ts";

const DAY = /^\d{4}-\d{2}-\d{2}$/;
const FLAG_KEY = /^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$/;
const VARIANT = /^[a-z][a-z0-9_]{0,31}$/;
const JURISDICTION = /^[A-Z]{2}-[A-Z0-9]{2,3}$/;

interface Body {
  action?: string;
  from?: string;
  to?: string;
  key?: string;
  version?: number;
  description?: string;
  variants?: unknown;
  weights?: unknown;
  jurisdictions?: unknown;
  reason?: string;
}

// A Postgres bigint arrives as a string; counts here are far below 2^53, so they go out as
// JSON numbers. A SUPPRESSED cell stays null — never zero, never an estimate.
function count(v: unknown): number | null {
  return v === null || v === undefined ? null : Number(v);
}

// A Postgres `date` arrives from the driver as a midnight timestamp; a week cell is a DATE.
function isoDate(v: unknown): string {
  return (v instanceof Date ? v.toISOString() : String(v)).slice(0, 10);
}

function day(v: unknown): string {
  if (typeof v !== "string" || !DAY.test(v)) throw new DomainError("range_invalid", 400);
  return v;
}

function flagKey(b: Body): string {
  if (typeof b.key !== "string" || !FLAG_KEY.test(b.key)) {
    throw new DomainError("invalid_flag_key", 400);
  }
  return b.key;
}

function version(b: Body): number {
  if (!Number.isInteger(b.version) || (b.version as number) < 1) {
    throw new DomainError("invalid_version", 400);
  }
  return b.version as number;
}

function reason(b: Body): string {
  if (typeof b.reason !== "string" || b.reason.trim() === "" || b.reason.length > 300) {
    throw new DomainError("reason_required", 400);
  }
  return b.reason;
}

function stringList(v: unknown, re: RegExp, code: string): string[] {
  if (!Array.isArray(v) || v.some((x) => typeof x !== "string" || !re.test(x))) {
    throw new DomainError(code, 400);
  }
  return v as string[];
}

serveOperator({ name: "admin-analytics" }, async (req, op, db) => {
  if (req.method !== "POST") throw new DomainError("method_not_allowed", 405);
  const b = await req.json().catch(() => ({})) as Body;

  try {
    switch (b.action) {
      case "dashboard": {
        const rows = await db.callFn("app.analytics_dashboard", {
          p_operator: op.operatorId,
          p_from: day(b.from),
          p_to: day(b.to),
        });
        return operatorJson(req, {
          rows: rows.map((r) => ({
            ...r,
            week_start: isoDate(r.week_start),
            value: count(r.value),
          })),
        });
      }

      case "flags": {
        const rows = await db.callFn("app.flags_list", { p_operator: op.operatorId });
        return operatorJson(req, { flags: rows });
      }

      case "flag_population": {
        const rows = await db.callFn("app.flag_population", {
          p_operator: op.operatorId,
          p_key: flagKey(b),
          p_version: version(b),
        });
        return operatorJson(req, {
          population: rows.map((r) => ({ ...r, people: count(r.people) })),
        });
      }

      case "flag_create": {
        const variants = stringList(b.variants, VARIANT, "flag_shape_invalid");
        if (!Array.isArray(b.weights) || b.weights.some((w) => !Number.isInteger(w))) {
          throw new DomainError("flag_shape_invalid", 400);
        }
        const jurisdictions = b.jurisdictions == null
          ? null
          : stringList(b.jurisdictions, JURISDICTION, "flag_jurisdiction_unknown");
        if (
          typeof b.description !== "string" || b.description.trim() === "" ||
          b.description.length > 300
        ) {
          throw new DomainError("description_required", 400);
        }
        const rows = await db.callFn<{ flag_create: number }>("app.flag_create", {
          p_operator: op.operatorId,
          p_key: flagKey(b),
          p_description: b.description,
          p_variants: variants,
          p_weights: b.weights,
          p_jurisdictions: jurisdictions,
          p_reason: reason(b),
        });
        return operatorJson(req, { version: rows[0]?.flag_create ?? null }, 201);
      }

      case "flag_start":
      case "flag_stop": {
        await db.callFn("app.flag_set_state", {
          p_operator: op.operatorId,
          p_key: flagKey(b),
          p_version: version(b),
          p_state: b.action === "flag_start" ? "running" : "stopped",
          p_reason: reason(b),
        });
        return operatorJson(req, { ok: true });
      }

      default:
        throw new DomainError("unknown_action", 400);
    }
  } catch (err) {
    if (err instanceof DomainError) throw err;
    const state = sqlState(err);
    const message = (err as { message?: string })?.message ?? "";
    // The protected-area refusal is a 422 with its own name, checked BEFORE the generic
    // privilege mapping: an operator who may manage flags still may not flag `safety.*`.
    if (message.includes("flag_protected")) throw new DomainError("flag_protected", 422);
    if (state === SqlState.insufficientPrivilege) throw new DomainError("operator_forbidden", 403);
    if (state === SqlState.noData || state === SqlState.noDataStandard) {
      throw new DomainError("not_found", 404);
    }
    for (
      const code of [
        "range_invalid",
        "reason_required",
        "flag_shape_invalid",
        "flag_live_version_exists",
        "flag_transition",
        "flag_jurisdiction_unknown",
      ]
    ) {
      if (message.includes(code)) throw new DomainError(code, 422);
    }
    throw err;
  }
});
