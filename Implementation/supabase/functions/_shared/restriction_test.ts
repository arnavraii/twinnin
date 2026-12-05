/**
 * restriction_test.ts — M11-A. Every consumer endpoint is classified for the account-restriction
 * check, and the classification only names the approved restrictable capabilities.
 *
 * `serve()` refuses an unlisted endpoint at runtime (fail closed); this test refuses it at build
 * time, so the first sign of an unclassified endpoint is a red CI run, not a broken screen.
 */

import { assert, assertEquals } from "jsr:@std/assert@1";
import { RESTRICTION_TARGETS } from "./restriction.ts";

const FUNCTIONS = new URL("../", import.meta.url);

// The approved CR-047 matrix, rows 1–5 and 7–9 (policy.restriction_capabilities, 0085).
const RESTRICTABLE = new Set([
  "discovery.participate",
  "play.participate",
  "connection.basic_messaging",
  "call.participate",
  "dates.participate",
  "profile.edit",
]);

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
    // Only the CONSUMER wrapper; operator, public, job and unprovisioned wrappers are separate.
    if (!/^serve\(/m.test(src)) continue;
    // Line comments may sit between `serve(` and its options (assurance-start has one).
    const m = src.match(/serve\(\s*(?:\/\/[^\n]*\n\s*)*\{[^}]*name:\s*"([a-z0-9-]+)"/);
    assert(m, `${entry.name}: serve() without a literal name`);
    names.push(m[1]);
  }
  return names;
}

Deno.test("every consumer endpoint is classified for the restriction check", () => {
  const names = serveEndpoints();
  assert(names.length > 50, `positive control: the scan found ${names.length} endpoints`);
  const missing = names.filter((n) => !(n in RESTRICTION_TARGETS));
  assertEquals(missing, [], "unclassified endpoints would be refused in production");
});

Deno.test("no stale entries, and only approved capabilities are named", () => {
  const names = new Set(serveEndpoints());
  const stale = Object.keys(RESTRICTION_TARGETS).filter((k) => !names.has(k));
  assertEquals(stale, []);
  for (const [k, v] of Object.entries(RESTRICTION_TARGETS)) {
    if (v !== null) {
      assert(RESTRICTABLE.has(v), `${k} names ${v}, which the matrix does not restrict`);
    }
  }
});

Deno.test("protected paths are never refused (CR-047 rows 10–14)", () => {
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
    assertEquals(RESTRICTION_TARGETS[k], null, k);
  }
});

// CR-055. A suspended jurisdiction is refused BEFORE the restriction gate, as `jurisdiction_unavailable`, so it is
// never presented as an account restriction (no SF-09). Protected endpoints (capability null) are never asked.
Deno.test("serve() asks the jurisdiction gate first, and it never touches a protected endpoint", () => {
  const src = Deno.readTextFileSync(new URL("./domain.ts", import.meta.url));
  const j = src.indexOf("await requireJurisdictionAvailable(opts.name, caller);");
  const r = src.indexOf("await requireNotRestricted(opts.name, caller);");
  assert(j > 0 && r > 0, "positive control: both gates are present in serve()");
  assert(j < r, "the jurisdiction gate must run before the restriction gate");
  const fn = src.slice(src.indexOf("export async function requireJurisdictionAvailable"));
  const body = fn.slice(0, fn.indexOf("\n}\n"));
  assert(
    body.includes("RESTRICTION_TARGETS[name] === null) return;"),
    "protected endpoints pass untouched",
  );
  assert(
    body.includes('"jurisdiction_unavailable", 403'),
    "the refusal is jurisdiction_unavailable, not account_restricted",
  );
  assert(!body.includes("account_restricted"));
});
