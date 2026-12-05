/**
 * places_test.ts — M9-B. What leaves us for Google, and what comes back to a client.
 *
 * THREE PROPERTIES THESE DEFEND:
 *
 *   1. NO LOCATION LEAVES US. The search body has exactly the keys it should — no
 *      `locationBias`, no `locationRestriction`, nothing that could carry a coordinate.
 *   2. THE MASKS ARE THE COST CONTROL. Never `*`, and never a rating, review or atmosphere
 *      field — each one would move every request into a dearer SKU for nothing we render.
 *   3. THE KEY NEVER REACHES A CLIENT. It travels in a header; no URL we build carries it,
 *      and the photo URL handed on is Google's own image URL.
 */

import { assert, assertEquals, assertRejects } from "jsr:@std/assert@1";
import {
  DISPLAY_MASK,
  jurisdictionFrom,
  languageFor,
  PlacesClient,
  PlacesError,
  priceBandFrom,
  providerFailure,
  SEARCH_MASK,
  searchBody,
  SELECTION_MASK,
} from "./places.ts";

const KEY = "AIzaTESTTESTTESTTESTTESTTESTTESTTESTabc";
Deno.env.set("TWINNIN_PLACES_API_KEY", KEY);

interface Seen {
  url: string;
  headers: Record<string, string>;
  body: string | null;
}

function fake(responses: Array<{ status: number; json?: unknown }>, seen: Seen[]): typeof fetch {
  let i = 0;
  return ((input: string | URL | Request, init?: RequestInit) => {
    seen.push({
      url: String(input),
      headers: (init?.headers ?? {}) as Record<string, string>,
      body: typeof init?.body === "string" ? init.body : null,
    });
    const r = responses[Math.min(i++, responses.length - 1)];
    return Promise.resolve(
      new Response(r.json === undefined ? null : JSON.stringify(r.json), { status: r.status }),
    );
  }) as typeof fetch;
}

// ------------------------------------------------------------------ 1. no location
Deno.test("the search body carries an area name and nothing that could be a location", () => {
  const b = searchBody({
    query: "bars in Downtown Toronto, ON",
    includedType: "bar",
    languageCode: "en",
    regionCode: "CA",
  });
  assertEquals(
    Object.keys(b).sort(),
    ["includedType", "languageCode", "pageSize", "regionCode", "strictTypeFiltering", "textQuery"],
  );
  const text = JSON.stringify(b);
  for (
    const forbidden of ["location", "latitude", "longitude", "lat", "lng", "circle", "rectangle"]
  ) {
    assert(!text.toLowerCase().includes(`"${forbidden}`), `${forbidden} must never be sent`);
  }
});

Deno.test("a category with no provider type sends words alone", () => {
  const b = searchBody({
    query: "things to do in Beltline, Calgary, AB",
    includedType: null,
    languageCode: "fr",
    regionCode: "CA",
  });
  assert(!("includedType" in b));
  assert(!("strictTypeFiltering" in b));
});

// ------------------------------------------------------------------ 2. masks
Deno.test("no mask is a wildcard, and none asks for ratings, reviews or atmosphere", () => {
  for (const mask of [SEARCH_MASK, SELECTION_MASK, DISPLAY_MASK, `${DISPLAY_MASK},photos`]) {
    assert(!mask.includes("*"), `wildcard in ${mask}`);
    for (const field of mask.split(",")) {
      const f = field.replace(/^places\./, "");
      assert(
        !/^(rating|userRatingCount|reviews|editorialSummary|generativeSummary|reviewSummary|serves|takeout|delivery|dineIn|reservable|goodFor|allows|outdoorSeating|liveMusic|menuFor)/
          .test(f),
        `${f} is not rendered and would raise the SKU`,
      );
    }
  }
});

Deno.test("search asks only for what the list renders and the domain filters with", () => {
  assertEquals(
    SEARCH_MASK.split(",").sort(),
    [
      "places.addressComponents",
      "places.displayName",
      "places.formattedAddress",
      "places.id",
      "places.types",
    ],
  );
});

Deno.test("selection asks only for where the venue is and what kind of place it is", () => {
  // ESSENTIALS: addressComponents and types are both Place Details Essentials.
  assertEquals(SELECTION_MASK.split(",").sort(), ["addressComponents", "id", "types"]);
});

// ------------------------------------------------------------------ 3. the key
Deno.test("the key travels in a header and never in a URL", async () => {
  const seen: Seen[] = [];
  const client = new PlacesClient(fake([{ status: 200, json: { places: [] } }], seen));
  await client.search({
    query: "cafes in X",
    includedType: "cafe",
    languageCode: "en",
    regionCode: "CA",
  });
  assertEquals(seen[0].headers["X-Goog-Api-Key"], KEY);
  assert(!seen[0].url.includes(KEY));
  assert(!seen[0].url.includes("key="));
  assertEquals(seen[0].headers["X-Goog-FieldMask"], SEARCH_MASK);
});

Deno.test("the photo handed on is Google's image URL, fetched here, carrying no key", async () => {
  const seen: Seen[] = [];
  const client = new PlacesClient(fake([
    {
      status: 200,
      json: {
        id: "ChIJabc",
        displayName: { text: "Bar Raval" },
        photos: [{
          name: "places/ChIJabc/photos/P1",
          authorAttributions: [{
            displayName: "A. Photographer",
            uri: "//maps.google.com/maps/contrib/1",
          }],
          googleMapsUri: "https://www.google.com/maps/place//data=photo",
        }],
      },
    },
    {
      status: 200,
      json: {
        name: "places/ChIJabc/photos/P1/media",
        photoUri: "https://lh3.googleusercontent.com/p/abc=s1200",
      },
    },
  ], seen));

  const d = await client.display("ChIJabc", "en", true);
  assertEquals(d.photo?.uri, "https://lh3.googleusercontent.com/p/abc=s1200");
  assert(!JSON.stringify(d).includes(KEY), "nothing returned to a client carries the key");
  // The media request asked Google NOT to redirect, so the URL could be handed on.
  assert(seen[1].url.includes("skipHttpRedirect=true"));
  assert(!seen[1].url.includes("key="));
  // THE AUTHOR ATTRIBUTION SURVIVES, made absolute so the https-only launcher accepts it.
  assertEquals(d.photo?.authors, [{
    name: "A. Photographer",
    uri: "https://maps.google.com/maps/contrib/1",
  }]);
  assertEquals(d.photo?.googleMapsUri, "https://www.google.com/maps/place//data=photo");
});

Deno.test("a photo that cannot be fetched is no photo, not a failed option", async () => {
  const seen: Seen[] = [];
  const client = new PlacesClient(fake([
    { status: 200, json: { id: "ChIJabc", photos: [{ name: "places/ChIJabc/photos/P1" }] } },
    { status: 500 },
  ], seen));
  const d = await client.display("ChIJabc", "en", true);
  assertEquals(d.photo, null);
});

Deno.test("no photo is requested unless the surface asked for one", async () => {
  const seen: Seen[] = [];
  const client = new PlacesClient(fake([{ status: 200, json: { id: "ChIJabc" } }], seen));
  await client.display("ChIJabc", "en", false);
  assertEquals(seen.length, 1);
  assert(!seen[0].headers["X-Goog-FieldMask"].includes("photos"));
});

// ------------------------------------------------------------------ mapping
Deno.test("jurisdiction is derived from country and first-level region", () => {
  assertEquals(
    jurisdictionFrom([
      { shortText: "ON", types: ["administrative_area_level_1", "political"] },
      { shortText: "CA", types: ["country", "political"] },
    ]),
    "CA-ON",
  );
  assertEquals(jurisdictionFrom([{ shortText: "US", types: ["country"] }]), null);
  assertEquals(jurisdictionFrom(undefined), null);
  // A malformed component is no jurisdiction rather than a guessed one.
  assertEquals(
    jurisdictionFrom([
      { shortText: "Québec", types: ["administrative_area_level_1"] },
      { shortText: "CA", types: ["country"] },
    ]),
    null,
  );
});

Deno.test("price level maps to our band, and free or unspecified is no band", () => {
  assertEquals(priceBandFrom("PRICE_LEVEL_INEXPENSIVE"), 1);
  assertEquals(priceBandFrom("PRICE_LEVEL_VERY_EXPENSIVE"), 4);
  assertEquals(priceBandFrom("PRICE_LEVEL_FREE"), null);
  assertEquals(priceBandFrom(undefined), null);
});

Deno.test("a non-https website is not passed on", async () => {
  const client = new PlacesClient(
    fake([{ status: 200, json: { id: "x", websiteUri: "http://bar.example" } }], []),
  );
  assertEquals((await client.display("x", "en", false)).websiteUrl, null);
});

Deno.test("the language asked for is the caller's own", () => {
  assertEquals(languageFor("fr-CA"), "fr");
  assertEquals(languageFor("en-US"), "en");
  assertEquals(languageFor(null), "en");
});

// ------------------------------------------------------------------ failures
Deno.test("a vanished place is stale, a 429 is quota, and the rest is unavailable", async () => {
  for (
    const [status, kind] of [[404, "not_found"], [429, "quota"], [500, "unavailable"]] as const
  ) {
    const client = new PlacesClient(fake([{ status }], []));
    const err = await assertRejects(() => client.selection("ChIJabc"), PlacesError);
    assertEquals(err.kind, kind);
  }
  assertEquals(providerFailure(new PlacesError("timeout")).code, "venue_provider_timeout");
  assertEquals(providerFailure(new PlacesError("not_found")).status, 404);
  assertEquals(providerFailure(new Error("x")).code, "venue_provider_unavailable");
});

Deno.test("no key configured is a refusal, not an unauthenticated call", async () => {
  Deno.env.delete("TWINNIN_PLACES_API_KEY");
  try {
    const seen: Seen[] = [];
    const client = new PlacesClient(fake([{ status: 200, json: {} }], seen));
    const err = await assertRejects(() => client.selection("ChIJabc"), PlacesError);
    assertEquals(err.kind, "unconfigured");
    assertEquals(seen.length, 0, "nothing was sent");
  } finally {
    Deno.env.set("TWINNIN_PLACES_API_KEY", KEY);
  }
});

// ------------------------------------------------------------------ not a proxy
Deno.test("no input can steer the client to another URL, method or mask", async () => {
  // THE BACKEND IS NOT A GOOGLE PROXY. Whatever a caller manages to get into a place ID or
  // a photo name, the request stays one of four fixed shapes, with a mask from a constant.
  const SHAPES = [
    /^https:\/\/places\.googleapis\.com\/v1\/places:searchText$/,
    /^https:\/\/places\.googleapis\.com\/v1\/places\/[^/?#]+(\?languageCode=[a-z]+)?$/,
    /^https:\/\/places\.googleapis\.com\/v1\/places\/[^?#]+\/photos\/[^?#]+\/media\?maxWidthPx=1200&skipHttpRedirect=true$/,
  ];
  const hostile = [
    "../../v1/places:autocomplete",
    "x?key=steal&fields=*",
    "https://evil.example/",
    "ChIJ%2F..%2Fplaces:searchNearby",
    "a/b/c",
  ];
  const seen: Seen[] = [];
  const client = new PlacesClient(fake([{ status: 200, json: { id: "x", places: [] } }], seen));
  await client.search({
    query: "bars in X",
    includedType: "bar",
    languageCode: "en",
    regionCode: "CA",
  });
  for (const id of hostile) {
    await client.selection(id).catch(() => {});
    await client.display(id, "en", false).catch(() => {});
  }
  for (const s of seen) {
    assert(SHAPES.some((re) => re.test(s.url)), `unexpected request shape: ${s.url}`);
    assert(!s.url.includes("key="), "no key in a URL");
    const mask = s.headers["X-Goog-FieldMask"];
    assert(
      [SEARCH_MASK, SELECTION_MASK, DISPLAY_MASK, `${DISPLAY_MASK},photos`].includes(mask),
      `a mask that is not one of the constants: ${mask}`,
    );
  }
});

Deno.test("a photo name that is not Google's shape is never requested", async () => {
  const seen: Seen[] = [];
  const client = new PlacesClient(fake([
    { status: 200, json: { id: "x", photos: [{ name: "https://evil.example/steal" }] } },
  ], seen));
  const d = await client.display("x", "en", true);
  assertEquals(d.photo, null);
  assertEquals(seen.length, 1, "only the details call — no media request was made");
});
