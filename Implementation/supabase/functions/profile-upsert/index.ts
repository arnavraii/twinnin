/**
 * profile-upsert — create or edit the profile a person is shown by.
 *
 * Display name, bio and gender identity. **Not** date of birth: that is age
 * eligibility's input and has its own endpoint and its own audit trail, and
 * letting a profile edit touch it would put an eligibility input behind a
 * cosmetic screen.
 *
 * `matching_category` is derived here and is **never accepted from the client**
 * — M0 10.1 makes it a hidden category that is never exposed to any user,
 * including its owner, so a client that could set it could also read its own.
 *
 * **The values are not logged.** A display name and a bio are profile content,
 * which rule 50 denies; only which fields changed is operational.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log, logError } from "../_shared/log.ts";

interface Body {
  display_name?: string;
  bio?: string;
  gender_identity?: string;
  gender_self_describe?: string;
}

/** The broad identity options settled at M0 (decision D-a). */
const IDENTITIES = new Set([
  "woman",
  "man",
  "non_binary",
  // CR-079 (owner, 2026-12-09: "keep M0's 9"): M0 10.1's genderqueer and bigender join the set.
  "genderqueer",
  "agender",
  "genderfluid",
  "bigender",
  "two_spirit",
  "self_describe",
  "prefer_not_to_say",
]);

/**
 * The hidden matching category, derived server-side.
 *
 * Deliberately coarse and deliberately not shown to anyone: it exists so that
 * `self_describe` and `prefer_not_to_say` can take part in matching at all
 * without the free-text answer becoming a filterable field. **F2 is rejected**
 * (rule 20) — trans visibility is never folded under gender identity here.
 */
function matchingCategory(identity: string): string {
  switch (identity) {
    case "woman":
      return "women";
    case "man":
      return "men";
    default:
      return "unspecified";
  }
}

serve(
  { name: "profile-upsert", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const body = (await req.json().catch(() => ({}))) as Body;

    const name = (body.display_name ?? "").trim();
    if (name.length < 1 || name.length > 40) {
      throw Errors.invalid("display_name_invalid");
    }
    const bio = body.bio === undefined ? null : body.bio.trim();
    if (bio !== null && bio.length > 500) throw Errors.invalid("bio_too_long");

    const identity = body.gender_identity ?? "";
    if (!IDENTITIES.has(identity)) throw Errors.invalid("gender_identity_invalid");

    const selfDescribe = (body.gender_self_describe ?? "").trim();
    if (identity === "self_describe" && selfDescribe.length === 0) {
      throw Errors.invalid("self_describe_required");
    }
    if (selfDescribe.length > 60) throw Errors.invalid("self_describe_too_long");

    try {
      await db.query(
        `insert into app.profiles
           (user_id, display_name, birth_date, bio, gender_identity,
            gender_self_describe, matching_category)
         values ($1, $2,
                 -- A NEW profile needs a birth_date and the column is not
                 -- nullable. The real one is the date the person claimed at the
                 -- eligibility step, which the engine now persists on the
                 -- account row (CR-042, migration 0040). No backtick appears in
                 -- this comment because the whole statement is a template
                 -- literal, and one here ends it.
                 --
                 -- THE PLACEHOLDER IS LAST AND IS A FALLBACK OF LAST RESORT.
                 -- It used to be the only value a new profile ever got, which
                 -- made every new account 125 years old and therefore outside
                 -- every permitted age range in app.discovery_feed -- hidden
                 -- from every feed, with nothing reporting it. Age is still
                 -- decided by the eligibility state and never by this column
                 -- (rule 63); what this column drives is the age DISPLAYED and
                 -- the range filter, which is why a wrong value is not
                 -- cosmetic.

                 coalesce((select birth_date from app.profiles where user_id = $1),
                          (select declared_birth_date from app.users where id = $1),
                          date '1900-01-01'),
                 $3, $4, $5, $6)
         on conflict (user_id) do update
           set display_name         = excluded.display_name,
               bio                  = excluded.bio,
               gender_identity      = excluded.gender_identity,
               gender_self_describe = excluded.gender_self_describe,
               matching_category    = excluded.matching_category,
               updated_at           = now()`,
        [
          caller.userId,
          name,
          bio,
          identity,
          identity === "self_describe" ? selfDescribe : null,
          matchingCategory(identity),
        ],
      );
    } catch (err) {
      // M0 10.4 / CR-079: a second gender identity change within 90 days is refused by the database trigger.
      if ((err as { message?: string })?.message?.includes("gender_change_too_soon")) {
        throw Errors.invalid("gender_change_too_soon");
      }
      logError("profile.upsert_failed", err, {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
      });
      throw Errors.internal();
    }

    log.info("profile.upserted", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      fields: "display_name,bio,gender_identity",
    });

    return json({ saved: true });
  },
);
