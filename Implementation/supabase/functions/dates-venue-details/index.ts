/**
 * dates-venue-details — M9-B. A provider venue's display, fetched at render time.
 *
 * **WE DO NOT KEEP A PROVIDER'S CONTENT, SO WE ASK FOR IT WHEN SOMEBODY LOOKS.** Name,
 * address, hours, price level, website and photo are read from Google for this request,
 * passed to the client and dropped. Google's terms give those fields no caching exception
 * and say a photo name cannot be cached at all; the venue row holds a place ID and our own
 * determinations, and a constraint refuses anything else (0067).
 *
 * **ASKED BY OPTION, NEVER BY PLACE ID.** The caller names an option on a plan they are a
 * participant of; the server resolves the place ID. A client that could name any place ID
 * would turn this endpoint into a general Places proxy billed to us.
 *
 * **What is ours stays ours.** The currency comes from our policy data for the venue's
 * jurisdiction, not from Google, and travels beside the price band so no conversion is
 * ever implied (FDD A5).
 *
 * **A failure is a state, not an outage.** A place that no longer resolves is STALE, and
 * says so; a timeout is worth retrying. Either way the option stays readable and votable,
 * because its eligibility, gate and votes are ours and did not come from Google.
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";
import { languageFor, PlacesClient, PlacesError, providerFailure } from "../_shared/places.ts";

interface Body {
  option_id?: string;
  /// Only the emphasised option asks for a photo: one media request, not one per row.
  include_photo?: boolean;
}

interface RefRow {
  source: string;
  provider_ref: string | null;
  currency_code: string;
  jurisdiction_code: string;
}

serve(
  { name: "dates-venue-details", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const optionId = requireUuid(b.option_id, "option_id");

    let refs: RefRow[] = [];
    try {
      refs = await db.callFn("app.option_venue_ref", {
        p_actor: caller.userId,
        p_option_id: optionId,
      });
    } catch (err) {
      classify(err, "dates.venue_details", caller, {
        [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
      });
    }

    const ref = refs[0];
    // A FIXTURE (or an option with no venue) is displayed from the plan view already.
    if (!ref || ref.source !== "google_places" || !ref.provider_ref) {
      return json({ source: ref?.source ?? "none", details: null });
    }

    try {
      const d = await new PlacesClient().display(
        ref.provider_ref,
        languageFor(caller.locale),
        b.include_photo === true,
      );

      // WHAT WAS FETCHED, NEVER WHAT IT SAID. Whether a photo came back is operational.
      log.info("dates.venue_details_fetched", {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
        photo: d.photo !== null,
      });

      return json({
        source: "google_places",
        status: "ok",
        // OWED WHEREVER THIS CONTENT IS SHOWN outside a Google Map.
        attribution: "google_maps",
        details: {
          name: d.name,
          address: d.address,
          // Google's own localised lines, Monday first; null when none are published.
          weekday_hours: d.weekdayHours,
          price_band: d.priceBand,
          // OURS, from policy data — never the provider's, never converted.
          currency: ref.currency_code,
          jurisdiction: ref.jurisdiction_code,
          website_url: d.websiteUrl,
          google_maps_uri: d.googleMapsUri,
          photo: d.photo === null ? null : {
            uri: d.photo.uri,
            authors: d.photo.authors,
            google_maps_uri: d.photo.googleMapsUri,
          },
        },
      });
    } catch (err) {
      // STALE IS AN ANSWER: the place no longer resolves. The option keeps its gate and
      // votes, and the surface says the details are unavailable rather than inventing any.
      if (err instanceof PlacesError && err.kind === "not_found") {
        log.info("dates.venue_details_stale", {
          user_id: caller.userId,
          correlation_id: caller.correlationId,
        });
        return json({ source: "google_places", status: "stale", details: null });
      }
      const f = providerFailure(err);
      log.warn("dates.venue_details_failed", {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
        error_code: f.code,
      });
      throw new DomainError(f.code, f.status);
    }
  },
);
