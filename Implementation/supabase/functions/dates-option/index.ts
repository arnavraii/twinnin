/**
 * dates-option — M9-A. Proposes an option on a plan, or acknowledges its notice.
 *
 * **Proposing is not deciding.** An option is added with its gate already evaluated, and
 * the answer travels back so the surface can say why something is unavailable — but adding
 * an ineligible option is permitted. Refusing to record it would leave the person staring
 * at a control that did nothing with no explanation; recording it lets the surface say
 * "this one cannot be confirmed, and here is the rule". It can never be confirmed, which is
 * where the gate actually bites (`app.try_confirm_date_plan`).
 *
 * **An acknowledgement is one person's.** `acknowledge` records the caller's own
 * acknowledgement of the cross-border notice and nobody else's. Both participants
 * acknowledge separately, because one person cannot accept a travel notice on another's
 * behalf (FDD A5) — and because the notice is shown to each of them, not to the pair.
 *
 * **Nothing here advises on travel.** The endpoint records that a notice was acknowledged.
 * The notice itself states that crossing a border requires valid travel documents and says
 * nothing about whether this person may cross: that is admissibility advice we have no
 * basis to give and FDD A5 forbids.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";
import { PlacesClient, providerFailure, venueProvider } from "../_shared/places.ts";

interface Body {
  plan_id?: string;
  venue_id?: string;
  /// A PROVIDER venue the person chose from a search. Only its ID is taken from the
  /// client; where it is, and what kind of place it is, are read fresh from the provider
  /// here — a client that could say "this bar is in Alberta" could choose its own
  /// drinking age.
  place_id?: string;
  /// THE TWINNIN AREA the place was found in. Its jurisdiction IS the venue's
  /// jurisdiction (M9-B.1); Google's address can only refuse the selection.
  area_id?: string;
  date_type?: string;
  when?: string;
  note?: string;
  option_id?: string;
  acknowledge?: boolean;
  /// THE STRUCTURED DECLARATION, and the only input a client has to the alcohol
  /// classification. A boolean, never free text — and it can only RAISE the
  /// classification, never lower one the venue or the date type already forced.
  involves_alcohol?: boolean;
}

interface OptionRow {
  option_id: string;
  eligible: boolean;
  reason: string;
  minimum_age: number | null;
  requires_cross_border: boolean;
  alcohol_involved: boolean;
  alcohol_source: string;
}

interface AckRow {
  acknowledged: boolean;
  confirmed_option_id: string | null;
}

serve(
  { name: "dates-option", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);

    // ---------------------------------------------------------------- acknowledge
    if (b.acknowledge === true) {
      const optionId = requireUuid(b.option_id, "option_id");
      let acks: AckRow[] = [];
      try {
        acks = await db.callFn("app.acknowledge_date_option", {
          p_actor: caller.userId,
          p_option_id: optionId,
          p_kind: "cross_border",
        });
      } catch (err) {
        classify(err, "dates.acknowledge", caller, {
          [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
          [SqlState.noData]: new DomainError("not_found", 404),
          [SqlState.noDataStandard]: new DomainError("not_found", 404),
          [SqlState.invalidParameter]: new DomainError("no_notice_applies", 400),
        });
      }
      const a = acks[0];
      if (!a) throw Errors.internal();

      log.info("dates.notice_acknowledged", {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
        // Whether the plan confirmed as a result is operational state, not content.
        confirmed: a.confirmed_option_id !== null,
      });

      return json({
        acknowledged: a.acknowledged,
        confirmed_option_id: a.confirmed_option_id,
      });
    }

    // ---------------------------------------------------------------- propose
    const planId = requireUuid(b.plan_id, "plan_id");

    if (typeof b.date_type !== "string" || b.date_type.length === 0) {
      throw Errors.invalid("date_type_required");
    }
    if (typeof b.when !== "string" || Number.isNaN(Date.parse(b.when))) {
      throw Errors.invalid("when_required");
    }
    const when = new Date(b.when).toISOString();
    const note = typeof b.note === "string" ? b.note : null;
    // NULL WHERE UNSTATED, never false. A caller that says nothing has not said "no
    // alcohol", and the classifier refuses a type that needs an answer rather than
    // treating silence as one.
    const declared = typeof b.involves_alcohol === "boolean" ? b.involves_alcohol : null;

    let rows: OptionRow[] = [];
    if (typeof b.place_id === "string") {
      rows = await proposeProviderVenue(b, planId, when, note, declared, caller, db);
    } else {
      const venueId = requireUuid(b.venue_id, "venue_id");
      try {
        rows = await db.callFn("app.add_date_option", {
          p_actor: caller.userId,
          p_plan_id: planId,
          p_venue_id: venueId,
          p_date_type: b.date_type,
          p_when: when,
          p_note: note,
          p_alcohol_declared: declared,
        });
      } catch (err) {
        classify(err, "dates.option", caller, {
          [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
          [SqlState.noData]: new DomainError("not_found", 404),
          [SqlState.noDataStandard]: new DomainError("not_found", 404),
          [SqlState.invalidParameter]: new DomainError("invalid_body", 400),
        });
      }
    }

    const r = rows[0];
    if (!r) throw Errors.internal();

    log.info("dates.option_proposed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      // THE GATE RESULT IS OPERATIONAL and carries no personal data: it is a property of a
      // venue's jurisdiction and a rule, not of a person. The note, the venue and the date
      // are not logged — a note is something somebody wrote to someone they like.
      eligible: r.eligible,
      reason: r.reason,
      // The classification and which input decided it. Both are properties of a
      // venue, a type and a rule — never of a person.
      alcohol: r.alcohol_involved,
      alcohol_source: r.alcohol_source,
    });

    return json({
      option_id: r.option_id,
      eligible: r.eligible,
      // A stable code the client maps to localised copy. Never a sentence, and never which
      // participant is too young — the surface is shown to both of them.
      reason: r.reason,
      minimum_age: r.minimum_age,
      requires_cross_border: r.requires_cross_border,
      // Returned so the surface can explain WHY it is asking, and so a client
      // can see that its declaration was overridden rather than silently
      // ignored: `alcohol_source` says `venue` when the venue decided.
      alcohol_involved: r.alcohol_involved,
      alcohol_source: r.alcohol_source,
    }, 201);
  },
);

/**
 * PROPOSING A GOOGLE VENUE (M9-B.1).
 *
 * Google is read here, fresh, for two facts that are used and then DISCARDED: where the
 * place is (to refuse one outside the chosen area — never to set a jurisdiction) and what
 * kinds of place it is (for the M9-A venue override, evaluated inside one transaction).
 * Neither is stored. The venue row holds the place ID, the Twinnin area and Twinnin's
 * jurisdiction and currency; the option holds Twinnin's decision (0069).
 */
async function proposeProviderVenue(
  b: Body,
  planId: string,
  when: string,
  note: string | null,
  declared: boolean | null,
  caller: Caller,
  db: Db,
): Promise<OptionRow[]> {
  if (venueProvider() !== "google_places") {
    throw new DomainError("provider_inactive", 400);
  }
  const placeId = b.place_id as string;
  // A place ID is opaque, but it is not arbitrary text: bounded and URL-safe. It is the
  // ONLY provider-facing value a client supplies, and it is never a URL, a method or a mask.
  if (!/^[A-Za-z0-9_-]{10,300}$/.test(placeId)) {
    throw Errors.invalid("place_id");
  }
  const areaId = requireUuid(b.area_id, "area_id");

  let facts;
  try {
    facts = await new PlacesClient().selection(placeId);
  } catch (err) {
    const f = providerFailure(err);
    log.warn("dates.venue_selection_failed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      error_code: f.code,
    });
    throw new DomainError(f.code, f.status);
  }

  try {
    return await db.callFn("app.add_provider_date_option", {
      p_actor: caller.userId,
      p_plan_id: planId,
      p_area_id: areaId,
      p_provider: "google_places",
      p_ref: facts.id,
      // TRANSIENT. A refusal input and a classification input, for this transaction only.
      p_provider_jurisdiction: facts.jurisdiction,
      p_provider_types: facts.types,
      p_date_type: b.date_type,
      p_when: when,
      p_note: note,
      p_alcohol_declared: declared,
    });
  } catch (err) {
    // THE TWO PROVIDER REFUSALS GET THEIR OWN CODES, so the surface can say which rule
    // applied. Everything else keeps M9-A's mapping.
    const message = (err as { message?: string })?.message ?? "";
    if (message.includes("venue_outside_area")) {
      throw new DomainError("venue_outside_area", 422);
    }
    if (message.includes("area_unknown")) {
      throw new DomainError("area_unknown", 400);
    }
    classify(err, "dates.option_provider", caller, {
      [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
      [SqlState.noData]: new DomainError("not_found", 404),
      [SqlState.noDataStandard]: new DomainError("not_found", 404),
      [SqlState.invalidParameter]: new DomainError("invalid_body", 400),
    });
  }
}
