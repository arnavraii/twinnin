/**
 * profile-details-set — CR-079: REPLACE the caller's own About You details.
 *
 * The whole set travels as ONE JSON text and is validated in one place, `app.set_profile_details` (unknown fields or
 * values, an orphan self-description and a shown "prefer not to say" are refused there and change nothing). A value
 * reaches anyone else ONLY through `app.public_profile_details`, ONLY when its own flag is on.
 *
 * The values are never logged (rule 50): orientation, religion, ethnicity and relationship style are sensitive, and
 * platform logs are stored outside Canada. Only that a save happened.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "profile-details-set", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const body = (await req.json().catch(() => ({}))) as { details?: unknown };
    const d = body.details;
    if (d === null || typeof d !== "object" || Array.isArray(d)) throw Errors.invalid("details_invalid");
    const text = JSON.stringify(d);
    if (text.length > 4000) throw Errors.invalid("details_invalid");

    try {
      // `$2::text::jsonb`: one JSON text parsed by PostgreSQL (a bare `$2::jsonb` double-encodes; see prompts-set).
      await db.query(`select app.set_profile_details($1::uuid, $2::text::jsonb)`, [caller.userId, text]);
    } catch (err) {
      const code = (err as { code?: string })?.code;
      // 23514 check violation, 22P02 / 22003 a malformed value: all one refusal, nothing changed.
      if (code === "23514" || code === "22P02" || code === "22003" || code === "22023") {
        throw new DomainError("details_invalid", 400);
      }
      throw err;
    }

    log.info("profile.details_set", { user_id: caller.userId, correlation_id: caller.correlationId });
    return json({ saved: true });
  },
);
