/**
 * assurance-start — begin an age-assurance attempt.
 *
 * Rule 12: no biometric capture without jurisdiction-valid consent recorded FIRST.
 * Rule 14: this is one of the few endpoints an UNVERIFIED user may call.
 * Rule 45: the policy version in force is recorded on the consent and the result.
 *
 * NO VENDOR. Runs against the stub in dev and staging (M0 C3).
 */

import {
  type Caller,
  type Db,
  Errors,
  json,
  resolvePolicy,
  serve,
  serviceClient,
} from "../_shared/domain.ts";
import {
  assertNonBiometricPathAvailable,
  type MethodClass,
  NON_BIOMETRIC_METHODS,
  provider,
} from "../_shared/assurance.ts";
import { log, logError } from "../_shared/log.ts";

interface Body {
  method_class?: string;
  /** Required for biometric methods: the notice the user was shown. */
  notice_ref?: string;
}

serve(
  // An unverified user is exactly who calls this. Progressive onboarding (rule 14).
  { name: "assurance-start", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, _db: Db): Promise<Response> => {
    // Still on the Data API path — see serviceClient() in _shared/domain.ts and
    // CR-032. The `_db` handed in by serve() is the direct connection and is
    // deliberately unused here until this function is migrated.
    const db = serviceClient();
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    if (caller.verificationState === "verified") {
      throw Errors.conflict("already_verified");
    }

    const body = (await req.json().catch(() => ({}))) as Body;
    const methodClass = body.method_class as MethodClass | undefined;
    if (!methodClass) throw Errors.invalid("method_class_required");

    const policy = await resolvePolicy(db, caller.jurisdictionCode);

    // Registration is blocked outside a released jurisdiction (FDD A1).
    if (policy.releaseState === "dev") {
      throw Errors.forbidden();
    }

    // Which methods does this jurisdiction permit? Policy data, never a code conditional.
    const { data: methods, error: methodsError } = await db
      .schema("policy")
      .from("av_methods")
      .select("method_class, requirement")
      .eq("version_id", policy.policyId)
      .in("requirement", ["required", "permitted"]);

    if (methodsError) throw Errors.internal();

    const permitted = (methods ?? []).map((m) => m.method_class as MethodClass);

    // M0 C4, blocking: a non-biometric path must exist. Checked per request because the
    // permitted set is data and can change under us.
    assertNonBiometricPathAvailable(permitted, caller.jurisdictionCode);

    if (!permitted.includes(methodClass)) {
      throw Errors.forbidden();
    }

    const isBiometric = !NON_BIOMETRIC_METHODS.has(methodClass);

    // Rule 12: consent is recorded BEFORE capture starts, not alongside it. If the
    // provider call then fails, we have an un-acted-upon consent record, which is the
    // safe direction to fail in.
    if (isBiometric) {
      if (!body.notice_ref) throw Errors.invalid("notice_ref_required_for_biometric");

      const { error: consentError } = await db.schema("app").from("assurance_consents")
        .insert({
          user_id: caller.userId,
          method_class: methodClass,
          jurisdiction_code: caller.jurisdictionCode,
          policy_id: policy.policyId,
          policy_version: policy.policyVersion,
          notice_ref: body.notice_ref,
          notice_locale: caller.locale,
        });
      if (consentError) throw Errors.internal();

      await db.schema("app").rpc("audit_write", {
        p_event_type: "assurance.consent_granted",
        p_subject_type: "user",
        p_subject_id: caller.userId,
        p_actor_type: "user",
        p_actor_id: caller.userId,
        p_after: { method_class: methodClass, notice_ref: body.notice_ref },
        p_policy_id: policy.policyId,
        p_policy_version: policy.policyVersion,
        p_correlation_id: caller.correlationId,
      });
    }

    const started = await provider().start({
      userRef: caller.userId,
      methodClass,
      jurisdictionCode: caller.jurisdictionCode,
      locale: caller.locale as "en-CA" | "en-US" | "fr-CA",
      ageFloor: policy.ageFloor,
      correlationId: caller.correlationId,
    });

    // Record the provider reference against THIS user before anything else can arrive.
    // Without this mapping the callback would have to guess which user an outcome belongs
    // to, which under concurrency means verifying the wrong person.
    const { error: attemptError } = await db.schema("app").rpc("open_assurance_attempt", {
      p_user_id: caller.userId,
      p_provider_ref: started.providerRef,
      p_method_class: methodClass,
    });
    if (attemptError) {
      logError("assurance.attempt_open_failed", attemptError, {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
      });
      throw Errors.internal();
    }

    await db.schema("app").rpc("set_verification_state", {
      p_user_id: caller.userId,
      p_new_state: "pending",
      p_actor_type: "service",
      p_policy_id: policy.policyId,
      p_policy_version: policy.policyVersion,
      p_reason: "assurance attempt started",
      p_correlation_id: caller.correlationId,
    });

    log.info("assurance.started", {
      user_id: caller.userId,
      method_class: methodClass,
      jurisdiction_code: caller.jurisdictionCode,
      policy_version: policy.policyVersion,
      correlation_id: caller.correlationId,
    });

    // The provider ref is NOT returned to the client: it is a server-side handle used to
    // request destruction, and a client that holds it can correlate attempts.
    return json({
      status: "started",
      redirect_url: started.redirectUrl ?? null,
      method_class: methodClass,
    });
  },
);
