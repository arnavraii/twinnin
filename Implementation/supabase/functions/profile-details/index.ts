/**
 * profile-details — CR-079: the caller's OWN About You details, every value with its "show on profile" flag, and
 * their own "Interested in" (`seeking_genders`), so the editor opens with the current selections.
 *
 * Profile Experience redesign (2026-12-10): also the caller's OWN stored discovery preferences (age range, maximum
 * distance, hide distance), so Dating Preferences shows what is stored rather than a client default. Additive; the same
 * row `preferences-update` writes. Null where no row exists — the client then shows nothing rather than a guess.
 *
 * Only ever the caller's own row (`app.own_profile_details` takes the caller's id; the client names nobody). Never
 * logged (rule 50): only that it was read.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "profile-details", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST" && req.method !== "GET") throw Errors.invalid("method_not_allowed");

    const rows = await db.callFn<Record<string, unknown>>("app.own_profile_details", { p_user_id: caller.userId });
    const prefs = await db.query<{
      seeking_genders: string[];
      age_min: number;
      age_max: number;
      max_distance_km: number;
      hide_distance: boolean;
    }>(
      `select seeking_genders, age_min, age_max, max_distance_km, hide_distance
         from app.profile_preferences where user_id = $1`,
      [caller.userId],
    );
    // The person's own AGE, in whole years, computed here from the declared date of birth (rule 14). The date itself
    // never leaves the server, not even to its owner's editor.
    const ageRow = await db.query<{ age: number | null }>(
      `select date_part('year', age(current_date, birth_date))::int as age from app.profiles where user_id = $1`,
      [caller.userId],
    );
    const own = rows[0] ?? null;
    if (own) {
      delete own.user_id;
      delete own.updated_at;
    }

    log.info("profile.details_read", { user_id: caller.userId, correlation_id: caller.correlationId });

    return json({
      details: own,
      // Empty means everyone (the matching engine's own convention).
      seeking_genders: prefs[0]?.seeking_genders ?? [],
      age: ageRow[0]?.age ?? null,
      preferences: prefs[0]
        ? {
          age_min: prefs[0].age_min,
          age_max: prefs[0].age_max,
          max_distance_km: prefs[0].max_distance_km,
          hide_distance: prefs[0].hide_distance,
        }
        : null,
    });
  },
);
