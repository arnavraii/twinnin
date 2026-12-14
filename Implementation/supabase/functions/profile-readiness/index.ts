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
    // CR-075: the minimums (six public photos, three answers) and the person's progress, as the SERVER counts them.
    // Onboarding counts approved + waiting photos; Discover counts approved only. Counts, never content.
    const minimums = await db.callFn<{
      photos_counted: number;
      photos_approved: number;
      answers: number;
      min_public_photos: number;
      min_answers: number;
      onboarding_met: boolean;
      discover_met: boolean;
      policy_version: number;
      onboarding_completed: boolean;
    }>("app.profile_requirements_status", { p_user_id: caller.userId });
    const q = minimums[0];
    // CR-079: "Looking for", where the current policy requires it for Discover.
    const intent = (await db.callFn<{ intent_required: boolean; intent_set: boolean }>(
      "app.profile_intent_status",
      { p_user_id: caller.userId },
    ))[0];
    // 0137: the profile essentials (ten since 0139 / CR-082), fact by fact, and whether this person may send a request.
    const ess = (await db.callFn<{
      name_set: boolean;
      age_set: boolean;
      gender_set: boolean;
      interested_in_set: boolean;
      looking_for_set: boolean;
      location_set: boolean;
      height_set: boolean;
      smoking_set: boolean;
      drinking_set: boolean;
      cannabis_set: boolean;
      complete: boolean;
    }>("app.profile_essentials", { p_user_id: caller.userId }))[0];
    const maySend = (await db.callFn<{ may_send_requests: boolean }>(
      "app.may_send_requests",
      { p_user_id: caller.userId },
    ))[0];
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
      requirements: {
        photos_counted: q?.photos_counted ?? 0,
        photos_approved: q?.photos_approved ?? 0,
        answers: q?.answers ?? 0,
        // No defaults for the minimums: without the policy row the person is told nothing is met (fail closed).
        min_public_photos: q?.min_public_photos ?? null,
        min_answers: q?.min_answers ?? null,
        onboarding_met: q?.onboarding_met ?? false,
        discover_met: q?.discover_met ?? false,
        policy_version: q?.policy_version ?? null,
        // The server's record that onboarding was finished (CR-075); never a client's.
        onboarding_completed: q?.onboarding_completed ?? false,
        intent_required: intent?.intent_required ?? false,
        intent_set: intent?.intent_set ?? false,
      },
      // The person's OWN essentials; never anyone else's. Fails closed: unread is "may not send".
      essentials: {
        name: ess?.name_set ?? false,
        age: ess?.age_set ?? false,
        gender: ess?.gender_set ?? false,
        interested_in: ess?.interested_in_set ?? false,
        looking_for: ess?.looking_for_set ?? false,
        location: ess?.location_set ?? false,
        // CR-082 (0139): provided, never shown — each value's visibility stays the person's own switch.
        height: ess?.height_set ?? false,
        smoking: ess?.smoking_set ?? false,
        drinking: ess?.drinking_set ?? false,
        cannabis: ess?.cannabis_set ?? false,
        complete: ess?.complete ?? false,
        may_send_requests: maySend?.may_send_requests ?? false,
      },
      // SEPARATE FACTS, reported separately. Eligibility is not completeness,
      // completeness is not reachability, and none of them implies another.
      age_eligible: eligible[0]?.is_interactive ?? false,
      discoverable: (r?.is_ready ?? false) &&
        (eligible[0]?.is_interactive ?? false),
    });
  },
);
