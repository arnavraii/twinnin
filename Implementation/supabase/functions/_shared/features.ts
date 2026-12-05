/**
 * features.ts — R-1 (M11-G decision 4). Whether a whole feature is offered in this environment.
 *
 * Availability is POLICY DATA (`policy.feature_availability`, read through `app.feature_available`), never an
 * environment variable and never a conditional on the environment's name (rule 7). An unknown feature is unavailable.
 * A refusal is a 403 with a stable code — never the 5xx a missing provider used to produce.
 */

import { type Db, DomainError } from "./domain.ts";

export async function featureAvailable(db: Db, feature: string): Promise<boolean> {
  const rows = await db.callFn("app.feature_available", { p_feature: feature }) as Array<
    { feature_available: boolean }
  >;
  return rows[0]?.feature_available === true;
}

/** Refuses the request when calls are switched off. Ending a call is NEVER guarded by this. */
export async function requireCallsAvailable(db: Db): Promise<void> {
  if (!(await featureAvailable(db, "calls"))) {
    throw new DomainError("calls_unavailable", 403);
  }
}
