/**
 * places.ts — M9-B. The Google Places (New) client, and the ONLY file that talks to it.
 *
 * **THE ARCHITECTURE IS Flutter → our endpoint → Google**, never Flutter → Google. The key
 * lives in this function's environment and nowhere else: not in the app bundle, not in a
 * response, not in a log. Even the photo is handed over as Google's own short-lived image
 * URL, fetched here with `skipHttpRedirect`, so the media URL a client receives carries no
 * key (Google's own media URL format puts the key in the query string — that request is
 * made from here, with the key in a header).
 *
 * **WHAT IS SENT TO GOOGLE** is an area NAME, a category's words, an optional single
 * provider type, a language and a region code. Never a coordinate, a cell, a device id, an
 * account id or anything about the other person — not even though Google accepts a
 * location bias and would return better results with one (rules 43, 54). The request
 * bodies are built in exactly one place each, and `places_test.ts` asserts their keys.
 *
 * **FIELD MASKS ARE THE COST CONTROL.** A request bills at the highest SKU any requested
 * field belongs to, so each mask names only what a surface actually renders or the domain
 * actually decides with. Never `*`; never ratings, reviews or atmosphere fields — we are not
 * a review site, and a star rating on a date suggestion invites a comparison nobody asked
 * for. SKUs as read from Google's data-fields page, 2026-11-17:
 *
 *   SEARCH     Text Search Pro            — displayName / formattedAddress /
 *                                           addressComponents / types are Pro
 *   SELECTION  Place Details Essentials   — addressComponents and types are Essentials
 *   DISPLAY    Place Details Enterprise   — regularOpeningHours / priceLevel / websiteUri
 *   PHOTO      Place Details Photos       — one media request, only for the emphasised option
 *
 * **NOTHING RETURNED HERE IS STORED.** The caller keeps the place ID and our own
 * determinations (jurisdiction, currency, classification); every display field is passed
 * through to the client and dropped. The table refuses them anyway (0067).
 */

export const PLACES_BASE = "https://places.googleapis.com/v1";

export const SEARCH_MASK = [
  "places.id",
  "places.displayName",
  "places.formattedAddress",
  // Used to keep only results inside the chosen area's jurisdiction. Not displayed.
  "places.addressComponents",
  // Used to explain that a declaration would be overridden at a bar. Not displayed. ALL
  // types, not the primary one: a rooftop Google lists first as a restaurant is still a bar
  // (0068).
  "places.types",
].join(",");

/** What selection needs to DECIDE: where the venue is, and what kind of place it is. */
export const SELECTION_MASK = ["id", "addressComponents", "types"].join(",");

/** What the option surfaces RENDER. `photos` is added only for the emphasised option. */
export const DISPLAY_MASK = [
  "id",
  "displayName",
  "formattedAddress",
  "regularOpeningHours",
  "priceLevel",
  "websiteUri",
  "googleMapsUri",
].join(",");

const TIMEOUT_MS = 6000;

export type PlacesFailure = "not_found" | "timeout" | "quota" | "unavailable" | "unconfigured";

export class PlacesError extends Error {
  constructor(public readonly kind: PlacesFailure) {
    super(kind);
    this.name = "PlacesError";
  }
}

/**
 * THE PROVIDER FAILURE AS A SURFACE NEEDS TO TELL IT APART: a timeout is worth retrying, a
 * vanished place is stale data, and everything else is "unavailable". Never the provider's
 * own text, which can echo the request.
 */
export function providerFailure(err: unknown): { code: string; status: number } {
  if (err instanceof PlacesError) {
    switch (err.kind) {
      case "timeout":
        return { code: "venue_provider_timeout", status: 504 };
      case "not_found":
        return { code: "venue_not_found", status: 404 };
      default:
        return { code: "venue_provider_unavailable", status: 503 };
    }
  }
  return { code: "venue_provider_unavailable", status: 503 };
}

export interface AddressComponent {
  shortText?: string;
  longText?: string;
  types?: string[];
}

export interface SearchResult {
  id: string;
  name: string | null;
  address: string | null;
  jurisdiction: string | null;
  types: string[];
}

export interface SelectionFacts {
  id: string;
  jurisdiction: string | null;
  types: string[];
}

export interface PhotoAuthor {
  name: string;
  uri: string | null;
}

export interface DisplayPhoto {
  /** Google's own image URL, from `skipHttpRedirect`. Carries no key. Never stored. */
  uri: string;
  authors: PhotoAuthor[];
  /** Where the person can see the source photo on Google Maps — a policy requirement. */
  googleMapsUri: string | null;
}

export interface DisplayDetails {
  id: string;
  name: string | null;
  address: string | null;
  /** Google's own localised weekday lines, Monday first. Null when none are published. */
  weekdayHours: string[] | null;
  priceBand: number | null;
  websiteUrl: string | null;
  googleMapsUri: string | null;
  photo: DisplayPhoto | null;
}

type FetchFn = typeof fetch;

/** The provider in force. `dev_fixture` unless the environment names Google. */
export function venueProvider(): "dev_fixture" | "google_places" {
  return Deno.env.get("TWINNIN_VENUE_PROVIDER") === "google_places"
    ? "google_places"
    : "dev_fixture";
}

function apiKey(): string {
  const key = Deno.env.get("TWINNIN_PLACES_API_KEY") ?? "";
  if (key.length === 0) throw new PlacesError("unconfigured");
  return key;
}

/**
 * OUR JURISDICTION CODE from the provider's address components: `CA-ON`, `US-NY`. Pure,
 * and only a CANDIDATE — the database decides whether it is one we have configured, and
 * refuses the venue if not.
 */
export function jurisdictionFrom(components: AddressComponent[] | undefined): string | null {
  if (!components) return null;
  const find = (type: string) =>
    components.find((c) => (c.types ?? []).includes(type))?.shortText?.toUpperCase() ?? null;
  const country = find("country");
  const region = find("administrative_area_level_1");
  if (!country || !region) return null;
  if (!/^[A-Z]{2}$/.test(country) || !/^[A-Z]{2}$/.test(region)) return null;
  return `${country}-${region}`;
}

/** The provider's types, as plain strings. Anything else is no type rather than a guess. */
export function typesFrom(raw: unknown): string[] {
  return Array.isArray(raw) ? raw.filter((t): t is string => typeof t === "string") : [];
}

/** Google's price level to OUR 1–4 band. `FREE` and unspecified are no band at all. */
export function priceBandFrom(level: string | undefined): number | null {
  switch (level) {
    case "PRICE_LEVEL_INEXPENSIVE":
      return 1;
    case "PRICE_LEVEL_MODERATE":
      return 2;
    case "PRICE_LEVEL_EXPENSIVE":
      return 3;
    case "PRICE_LEVEL_VERY_EXPENSIVE":
      return 4;
    default:
      return null;
  }
}

/** Only an https link is passed on. The client validates again before launching. */
function httpsOnly(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  try {
    const u = new URL(raw);
    return u.protocol === "https:" && u.username === "" && u.password === "" ? raw : null;
  } catch {
    return null;
  }
}

export class PlacesClient {
  constructor(private readonly fetchFn: FetchFn = fetch) {}

  private async call(url: string, init: RequestInit, mask: string): Promise<unknown> {
    let res: Response;
    try {
      res = await this.fetchFn(url, {
        ...init,
        headers: {
          ...(init.headers ?? {}),
          // THE KEY TRAVELS IN A HEADER, never in a URL that could be logged.
          "X-Goog-Api-Key": apiKey(),
          ...(mask ? { "X-Goog-FieldMask": mask } : {}),
        },
        signal: AbortSignal.timeout(TIMEOUT_MS),
      });
    } catch (err) {
      if (err instanceof PlacesError) throw err;
      const name = (err as { name?: string }).name;
      throw new PlacesError(
        name === "TimeoutError" || name === "AbortError" ? "timeout" : "unavailable",
      );
    }
    if (res.status === 404) {
      await res.body?.cancel();
      throw new PlacesError("not_found");
    }
    if (res.status === 429) {
      await res.body?.cancel();
      throw new PlacesError("quota");
    }
    if (!res.ok) {
      // The provider's error body is NOT passed on or logged: it can echo the request.
      await res.body?.cancel();
      throw new PlacesError(
        res.status === 400 && url.includes("/places/") ? "not_found" : "unavailable",
      );
    }
    return await res.json();
  }

  /**
   * TEXT SEARCH by area name and category. The body is built here and nowhere else, and it
   * has no location field: no `locationBias`, no `locationRestriction`, no coordinates.
   */
  async search(input: {
    query: string;
    includedType: string | null;
    languageCode: string;
    regionCode: string;
  }): Promise<SearchResult[]> {
    const body = searchBody(input);
    const out = await this.call(`${PLACES_BASE}/places:searchText`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body),
    }, SEARCH_MASK) as { places?: Array<Record<string, unknown>> };

    return (out.places ?? []).map((p) => ({
      id: String(p.id ?? ""),
      name: ((p.displayName as { text?: string } | undefined)?.text) ?? null,
      address: (p.formattedAddress as string | undefined) ?? null,
      jurisdiction: jurisdictionFrom(p.addressComponents as AddressComponent[] | undefined),
      types: typesFrom(p.types),
    })).filter((p) => p.id.length > 0);
  }

  /** What selection decides with. Read fresh, never taken from the client. */
  async selection(placeId: string): Promise<SelectionFacts> {
    const p = await this.call(
      `${PLACES_BASE}/places/${encodeURIComponent(placeId)}`,
      { method: "GET" },
      SELECTION_MASK,
    ) as Record<string, unknown>;
    return {
      id: String(p.id ?? placeId),
      jurisdiction: jurisdictionFrom(p.addressComponents as AddressComponent[] | undefined),
      types: typesFrom(p.types),
    };
  }

  /** What an option surface renders, fetched at render time and never stored. */
  async display(
    placeId: string,
    languageCode: string,
    withPhoto: boolean,
  ): Promise<DisplayDetails> {
    const mask = withPhoto ? `${DISPLAY_MASK},photos` : DISPLAY_MASK;
    const p = await this.call(
      `${PLACES_BASE}/places/${encodeURIComponent(placeId)}?languageCode=${
        encodeURIComponent(languageCode)
      }`,
      { method: "GET" },
      mask,
    ) as Record<string, unknown>;

    const hours = (p.regularOpeningHours as { weekdayDescriptions?: string[] } | undefined)
      ?.weekdayDescriptions;

    let photo: DisplayPhoto | null = null;
    const photos = p.photos as Array<Record<string, unknown>> | undefined;
    if (withPhoto && photos && photos.length > 0) {
      photo = await this.photo(photos[0]);
    }

    return {
      id: String(p.id ?? placeId),
      name: ((p.displayName as { text?: string } | undefined)?.text) ?? null,
      address: (p.formattedAddress as string | undefined) ?? null,
      weekdayHours: hours && hours.length > 0 ? hours : null,
      priceBand: priceBandFrom(p.priceLevel as string | undefined),
      websiteUrl: httpsOnly(p.websiteUri),
      googleMapsUri: httpsOnly(p.googleMapsUri),
      photo,
    };
  }

  /**
   * ONE PHOTO, as Google's own image URL. A photo that cannot be fetched is NO PHOTO — the
   * surface renders its approved typographic state rather than failing the whole option.
   */
  private async photo(meta: Record<string, unknown>): Promise<DisplayPhoto | null> {
    const name = meta.name;
    if (typeof name !== "string" || !name.startsWith("places/")) return null;
    try {
      const media = await this.call(
        `${PLACES_BASE}/${name}/media?maxWidthPx=1200&skipHttpRedirect=true`,
        { method: "GET" },
        // The media endpoint takes no field mask, so none is sent.
        "",
      ) as { photoUri?: string };
      const uri = httpsOnly(media.photoUri);
      if (!uri) return null;
      const authors = ((meta.authorAttributions as Array<Record<string, unknown>>) ?? [])
        .map((a) => ({
          name: String(a.displayName ?? ""),
          // Google's author `uri` is protocol-relative ("//maps.google.com/..."); it is
          // made absolute so the client's https-only launcher accepts it.
          uri: httpsOnly(
            typeof a.uri === "string" && a.uri.startsWith("//") ? `https:${a.uri}` : a.uri,
          ),
        }))
        .filter((a) => a.name.length > 0);
      return { uri, authors, googleMapsUri: httpsOnly(meta.googleMapsUri) };
    } catch {
      return null;
    }
  }
}

/** The text-search body. Exported so a test can assert exactly which keys leave us. */
export function searchBody(input: {
  query: string;
  includedType: string | null;
  languageCode: string;
  regionCode: string;
}): Record<string, unknown> {
  return {
    textQuery: input.query,
    ...(input.includedType ? { includedType: input.includedType, strictTypeFiltering: true } : {}),
    languageCode: input.languageCode,
    regionCode: input.regionCode,
    pageSize: 10,
  };
}

/** The language to ask Google for: the caller's own locale, by its language. */
export function languageFor(locale: string | null | undefined): string {
  return (locale ?? "en").toLowerCase().startsWith("fr") ? "fr" : "en";
}
