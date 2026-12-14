/**
 * preferences-update — discovery preferences, including the D-M5-10 distance control.
 *
 * **"Hide my distance entirely"**, decided at M6: it suppresses the band shown to other
 * viewers, and does **not** remove the user from distance-filtered results. A privacy
 * control that costs reach is a control people switch off, and the filter runs
 * server-side on a band the viewer never receives — so hiding it costs the user nothing.
 *
 * The age floor is not negotiable here. `age_min` below 18 is refused rather than
 * clamped: silently correcting it would let a client believe it had set something it had
 * not, and the database constraint would refuse it anyway.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log, logError } from "../_shared/log.ts";

interface Body {
  seeking_genders?: string[];
  age_min?: number;
  age_max?: number;
  max_distance_km?: number;
  hide_distance?: boolean;
}

serve(
  { name: "preferences-update", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const body = (await req.json().catch(() => ({}))) as Body;
    const patch: Record<string, unknown> = {};

    if (body.seeking_genders !== undefined) {
      if (
        !Array.isArray(body.seeking_genders) ||
        body.seeking_genders.some((g) => typeof g !== "string") ||
        // CR-079: only the matching categories that exist (empty = everyone). An unknown one would match nobody.
        body.seeking_genders.some((g) => !["women", "men", "unspecified"].includes(g)) ||
        body.seeking_genders.length > 3
      ) {
        throw Errors.invalid("seeking_genders_invalid");
      }
      patch.seeking_genders = body.seeking_genders;
    }

    if (body.age_min !== undefined) {
      if (!Number.isInteger(body.age_min) || body.age_min < 18) {
        // Refused, not clamped. The 18+ floor is a product rule (M0 §4.1) and a database
        // constraint; a silent clamp would tell the client it succeeded.
        throw Errors.invalid("age_min_below_floor");
      }
      patch.age_min = body.age_min;
    }

    if (body.age_max !== undefined) {
      if (!Number.isInteger(body.age_max) || body.age_max > 99) {
        throw Errors.invalid("age_max_invalid");
      }
      patch.age_max = body.age_max;
    }

    if (body.max_distance_km !== undefined) {
      if (
        !Number.isInteger(body.max_distance_km) ||
        body.max_distance_km < 1 || body.max_distance_km > 500
      ) {
        throw Errors.invalid("max_distance_invalid");
      }
      patch.max_distance_km = body.max_distance_km;
    }

    if (body.hide_distance !== undefined) {
      if (typeof body.hide_distance !== "boolean") {
        throw Errors.invalid("hide_distance_invalid");
      }
      patch.hide_distance = body.hide_distance;
    }

    if (Object.keys(patch).length === 0) throw Errors.invalid("nothing_to_update");

    // Column names come from the validated allow-list above, never from the
    // request, and every VALUE is parameterised. The set clause is built rather
    // than written out because the endpoint accepts a partial update.
    const columns = Object.keys(patch);
    const assignments = columns
      .map((c, i) => `${c} = $${i + 2}`)
      .join(", ");

    try {
      // UPSERT, and the returning clause is the point (CR-043).
      //
      // This was a plain UPDATE. An UPDATE matching no rows SUCCEEDS, and a
      // brand-new account had no preferences row at all, so this endpoint
      // returned 200 and a list of the fields it had "changed" having changed
      // nothing — while the user's own discovery feed stayed empty forever.
      // The one action available to somebody with an empty feed reported that
      // it had worked.
      //
      // `app.provision_user` now guarantees the row (0042), so the insert half
      // should never fire. It is here because the cost of being wrong about
      // that is silent and unbounded, and `returning` turns "changed nothing"
      // from a success into an error either way.
      // The requested values are applied on BOTH paths. An insert that carried
      // only the user id would silently give a new row the table's defaults and
      // discard what the person actually asked for.
      const placeholders = columns.map((_, i) => `$${i + 2}`).join(", ");
      const rows = await db.query<{ user_id: string }>(
        `insert into app.profile_preferences (user_id, ${columns.join(", ")})
         values ($1, ${placeholders})
           on conflict (user_id) do update set ${assignments}
         returning user_id`,
        [caller.userId, ...columns.map((c) => patch[c])],
      );
      if (rows.length === 0) throw new Error("preferences_not_written");
    } catch (err) {
      logError("preferences.update_failed", err, {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
      });
      throw Errors.internal();
    }

    // The preference VALUES are not logged. Who someone is seeking, their age range and
    // their search radius are dating-preference payloads and a location value, both of
    // which rule 50 denies by name. Only the field names changed.
    log.info("preferences.updated", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      fields: Object.keys(patch).sort().join(","),
    });

    return json({ updated: Object.keys(patch).sort() });
  },
);
