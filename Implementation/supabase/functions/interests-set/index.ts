/**
 * interests-set — replaces this profile's interests.
 *
 * The 3-10 bound (M1 §3) and membership of the approved taxonomy are enforced in
 * `app.set_profile_interests`, not here and not in the picker: a limit enforced
 * only in the UI is not enforced (rule 6).
 *
 * **The chosen tags are not logged.** An interest list is a dating-preference
 * payload, which rule 50 denies by name — only the count is reported.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { log } from "../_shared/log.ts";

interface Body {
  tags?: string[];
}

serve(
  { name: "interests-set", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const body = (await req.json().catch(() => ({}))) as Body;
    if (
      !Array.isArray(body.tags) ||
      body.tags.some((t) => typeof t !== "string" || t.length > 48)
    ) {
      throw Errors.invalid("tags_invalid");
    }

    let count: number;
    try {
      const rows = await db.callFn<{ set_profile_interests: number }>(
        "app.set_profile_interests",
        { p_user_id: caller.userId, p_tags: body.tags },
      );
      count = rows[0]?.set_profile_interests ?? 0;
    } catch (err) {
      const state = (err as { code?: string })?.code;
      // 23514 the bound, 23503 a tag outside the taxonomy. Both are the client
      // sending something the product does not allow, not a server fault.
      if (state === "23514") throw new DomainError("interest_count", 400);
      if (state === "23503") throw new DomainError("unknown_interest", 400);
      throw err;
    }

    log.info("profile.interests_set", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      count,
    });

    return json({ count });
  },
);
