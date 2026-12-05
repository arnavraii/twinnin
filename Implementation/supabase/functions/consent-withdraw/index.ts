/**
 * consent-withdraw — withdraw biometric assurance consent.
 *
 * Spec: FDD E5, rule 12. BIPA, CUBI and Law 25 all require withdrawal to be possible.
 *
 * Deliberately NOT gated on verification (`requiresAgeEligibility: false`): a user whose
 * verification is about to be revoked by this very call must be able to make it, and so
 * must a user mid-attempt. Gating withdrawal on being verified would make the right
 * conditional on the state the right affects.
 */

import { type Caller, type Db, Errors, json, serve, serviceClient } from "../_shared/domain.ts";
import { log, logError } from "../_shared/log.ts";

const BIOMETRIC_METHODS = new Set(["biometric_estimation", "biometric_match"]);

interface Body {
  method_class?: string;
}

serve(
  { name: "consent-withdraw", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, _db: Db): Promise<Response> => {
    // Still on the Data API path — see serviceClient() and CR-032.
    const db = serviceClient();
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const body = (await req.json().catch(() => ({}))) as Body;
    const methodClass = body.method_class;
    if (!methodClass || !BIOMETRIC_METHODS.has(methodClass)) {
      throw Errors.invalid("biometric_method_class_required");
    }

    const { data, error } = await db.schema("app").rpc("withdraw_assurance_consent", {
      p_user_id: caller.userId,
      p_method_class: methodClass,
      p_actor_type: "user",
      p_actor_id: caller.userId,
      p_correlation_id: caller.correlationId,
    });

    if (error) {
      logError("consent.withdraw_failed", error, {
        user_id: caller.userId,
        method_class: methodClass,
        correlation_id: caller.correlationId,
      });
      // A failed withdrawal is a compliance event, not a routine error.
      throw Errors.internal();
    }

    const withdrawn = typeof data === "number" ? data : 0;

    // Read back the resulting state rather than predicting it: whether withdrawal revokes
    // verification is jurisdictional policy, and the client must be told the truth about
    // what just happened to its own access.
    const { data: after } = await db
      .schema("app")
      .from("users")
      .select("verification_state")
      .eq("id", caller.userId)
      .maybeSingle();

    log.info("consent.withdrawn", {
      user_id: caller.userId,
      method_class: methodClass,
      count: withdrawn,
      verification_state: after?.verification_state ?? "unknown",
      correlation_id: caller.correlationId,
    });

    return json({
      withdrawn,
      verification_state: after?.verification_state ?? null,
      // Stated plainly, because the consequence is significant and the user is entitled
      // to know it followed from their own action.
      verification_revoked: after?.verification_state !== "verified",
    });
  },
);
