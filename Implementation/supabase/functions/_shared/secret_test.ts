/**
 * secret_test.ts — M11-F F4 / F5. The shared comparison is correct, and every secret-checked
 * endpoint uses it rather than a plain comparison.
 */

import { assert, assertEquals } from "jsr:@std/assert@1";
import { jobRefusal, secretMatches } from "./secret.ts";

Deno.test("secretMatches: equal accepts; any difference, length or absence refuses", async () => {
  assert(await secretMatches("s3cret-value", "s3cret-value"), "positive control");
  assert(!(await secretMatches("s3cret-valuX", "s3cret-value")));
  assert(!(await secretMatches("s3cret", "s3cret-value")));
  assert(!(await secretMatches("", "s3cret-value")));
  assert(!(await secretMatches("", undefined)), "an unconfigured secret refuses even an empty value");
  assert(!(await secretMatches("", "")), "an empty configured secret refuses");
});

Deno.test("jobRefusal is the one opaque shape", async () => {
  const r = jobRefusal();
  assertEquals(r.status, 200);
  assertEquals(await r.json(), { error: "unavailable" });
});

Deno.test("no secret-checked endpoint compares with a plain operator", () => {
  const fns = new URL("../", import.meta.url);
  for (const name of ["jobs-maintenance", "checkins-dispatch", "notifications-dispatch", "assurance-callback"]) {
    const src = Deno.readTextFileSync(new URL(`${name}/index.ts`, fns));
    assert(/secretMatches|jobSecretValid/.test(src), `${name} must use the shared comparison`);
    assert(!/(presented|SECRET)\s*[!=]==/.test(src) && !/[!=]==\s*(JOB|CALLBACK)_SECRET/.test(src),
      `${name} still compares a secret with a plain operator`);
  }
});
