/**
 * entitlements-view — M10-A. The person's OWN active entitlements: opaque keys and end dates.
 *
 * **READ-ONLY, AND NOT A DECISION.** Whether a capability is allowed is answered server-side
 * by `app.capability_allowed` wherever that capability is served (rule 6, TDD B1). This
 * endpoint exists so a client can SHOW what the server says — never so it can gate anything
 * itself. There is no write path here or anywhere else for a client.
 *
 * **NEVER the provider or its reference** (the rule-56 shape) — the projection has no column
 * for them. **Not gated on age eligibility**: a person can always see what they hold.
 *
 * Today the catalogue is empty, so this returns `[]` for everyone; that is the foundation, not
 * a gap (M10-A: no SKUs, packages or prices before their gate).
 */

import { type Caller, type Db, json, serve } from "../_shared/domain.ts";
import { classify, requirePost } from "../_shared/game.ts";

serve(
  { name: "entitlements-view", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    try {
      const rows = await db.callFn<{ entitlement_key: string; ends_at: string | null }>(
        "app.my_entitlements",
        { p_actor: caller.userId },
      );
      return json({
        entitlements: rows.map((r) => ({ key: r.entitlement_key, ends_at: r.ends_at })),
      });
    } catch (err) {
      classify(err, "entitlements.view", caller, {});
    }
  },
);
