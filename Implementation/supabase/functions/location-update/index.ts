/**
 * location-update — the only way a user's position enters the product.
 *
 * CR-040. Before this existed, `app.set_user_location` had no caller outside the
 * test fixtures: every piece of discovery evidence set the actor's cell with a
 * SQL statement from a harness, and a genuinely new account could not appear in
 * a feed at all, because `app.within_distance` returns false for a user with no
 * cell.
 *
 * **The coordinate is a transient argument and is never stored.**
 * `app.set_user_location` quantises it to the active cell configuration and
 * discards it in the same statement (FDD E2, rule 43). There is no persistent
 * exact coordinate and no history table (D-M5-08) — this endpoint overwrites one
 * row, which is why movement cannot be reconstructed from it.
 *
 * **It is never logged, at any precision.** A latitude is a user location value,
 * which rule 50 denies by name, and `_shared/log.ts` denies `lat`/`lon`/`coord`
 * and friends by field name *and* rejects coordinate-shaped values whatever the
 * field is called. Platform logs leave Canada, so a logged coordinate would also
 * be an international transfer of someone's whereabouts. Only the fact that an
 * update happened is reported.
 *
 * **Nothing precise comes back, and no cell identifier does either.** The
 * response says only that a cell is now on file. A raw cell index is never
 * exposed, to its owner or to anybody else (D-M5-07 as modified) — a client that
 * held its own cell index could compare it with a served band and narrow another
 * user's position.
 *
 * Coarse precision is all this asks for and all it can use: the client requests
 * the platform's coarse permission, and anything finer would be quantised away
 * here regardless.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { log } from "../_shared/log.ts";

interface Body {
  /** Degrees. Transient: quantised to a cell and discarded (FDD E2). */
  latitude?: number;
  longitude?: number;
}

serve(
  // Profile building does not require eligibility — the same choice
  // `profile-upsert` and `interests-set` make. Eligibility still governs whether
  // the resulting cell makes anybody discoverable (`app.pair_discoverable`), so
  // an ineligible account can be located and still be inert and invisible
  // (rule 14).
  { name: "location-update", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const body = (await req.json().catch(() => ({}))) as Body;
    const { latitude, longitude } = body;

    // Validated here as well as in the quantiser. A NaN would otherwise reach
    // `floor()` and store a cell nobody can reason about.
    if (
      typeof latitude !== "number" || !Number.isFinite(latitude) ||
      typeof longitude !== "number" || !Number.isFinite(longitude) ||
      latitude < -90 || latitude > 90 ||
      longitude < -180 || longitude > 180
    ) {
      // The refusal names the field and NOT the value: an error message is a log
      // line waiting to happen.
      throw Errors.invalid("coordinate_invalid");
    }

    try {
      await db.callFn("app.set_user_location", {
        p_user_id: caller.userId,
        p_lat: latitude,
        p_lon: longitude,
      });
    } catch (err) {
      const state = (err as { code?: string })?.code;
      // `restrict_violation` is SQLSTATE 23001 — no active cell configuration.
      // Checked as the code and not as a message, and written out rather than
      // guessed from the condition name: M7 already paid for assuming
      // `no_data_found` was 02000 when PL/pgSQL raises P0002.
      //
      // It is a deployment fault, not the client's, and must not be reported as
      // a bad coordinate: a client told its position was invalid would keep
      // retrying a position that is fine.
      if (state === "23001") {
        throw new DomainError("location_unconfigured", 503);
      }
      throw err;
    }

    log.info("profile.location_updated", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
    });

    // Deliberately not the cell, not a band, not a resolution: "we have one".
    return json({ located: true });
  },
);
