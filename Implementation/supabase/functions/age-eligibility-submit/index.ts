/**
 * age-eligibility-submit — the standard MVP onboarding path (CR-027).
 *
 * Declared date of birth, plus a platform age signal where the client could obtain one.
 * The SERVER evaluates eligibility against jurisdiction policy; the client never does.
 *
 * Gated on nothing, deliberately: a user with no eligibility determination is exactly who
 * calls this. It is the endpoint that makes someone eligible.
 *
 * No biometric method is involved, in any jurisdiction (CR-027 decision A).
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log, logError } from "../_shared/log.ts";

/** What the client may report. It reports; it does not interpret. */
interface Body {
  /** ISO date. The client must not pre-compute an age. */
  declared_dob?: string;
  platform_signal?: {
    /** "apple_declared_age_range" | "google_play_age_signals" */
    source?: string;
    /** e.g. "declared_age_range", "age_range" */
    type?: string;
    /** "available" | "unavailable" | "unsupported" | "not_requested" */
    availability?: string;
    /**
     * Whether the platform asserted the account holder meets the jurisdiction minimum.
     * Null or absent when the platform returned no usable assertion.
     */
    meets_minimum?: boolean | null;
    /**
     * The returned band, passed through verbatim. The SERVER decides whether it may be
     * stored: Google Play's terms prohibit long-term storage of age data, so it is
     * persisted only where policy permits (CR-027 decision D, "where permitted").
     */
    value?: string | null;
  };
}

const SOURCES = new Set([
  "apple_declared_age_range",
  "google_play_age_signals",
  "none",
]);
const AVAILABILITY = new Set(["available", "unavailable", "unsupported", "not_requested"]);

serve(
  { name: "age-eligibility-submit", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const body = (await req.json().catch(() => ({}))) as Body;

    if (!body.declared_dob || !/^\d{4}-\d{2}-\d{2}$/.test(body.declared_dob)) {
      throw Errors.invalid("declared_dob_required_iso_date");
    }

    const sig = body.platform_signal ?? {};
    const source = sig.source ?? "none";
    const availability = sig.availability ?? "not_requested";
    if (!SOURCES.has(source)) throw Errors.invalid("unknown_signal_source");
    if (!AVAILABILITY.has(availability)) throw Errors.invalid("unknown_signal_availability");

    /**
     * A signal is TRUSTED only when it names a real platform source and actually returned
     * something. A client claiming `trusted` for itself would be a trivial way to forge a
     * block or an approval, so trust is derived here and never accepted from the body.
     */
    const trusted = source !== "none" && availability === "available";

    let data: unknown = null;
    try {
      data = await db.callFn<Record<string, unknown>>(
        "app.evaluate_age_eligibility",
        {
          p_user_id: caller.userId,
          p_declared_dob: body.declared_dob,
          p_signal_source: source,
          p_signal_type: sig.type ?? null,
          p_signal_available: availability,
          p_signal_meets_min: sig.meets_minimum ?? null,
          p_signal_value: sig.value ?? null,
          p_signal_trusted: trusted,
          p_correlation_id: caller.correlationId,
        },
      ).then((rows) => {
        if (rows.length === 0) return null;
        const first = rows[0] as Record<string, unknown>;
        const keys = Object.keys(first);
        return keys.length === 1 ? first[keys[0]] : first;
      });
    } catch (err) {
      // Fails closed: an unconfigured jurisdiction raises rather than granting eligibility.
      logError("age_eligibility.evaluate_failed", err, {
        user_id: caller.userId,
        jurisdiction_code: caller.jurisdictionCode,
        correlation_id: caller.correlationId,
      });
      throw Errors.noPolicy();
    }

    const state = typeof data === "string" ? data : "unknown";

    log.info("age_eligibility.submitted", {
      user_id: caller.userId,
      jurisdiction_code: caller.jurisdictionCode,
      outcome: state,
      // The declared DOB and the returned band are NEVER logged (rule 50).
      correlation_id: caller.correlationId,
    });

    return json({
      age_eligibility_state: state,
      // Stated plainly so the client can route, without being told why.
      can_interact: state === "eligible",
      additional_verification_required: state === "additional_required",
    });
  },
);
