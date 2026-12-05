/**
 * assurance-callback — process an assurance outcome from the provider.
 *
 * Spec: FDD E5 / TDD E7, rules 12, 44, 46.
 *
 * This endpoint is NOT authenticated as a user: the provider calls it, or a scheduler
 * polls it. It therefore carries its own authentication, and it never trusts the body for
 * anything that matters — the outcome is read back from the provider by reference, not
 * taken from the request.
 *
 * Why that matters: a callback body is attacker-controllable. Accepting `outcome: passed`
 * from a request would make verification forgeable over HTTP, which is rule 42's failure
 * mode with extra steps.
 */

import { assertRegionPinned, Errors, json, serviceClient } from "../_shared/domain.ts";
import { correlationIdFrom, log, logError } from "../_shared/log.ts";
import { provider } from "../_shared/assurance.ts";
import { constantShapeResponse } from "../_shared/disclosure.ts";
import { secretMatches } from "../_shared/secret.ts";

const CALLBACK_SECRET = Deno.env.get("TWINNIN_ASSURANCE_CALLBACK_SECRET");

interface Body {
  provider_ref?: string;
}

Deno.serve(async (req: Request): Promise<Response> => {
  const correlationId = correlationIdFrom(req);

  // This function authenticates by shared secret and so does not go through
  // serve(); the region guard must therefore be called explicitly. Without it the
  // function executes wherever the caller's x-region header says (D-M5-06).
  try {
    assertRegionPinned("assurance-callback");
  } catch {
    return new Response(JSON.stringify({ error: "region_not_pinned" }), {
      status: 503,
      headers: { "content-type": "application/json" },
    });
  }

  try {
    if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

    // Shared-secret authentication. Constant-time comparison: a timing difference here
    // leaks the secret one byte at a time.
    const presented = req.headers.get("x-callback-secret") ?? "";
    if (!(await secretMatches(presented, CALLBACK_SECRET))) {
      log.warn("assurance.callback_unauthenticated", { correlation_id: correlationId });
      // Opaque: never confirm whether the endpoint or the ref exists.
      return constantShapeResponse("unavailable");
    }

    const body = (await req.json().catch(() => ({}))) as Body;
    const providerRef = body.provider_ref;
    if (!providerRef || typeof providerRef !== "string" || providerRef.length > 200) {
      return constantShapeResponse("unavailable");
    }

    const db = serviceClient();

    // Which user does this ref belong to? The ref is server-held and never given to the
    // client, so an attacker cannot supply a ref they were shown.
    // Resolve AND consume the attempt in one statement, so a duplicate delivery cannot
    // be processed twice even if two arrive concurrently. An already-consumed or expired
    // reference yields no row.
    const { data: claimed, error: claimError } = await db
      .schema("app")
      .rpc("consume_assurance_attempt", { p_provider_ref: providerRef });

    if (claimError) {
      logError("assurance.callback_claim_failed", claimError, {
        correlation_id: correlationId,
      });
      throw Errors.internal();
    }

    const attempt = Array.isArray(claimed) ? claimed[0] : claimed;
    if (!attempt?.user_id) {
      // Unknown, already consumed, or expired. All three look identical from outside.
      log.info("assurance.callback_not_claimable", { correlation_id: correlationId });
      return constantShapeResponse("ok");
    }

    const userId = attempt.user_id as string;
    const methodClass = attempt.method_class as string;

    // THE OUTCOME IS READ FROM THE PROVIDER, not from the request body.
    const outcome = await provider().outcome(providerRef);

    const { error: recordError } = await db.schema("app").rpc("record_assurance_result", {
      p_user_id: userId,
      // The method class comes from the recorded attempt, never from the callback body.
      p_method_class: methodClass,
      p_outcome: outcome.outcome,
      p_artefact_custody: outcome.custody,
      p_provider_ref: providerRef,
      p_destroy_due_at: outcome.destroyDueAt?.toISOString() ?? null,
      p_correlation_id: correlationId,
    });

    if (recordError) {
      logError("assurance.callback_record_failed", recordError, {
        correlation_id: correlationId,
        user_id: userId,
      });
      throw Errors.internal();
    }

    log.info("assurance.callback_processed", {
      correlation_id: correlationId,
      user_id: userId,
      outcome: outcome.outcome,
    });

    return constantShapeResponse("ok");
  } catch (err) {
    logError("assurance.callback_unhandled", err, { correlation_id: correlationId });
    // Even a genuine fault returns the opaque shape: an internal-error response on a
    // valid ref and an opaque response on an invalid one would be distinguishable.
    return constantShapeResponse("unavailable");
  }
});
