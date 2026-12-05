/**
 * dates-booking — M9-B. Booking state, and the handoff that is not a booking.
 *
 * **THE CLAIM THIS ENDPOINT MUST NEVER MAKE** is that a table is held when nobody has held
 * one. A confirmed Twinnin date means two people agreed; it says nothing about a
 * restaurant. Conflating them sends somebody to a venue that is not expecting them.
 *
 * **There is no parameter here that names a booking state.** The only thing a caller can
 * cause is `handoff_started`, which records that they left for a venue's own site — not
 * that anything came of it. `confirmed` requires a provider reference and is enforced by a
 * table constraint, so no amount of optimism in this file could produce it.
 *
 * **With no partner contracts (M0 S5), `confirmed` is unreachable today.** That is the
 * correct state rather than a gap: the surface says "not booked" because nothing has booked
 * anything, and it will keep saying so until a provider says otherwise.
 *
 * **The provider reference is never returned**, only whether one exists. It identifies a
 * reservation in somebody's name at a third party; a client needs to know a booking is
 * real, not what it is called.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  plan_id?: string;
  option_id?: string;
  handoff?: boolean;
}

interface StatusRow {
  state: string;
  provider: string | null;
  has_provider_reference: boolean;
  booking_url: string | null;
  website_url: string | null;
  last_error: string | null;
}

interface HandoffRow {
  state: string;
  booking_id: string;
}

serve(
  { name: "dates-booking", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const planId = requireUuid(b.plan_id, "plan_id");

    if (b.handoff === true) {
      const optionId = requireUuid(b.option_id, "option_id");
      let rows: HandoffRow[] = [];
      try {
        rows = await db.callFn("app.start_booking_handoff", {
          p_actor: caller.userId,
          p_plan_id: planId,
          p_option_id: optionId,
        });
      } catch (err) {
        classify(err, "dates.booking_handoff", caller, {
          [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
          [SqlState.noData]: new DomainError("not_found", 404),
          [SqlState.noDataStandard]: new DomainError("not_found", 404),
        });
      }
      const h = rows[0];
      if (!h) throw Errors.internal();

      log.info("dates.booking_handoff", {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
        // A STATE NAME, which is operational. Not the venue, not the link.
        operation: h.state,
      });

      return json({ state: h.state });
    }

    let rows: StatusRow[] = [];
    try {
      rows = await db.callFn("app.booking_status", {
        p_actor: caller.userId,
        p_plan_id: planId,
      });
    } catch (err) {
      classify(err, "dates.booking_status", caller, {
        [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
      });
    }

    const s = rows[0];
    return json({
      // `none` is the honest default and the normal answer. A plan with no
      // booking is not an error state.
      state: s?.state ?? "none",
      provider: s?.provider ?? null,
      // WHETHER one exists, never what it is.
      has_provider_reference: s?.has_provider_reference ?? false,
      booking_url: s?.booking_url ?? null,
      website_url: s?.website_url ?? null,
      last_error: s?.last_error ?? null,
    });
  },
);
