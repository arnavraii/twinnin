/**
 * safety-resources — M9-D. M0 C10: crisis lines, support and emergency routing for where the
 * person is — and, for a confirmed date, where the date is.
 *
 * **THE SERVER DECIDES WHICH JURISDICTIONS** (rule 6): the caller's own, and the venue's of a
 * confirmed plan the caller is in. The request carries at most a plan id — never a
 * jurisdiction, never a location (rule 43).
 *
 * **NOT GATED ON AGE ELIGIBILITY.** Every other date surface is inert for an account that is
 * not eligible; a crisis line is not. A signed-in person can always reach this.
 *
 * Rows are POLICY DATA (`policy.safety_resources`, 0073), each with its version and its
 * verification status. The client renders them and keeps the last copy so emergency numbers
 * still show offline (M1 SF-06/07).
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, SqlState } from "../_shared/game.ts";

interface Body {
  plan_id?: string;
}

interface Row {
  scope: "home" | "date";
  jurisdiction_code: string;
  display_name_en: string;
  display_name_fr: string;
  resource_key: string;
  version: number;
  resource_type: string;
  name_en: string;
  name_fr: string | null;
  phone: string | null;
  sms: string | null;
  url: string | null;
  languages: string[];
  status: string;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

serve(
  { name: "safety-resources", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const planId = b.plan_id ?? null;
    if (planId !== null && !UUID.test(planId)) throw new DomainError("invalid_plan_id", 400);

    try {
      const rows = await db.callFn<Row>("app.safety_resources_for", {
        p_actor: caller.userId,
        p_plan_id: planId,
      });
      const group = (scope: "home" | "date") => {
        const of = rows.filter((r) => r.scope === scope);
        if (of.length === 0) return null;
        return {
          jurisdiction: of[0].jurisdiction_code,
          name_en: of[0].display_name_en,
          name_fr: of[0].display_name_fr,
          resources: of.map((r) => ({
            key: r.resource_key,
            version: r.version,
            type: r.resource_type,
            name_en: r.name_en,
            name_fr: r.name_fr,
            phone: r.phone,
            sms: r.sms,
            url: r.url,
            languages: r.languages,
            status: r.status,
          })),
        };
      };
      return json({ home: group("home"), date: group("date") });
    } catch (err) {
      classify(err, "safety.resources", caller, {
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
      });
    }
  },
);
