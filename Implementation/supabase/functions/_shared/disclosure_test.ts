/**
 * disclosure_test.ts — timing and disclosure-leak tests.
 *
 * TDD E2 requires these to be "verified by test, not by inspection".
 */

import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  collapseErrorCode,
  constantShape,
  constantShapeResponse,
  withTimingFloor,
} from "./disclosure.ts";

Deno.test("payload size does not vary with the state being reported", async () => {
  const ok = await constantShapeResponse("ok").text();
  const unavailable = await constantShapeResponse("unavailable").text();

  assertEquals(
    ok.length,
    unavailable.length,
    "a length difference is the easiest side channel to exploit",
  );
});

Deno.test("status code does not vary with the state being reported", () => {
  assertEquals(constantShapeResponse("ok").status, 200);
  assertEquals(constantShapeResponse("unavailable").status, 200);
});

Deno.test("header set does not vary with the state being reported", () => {
  const a = [...constantShapeResponse("ok").headers.keys()].sort();
  const b = [...constantShapeResponse("unavailable").headers.keys()].sort();
  assertEquals(a, b);
});

Deno.test("responses are not cacheable: a cache entry is itself a disclosure", () => {
  assertEquals(constantShapeResponse("ok").headers.get("cache-control"), "no-store");
});

Deno.test("the body carries no field that differs between states", () => {
  const ok = constantShape("ok");
  const un = constantShape("unavailable");
  assertEquals(Object.keys(ok).sort(), Object.keys(un).sort());
  // Only the opaque outcome differs, and it is the same for every state it covers.
  assertEquals(ok._pad.length + "ok".length, un._pad.length + "unavailable".length);
});

Deno.test("forbidden and not_found collapse to one external code", () => {
  assertEquals(collapseErrorCode("forbidden"), "unavailable");
  assertEquals(collapseErrorCode("not_found"), "unavailable");
  // Codes that are not an existence disclosure pass through, so real faults stay debuggable.
  assertEquals(collapseErrorCode("not_verified"), "not_verified");
  assertEquals(collapseErrorCode("internal"), "internal");
});

Deno.test("a fast branch is padded up to the timing floor", async () => {
  const started = performance.now();
  const { exceededFloor } = await withTimingFloor(120, async () => {
    await new Promise((r) => setTimeout(r, 5));
    return "fast";
  });
  const elapsed = performance.now() - started;

  assert(elapsed >= 115, `expected the floor to be enforced, took ${elapsed.toFixed(0)}ms`);
  assertEquals(exceededFloor, false);
});

Deno.test("two branches of very different cost become indistinguishable", async () => {
  const time = async (workMs: number) => {
    const t = performance.now();
    await withTimingFloor(140, async () => {
      await new Promise((r) => setTimeout(r, workMs));
    });
    return performance.now() - t;
  };

  const fast = await time(2);
  const slow = await time(90);

  // Within a generous tolerance: the point is that the DIFFERENCE no longer tracks the
  // work, not that the clock is precise.
  assert(
    Math.abs(fast - slow) < 40,
    `branches remain distinguishable: ${fast.toFixed(0)}ms vs ${slow.toFixed(0)}ms`,
  );
});

Deno.test("a branch that exceeds the floor is reported, not hidden", async () => {
  const { exceededFloor } = await withTimingFloor(20, async () => {
    await new Promise((r) => setTimeout(r, 70));
  });
  assert(
    exceededFloor,
    "exceeding the floor must be surfaced: it is a defect to fix, not a floor to raise",
  );
});
