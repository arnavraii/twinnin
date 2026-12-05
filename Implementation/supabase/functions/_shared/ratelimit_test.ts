/**
 * ratelimit_test.ts — CR-051 (F1). Every consumer endpoint is classified for throttling, every
 * named bucket exists in the migration's policy rows, and no protected path is ever throttled.
 */

import { assert, assertEquals } from "jsr:@std/assert@1";
import { NEVER_THROTTLED, RATE_BUCKETS } from "./ratelimit.ts";
import { RESTRICTION_TARGETS } from "./restriction.ts";

const FUNCTIONS = new URL("../", import.meta.url);

function serveEndpoints(): string[] {
  const names: string[] = [];
  for (const entry of Deno.readDirSync(FUNCTIONS)) {
    if (!entry.isDirectory || entry.name.startsWith("_")) continue;
    let src: string;
    try {
      src = Deno.readTextFileSync(new URL(`${entry.name}/index.ts`, FUNCTIONS));
    } catch {
      continue;
    }
    if (!/^serve\(/m.test(src)) continue;
    const m = src.match(/serve\(\s*(?:\/\/[^\n]*\n\s*)*\{[^}]*name:\s*"([a-z0-9-]+)"/);
    assert(m, `${entry.name}: serve() without a literal name`);
    names.push(m[1]);
  }
  return names;
}

/** The bucket names seeded by the migration that created policy.rate_limits. */
function seededBuckets(): Set<string> {
  const sql = Deno.readTextFileSync(
    new URL("../../migrations/0087_throttling_and_report_integrity.sql", import.meta.url),
  );
  const seed = sql.slice(sql.indexOf("insert into policy.rate_limits"));
  return new Set([...seed.matchAll(/\('([a-z_]+)',\s+\d+,/g)].map((m) => m[1]));
}

Deno.test("every consumer endpoint is classified for throttling, and nothing stale", () => {
  const names = serveEndpoints();
  assert(names.length > 50, `positive control: the scan found ${names.length} endpoints`);
  assertEquals(names.filter((n) => !(n in RATE_BUCKETS)), [], "unclassified endpoints are refused");
  const set = new Set(names);
  assertEquals(Object.keys(RATE_BUCKETS).filter((k) => !set.has(k)), []);
});

Deno.test("every limited endpoint carries the general ceiling, and only seeded buckets", () => {
  const seeded = seededBuckets();
  assert(seeded.has("general") && seeded.size >= 10, `positive control: ${[...seeded]}`);
  for (const [k, v] of Object.entries(RATE_BUCKETS)) {
    if (v === null) continue;
    assert(v.length > 0, `${k}: an empty list would mean unlimited by accident`);
    assert(v.includes("general"), `${k} lacks the general ceiling`);
    for (const b of v) assert(seeded.has(b), `${k} names ${b}, which no policy row defines`);
  }
});

Deno.test("protected and leaving paths are never throttled", () => {
  for (const k of NEVER_THROTTLED) assertEquals(RATE_BUCKETS[k], null, k);
  // Anything the restriction gate treats as PROTECTED is protected here too.
  for (
    const k of [
      "safety-block",
      "safety-report",
      "safety-resources",
      "dates-checkin",
      "restriction-status",
      "support-cases",
      "consent-withdraw",
    ]
  ) {
    assertEquals(RESTRICTION_TARGETS[k], null, `restriction table: ${k}`);
    assertEquals(RATE_BUCKETS[k], null, `throttle table: ${k}`);
  }
});
