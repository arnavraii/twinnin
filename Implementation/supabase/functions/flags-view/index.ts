/**
 * flags-view — M10-C. The person's OWN running experiment flags: key, variant, version.
 *
 * **Assigned server-side, stored nowhere** (0078): the variant is a deterministic hash of the
 * flag version's salt and the caller's id, so there is no assignment row to read or leak. The
 * client receives only its own variants — never the weights, the scope, the reason or anyone
 * else's — and **a flag never decides a protected outcome** (tests/ci/flags_never_decide.sh):
 * eligibility, safety, consent and entitlement are server policy, not a variant.
 *
 * **Not gated on age eligibility**: an account that is not interactive is never in an
 * experiment — it receives the control for every flag, and the call still answers.
 *
 * Today the catalogue is empty, so this returns `[]`; no experiment is invented (M10 scope).
 */

import { type Caller, type Db, json, serve } from "../_shared/domain.ts";
import { classify, requirePost } from "../_shared/game.ts";

serve(
  { name: "flags-view", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    try {
      const rows = await db.callFn<{ flag_key: string; variant: string; version: number }>(
        "app.my_flags",
        { p_actor: caller.userId },
      );
      return json({
        flags: rows.map((r) => ({ key: r.flag_key, variant: r.variant, version: r.version })),
      });
    } catch (err) {
      classify(err, "flags.view", caller, {});
    }
  },
);
