/**
 * profile-readiness — what this profile still needs before anyone else sees it.
 *
 * Read, never computed by the client (rule 6). It answers separate questions and
 * keeps them separate (rule 64):
 *
 *   * is there a profile, with enough interests and an APPROVED photo;
 *   * is there a location cell, so the profile can reach anybody at all;
 *   * is the account age eligible;
 *   * is it therefore discoverable.
 *
 * A client that worked this out for itself would be deciding discoverability.
 *
 * **`has_location` is a fact, never the cell** (CR-040). A client that held its
 * own cell index could compare it against a served band to narrow another user's
 * position, so the index is not served to anyone — including its owner.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";

serve(
  { name: "profile-readiness", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const rows = await db.callFn<{
      has_profile: boolean;
      interest_count: number;
      approved_media: number;
      pending_media: number;
      has_location: boolean;
      profile_complete: boolean;
      is_ready: boolean;
    }>("app.profile_readiness", { p_user_id: caller.userId });

    const r = rows[0];
    const eligible = await db.callFn<{ is_interactive: boolean }>(
      "app.is_interactive",
      { p_user_id: caller.userId },
    );

    return json({
      has_profile: r?.has_profile ?? false,
      interest_count: r?.interest_count ?? 0,
      approved_media: r?.approved_media ?? 0,
      pending_media: r?.pending_media ?? 0,
      // A cell is on file. Not the cell.
      has_location: r?.has_location ?? false,
      profile_complete: r?.profile_complete ?? false,
      // SEPARATE FACTS, reported separately. Eligibility is not completeness,
      // completeness is not reachability, and none of them implies another.
      age_eligible: eligible[0]?.is_interactive ?? false,
      discoverable: (r?.is_ready ?? false) &&
        (eligible[0]?.is_interactive ?? false),
    });
  },
);
