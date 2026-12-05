/**
 * profile-prompts-set — replaces the caller's profile prompt answers (0-3) (owner, 2026-12-04; 0126).
 *
 * The limits — at most three, each question once and from the ACTIVE catalogue, each answer 1-150 characters — are
 * enforced in `app.set_profile_prompts`, not only in the editor (rule 6). **Answers are never logged** (rule 50): only
 * the count is reported.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "profile-prompts-set", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const body = (await req.json().catch(() => ({}))) as { answers?: unknown; revision?: unknown };
    if (body.revision !== undefined && (typeof body.revision !== "string" || body.revision.length > 64)) {
      throw Errors.invalid("revision_invalid");
    }
    const list = body.answers;
    if (
      !Array.isArray(list) || list.length > 3 ||
      !list.every((a) =>
        a !== null && typeof a === "object" &&
        typeof (a as Record<string, unknown>).question === "string" &&
        typeof (a as Record<string, unknown>).answer === "string" &&
        ((a as Record<string, unknown>).answer as string).length <= 600
      )
    ) {
      throw Errors.invalid("answers_invalid");
    }

    let count: number;
    try {
      // An explicit jsonb cast: the domain function validates the whole set in one place.
      // With the revision the editor loaded, a stale save is refused (0127); without one, the whole set is replaced.
      const rows = await db.query<{ n: number }>(
        // `$2::text::jsonb`: the answers travel as ONE JSON text and are parsed by PostgreSQL. A bare `$2::jsonb`
        // let the driver encode the already-encoded string a second time, so every valid save arrived as a JSON
        // STRING and was refused (found by profile_prompts_e2e.py, 2026-12-04).
        `select app.set_profile_prompts_checked($1::uuid, $2::text::jsonb, $3::text) as n`,
        [caller.userId, JSON.stringify(list), (body.revision as string | undefined) ?? null],
      );
      count = rows[0]?.n ?? 0;
    } catch (err) {
      const code = (err as { code?: string })?.code;
      if (code === "22023") throw new DomainError("answers_invalid", 400);
      if (code === "55000") throw new DomainError("stale_edit", 409);
      throw err;
    }

    log.info("profile.prompts_set", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      count,
    });

    return json({ count });
  },
);
