/**
 * dates-venues — M9-B. Venue discovery by a USER-CHOSEN AREA, and the areas to choose from.
 *
 * **IT ACCEPTS NO LOCATION OF ANY KIND.** Not a coordinate, not a cell, not a radius, not
 * "near me". The inputs are an AREA — a name somebody picked from a list — and a date type.
 * A provider that arrives later receives the area's NAME, never the person's position, and
 * never because the provider happens to accept coordinates (rule 43).
 *
 * **The search is transient.** `app.search_venues` reads and returns; nothing is written,
 * and there is no table it could write to. What somebody looked for, where and when is a
 * movement profile assembled one row at a time, and the only reliable way not to build one
 * is to have nowhere to put it (FDD E2).
 *
 * **Nothing here is logged but a count.** An area name is a weak location signal and a
 * venue is somebody's evening; neither belongs in a log store outside Canada (rule 50).
 *
 * **Selecting a venue is not booking one.** This endpoint returns venues. It creates no
 * reservation, implies none, and the booking state it does not touch lives in its own
 * table (FDD 5.12).
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import { body, requirePost, requireUuid } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";
import { languageFor, PlacesClient, providerFailure, venueProvider } from "../_shared/places.ts";

interface Body {
  area_id?: string;
  date_type?: string;
  /// PROVIDER MODE ONLY: which category the person chose. A filter selector, never an
  /// input to any decision — the classification is made at selection, from the provider.
  category?: string;
  areas_only?: boolean;
}

interface ContextRow {
  provider_query: string;
  jurisdiction_code: string;
  country: string;
  currency_code: string;
  included_type: string | null;
  query_term: string;
}

const CATEGORIES = ["restaurant", "cafe", "bar", "cinema", "activity", "outdoors"];

interface AreaRow {
  area_id: string;
  name: string;
  jurisdiction_code: string;
}

interface VenueRow {
  venue_id: string;
  name: string;
  address_line: string;
  opening_hours: string | null;
  currency_code: string;
  price_band: number | null;
  jurisdiction_code: string;
  category: string;
  area_name: string | null;
  serves_alcohol: boolean;
  website_url: string | null;
  booking_url: string | null;
  photo_ref: string | null;
  source: string;
}

serve(
  { name: "dates-venues", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);

    const areas = await db.callFn<AreaRow>("app.list_search_areas", {
      p_actor: caller.userId,
    });

    const provider = venueProvider();

    if (b.areas_only === true) {
      // `requires_area`: with a real provider there is no "anywhere" — a search needs a
      // place NAME to send, and the product does not know where the person is.
      return json({
        areas,
        provider,
        requires_area: provider === "google_places",
        categories: provider === "google_places" ? CATEGORIES : [],
      });
    }

    if (provider === "google_places") {
      return await providerSearch(b, caller, db);
    }

    const venues = await db.callFn<VenueRow>("app.search_venues", {
      p_actor: caller.userId,
      p_area_id: b.area_id ?? null,
      p_date_type: b.date_type ?? null,
    });

    // A COUNT AND NOTHING ELSE. Not the area, not the category, not a venue.
    log.info("dates.venues_searched", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      count: venues.length,
    });

    return json({
      areas,
      venues: venues.map((v) => ({
        id: v.venue_id,
        name: v.name,
        address: v.address_line,
        // Null travels as null. Inventing "Open 9-5" for a venue that publishes
        // nothing is telling somebody something nobody told us.
        hours: v.opening_hours,
        // The VENUE's currency, with its own band. Never converted (FDD A5).
        currency: v.currency_code,
        price_band: v.price_band,
        jurisdiction: v.jurisdiction_code,
        category: v.category,
        area: v.area_name,
        // FOR EXPLANATION, NOT CLASSIFICATION. The surface warns that a
        // declaration will be overridden here; the SERVER decides.
        serves_alcohol: v.serves_alcohol,
        website_url: v.website_url,
        booking_url: v.booking_url,
        // A PROVIDER REFERENCE, never image bytes — provider photo terms
        // restrict copying, and a reference keeps us on the right side of that.
        photo_ref: v.photo_ref,
        source: v.source,
      })),
    });
  },
);

/**
 * PROVIDER SEARCH. Transient end to end: the results are passed through and nothing is
 * written — no venue row exists until somebody SELECTS one (dates-option).
 */
async function providerSearch(b: Body, caller: Caller, db: Db): Promise<Response> {
  const areaId = requireUuid(b.area_id, "area_id");
  if (typeof b.category !== "string" || !CATEGORIES.includes(b.category)) {
    throw new DomainError("category_required", 400);
  }

  const ctx = (await db.callFn<ContextRow>("app.provider_search_context", {
    p_actor: caller.userId,
    p_area_id: areaId,
    p_category: b.category,
    p_provider: "google_places",
  }))[0];
  if (!ctx) throw new DomainError("area_unavailable", 404);

  const serving = new Set(
    (await db.callFn<{ provider_serving_types: string }>("app.provider_serving_types", {
      p_provider: "google_places",
    })).map((r) => r.provider_serving_types),
  );

  let results;
  try {
    results = await new PlacesClient().search({
      // AN AREA NAME AND A CATEGORY'S WORDS. Nothing else about the person leaves us.
      query: `${ctx.query_term} in ${ctx.provider_query}`,
      includedType: ctx.included_type,
      languageCode: languageFor(caller.locale),
      regionCode: ctx.country,
    });
  } catch (err) {
    const f = providerFailure(err);
    const e = new DomainError(f.code, f.status);
    log.warn("dates.venues_provider_failed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      error_code: e.code,
    });
    throw e;
  }

  // ONLY RESULTS INSIDE THE CHOSEN AREA'S JURISDICTION. A text search can return a place
  // across a border; the area the person chose cannot.
  const inArea = results.filter((r) => r.jurisdiction === ctx.jurisdiction_code);

  // COUNTS ONLY. Not the area, not the category, not a venue, not the query.
  log.info("dates.venues_searched", {
    user_id: caller.userId,
    correlation_id: caller.correlationId,
    count: inArea.length,
    dropped: results.length - inArea.length,
  });

  return json({
    provider: "google_places",
    // THE ATTRIBUTION TRAVELS WITH THE CONTENT, so a surface cannot render one without
    // knowing it owes the other (Google Maps Platform attribution policy).
    attribution: "google_maps",
    venues: inArea.map((r) => ({
      id: r.id,
      source: "google_places",
      name: r.name ?? "",
      address: r.address,
      hours: null,
      currency: ctx.currency_code,
      price_band: null,
      // TWINNIN'S jurisdiction, from the chosen area — never Google's (M9-B.1). Google's
      // address was used above only to drop results outside it.
      jurisdiction: ctx.jurisdiction_code,
      // THE AREA travels with each result, because proposing the venue needs it: the area
      // is what decides the jurisdiction at selection.
      area_id: areaId,
      category: b.category,
      area: null,
      // FOR EXPLANATION ONLY. The binding classification is made at selection.
      serves_alcohol: r.types.some((t) => serving.has(t)),
      website_url: null,
      booking_url: null,
      photo_ref: null,
    })),
  });
}
