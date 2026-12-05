/**
 * region_test.ts — CR-053 (approved 2026-11-19). The client may now RETRY a
 * `503 region_not_pinned` on a short list of safe endpoints; that makes it more
 * important, not less, that the server guard itself still refuses out of region.
 * A retry is only safe because the refusal happens before anything is done.
 *
 * Paired controls (rule 74): the pinned region passes, so a guard that refused
 * everything could not satisfy the out-of-region cases.
 */

import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { assertRegionPinned, DomainError } from "./domain.ts";

function withRegion(value: string | undefined, fn: () => void) {
  const before = Deno.env.get("SB_REGION");
  if (value === undefined) Deno.env.delete("SB_REGION");
  else Deno.env.set("SB_REGION", value);
  try {
    fn();
  } finally {
    if (before === undefined) Deno.env.delete("SB_REGION");
    else Deno.env.set("SB_REGION", before);
  }
}

Deno.test("the pinned region is served (positive control)", () => {
  withRegion("ca-central-1", () => assertRegionPinned("games-round"));
});

Deno.test("any other region is refused with the one 503 the client may retry", () => {
  for (const region of ["us-east-1", "eu-west-2", "ap-southeast-1", "ca-central-2"]) {
    withRegion(region, () => {
      const e = assertThrows(() => assertRegionPinned("games-round"), DomainError);
      assertEquals(e.code, "region_not_pinned");
      assertEquals(e.status, 503);
    });
  }
});

Deno.test("serve() checks the region BEFORE anything else runs", async () => {
  // The retry is safe only if a refused request did nothing. In serve(), the
  // guard must precede authentication, the database and the handler.
  const src = await Deno.readTextFile(new URL("./domain.ts", import.meta.url));
  const body = src.slice(src.indexOf("export function serve("));
  const guard = body.indexOf("assertRegionPinned(");
  for (const later of ["authenticate", "withDb", "handler("]) {
    const at = body.indexOf(later);
    if (at >= 0) assertEquals(guard < at, true, `region guard must precede ${later}`);
  }
  assertEquals(guard > 0, true, "serve() calls the region guard");
});
