/**
 * support-cases — M10-D. The person's OWN help requests (M1 AC-13): list, view, open, reply.
 *
 * **NEVER GATED.** Not on age eligibility, interactivity or any entitlement: an account that is
 * inert, restricted or awaiting an age decision still reaches a human (`account.support` is a
 * protected capability; CR-047 row 14). Every check that matters is in the database function.
 *
 * **Only the person's own cases**, by construction: the caller's id comes from the verified
 * session and is the only actor the functions accept. Someone else's case and a case that does
 * not exist are the same 404. The person never sees an internal note or an operator's name.
 *
 * **NEVER LOGGED:** the body or the category — only that the request
 * completed (rule 50). Support is not an emergency channel; the screen says so first.
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import { requirePost, SqlState, sqlState } from "../_shared/game.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const CATEGORIES = new Set(["account_access", "data_rights", "technical", "safety", "other"]);

interface Body {
  action?: string;
  case_id?: string;
  category?: string;
  body?: string;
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

serve(
  { name: "support-cases", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await req.json().catch(() => ({})) as Body;
    try {
      switch (b.action ?? "list") {
        case "list": {
          const rows = await db.callFn("app.support_my_cases", { p_actor: caller.userId });
          return json({ cases: rows });
        }
        case "view": {
          const rows = await db.callFn<{
            from_support: boolean;
            body: string;
            created_at: string;
            status: string;
            category: string;
          }>("app.support_my_case", { p_actor: caller.userId, p_case: caseId(b) });
          return json({
            status: rows[0]?.status ?? null,
            category: rows[0]?.category ?? null,
            messages: rows.map((r) => ({
              from_support: r.from_support,
              body: r.body,
              at: r.created_at,
            })),
          });
        }
        case "open": {
          if (typeof b.category !== "string" || !CATEGORIES.has(b.category)) {
            throw new DomainError("category_required", 400);
          }
          const rows = await db.callFn<{ support_open_case: string }>("app.support_open_case", {
            p_actor: caller.userId,
            p_category: b.category,
            p_body: text(b),
          });
          return json({ case_id: rows[0]?.support_open_case ?? null }, 201);
        }
        case "reply": {
          await db.callFn("app.support_user_reply", {
            p_actor: caller.userId,
            p_case: caseId(b),
            p_body: text(b),
          });
          return json({ ok: true });
        }
        default:
          throw new DomainError("unknown_action", 400);
      }
    } catch (err) {
      if (err instanceof DomainError) throw err;
      const state = sqlState(err);
      const message = (err as { message?: string })?.message ?? "";
      if (state === SqlState.noData || state === SqlState.noDataStandard) {
        throw new DomainError("not_found", 404);
      }
      for (
        const code of [
          "too_many_open_cases",
          "too_many_new_cases",
          "body_invalid",
          "category_required",
        ]
      ) {
        if (message.includes(code)) throw new DomainError(code, 422);
      }
      throw err;
    }
  },
);
