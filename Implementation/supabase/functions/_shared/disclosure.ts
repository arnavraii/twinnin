/**
 * disclosure.ts — constant-shape responses, so a response cannot leak what it withholds.
 *
 * TDD E2 established this for the escalation beat: "no field, status code, payload size
 * or latency difference may disclose a private consent decision. This is verified by
 * test, not by inspection."
 *
 * M4 established the product reason. The escalation beat has no pending state because a
 * visible wait leaks the private answer through its own duration — and the same leak
 * exists in the API. A decline, a not-yet-answered and a never-offered must be
 * indistinguishable from outside.
 *
 * The escalation surface itself is M7. The control lives here from M5 because retrofitting
 * constant-shape responses onto an API that already leaks means changing the contract.
 */

/** Response shapes that must be byte-identical across the states they cover. */
export type OpaqueOutcome = "ok" | "unavailable";

export interface ConstantShapeBody {
  outcome: OpaqueOutcome;
  /** Fixed-length filler keeps the serialised payload size constant. */
  _pad: string;
}

const PAD_TARGET = 256;

/**
 * Builds a body whose serialised length does not vary with the state being reported.
 * Padding is crude and effective: a length difference is the easiest side channel to
 * exploit and the easiest to remove.
 */
export function constantShape(outcome: OpaqueOutcome): ConstantShapeBody {
  const base = JSON.stringify({ outcome, _pad: "" }).length;
  const padLength = Math.max(0, PAD_TARGET - base);
  return { outcome, _pad: " ".repeat(padLength) };
}

export function constantShapeResponse(outcome: OpaqueOutcome): Response {
  const body = JSON.stringify(constantShape(outcome));
  return new Response(body, {
    // One status for every covered state. A 404-versus-403 distinction is a disclosure.
    status: 200,
    headers: {
      "content-type": "application/json",
      "cache-control": "no-store",
    },
  });
}

/**
 * Normalises timing to a fixed floor so the duration of the work does not reveal which
 * branch ran. A floor, not a random jitter: jitter is averaged away over repeated
 * requests, which is exactly what a probing attacker does.
 *
 * The floor must exceed the slowest covered branch, or it does nothing. If a branch
 * exceeds it, that is a defect to fix rather than a floor to raise, because raising it
 * slows every request to the speed of the worst case.
 */
export async function withTimingFloor<T>(
  floorMs: number,
  work: () => Promise<T>,
): Promise<{ value: T; exceededFloor: boolean }> {
  const started = performance.now();
  const value = await work();
  const elapsed = performance.now() - started;
  if (elapsed < floorMs) {
    await new Promise((r) => setTimeout(r, floorMs - elapsed));
  }
  return { value, exceededFloor: elapsed >= floorMs };
}

/**
 * Error codes that must collapse to a single external code, so that "you may not see
 * this" and "this does not exist" are indistinguishable (verified in SQL by suite 070 at
 * the data layer; this is the API-layer equivalent).
 */
const COLLAPSED = new Set(["not_found", "forbidden"]);

export function collapseErrorCode(code: string): string {
  return COLLAPSED.has(code) ? "unavailable" : code;
}
