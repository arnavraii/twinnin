/**
 * restriction-status — M11-A (CR-047). The restricted person's OWN notice (M1 SF-09) and appeal.
 *
 * Actions: `status` → kind, category, start, end and appeal state — or `{restriction: null}`;
 * `appeal` → opens an in-app appeal (a support case reviewed by a safety lead who did not apply
 * the restriction).
 *
 * **PROTECTED (row 12):** never refused by a restriction (`restriction.ts`) and not gated on age
 * eligibility — the notice and the appeal must always be reachable.
 *
 * **NEVER RETURNED:** the internal rationale, the operator, the report, the reporter or how many
 * reports there were — `app.my_restriction` has no column for any of them. **NEVER LOGGED:** the
 * appeal text (rule 50).
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import { requirePost } from "../_shared/game.ts";

interface Body {
  action?: string;
  body?: string;
}

serve(
  { name: "restriction-status", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await req.json().catch(() => ({})) as Body;
    switch (b.action ?? "status") {
      case "status": {
        const rows = await db.callFn<{
          kind: string;
          category: string;
          effective_from: string;
          expires_at: string | null;
          appeal: string;
        }>("app.my_restriction", { p_actor: caller.userId });
        return json({ restriction: rows[0] ?? null });
      }
      case "appeal": {
        if (typeof b.body !== "string" || b.body.trim() === "" || b.body.length > 4000) {
          throw new DomainError("body_invalid", 400);
        }
        try {
          const rows = await db.callFn<{ restriction_appeal: string }>("app.restriction_appeal", {
            p_actor: caller.userId,
            p_body: b.body,
          });
          return json({ case_id: rows[0]?.restriction_appeal ?? null }, 201);
        } catch (err) {
          const message = (err as { message?: string })?.message ?? "";
          for (const code of ["not_restricted", "appeal_open", "body_invalid"]) {
            if (message.includes(code)) throw new DomainError(code, 422);
          }
          throw err;
        }
      }
      default:
        throw new DomainError("unknown_action", 400);
    }
  },
);
