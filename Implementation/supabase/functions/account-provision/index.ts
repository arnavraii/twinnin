/**
 * account-provision — CR-035. The repair.
 *
 * **This is the only domain endpoint intentionally callable by a valid authenticated Auth
 * user who does not yet have an `app.users` row.** Every other endpoint keeps the
 * precondition, and `serveUnprovisioned` exists for this caller alone.
 *
 * The lifecycle it completes:
 *
 *   jurisdiction resolution -> authentication -> **account-provision** -> domain user
 *     exists -> age eligibility -> interaction eligibility
 *
 * Authentication alone makes nobody interactive, and neither does this. The account it
 * creates has `age_eligibility_state = 'unknown'`, which `app.is_interactive()` reads as
 * not eligible (rule 63). Discovery, matching, games, chat, calls and date plans all stay
 * refused until `age-eligibility-submit` succeeds — proved, not asserted, by
 * `tests/hosted/account_provisioning.sh`.
 *
 * Two identity rules, both structural rather than checked:
 *
 *   * **The user comes from the verified JWT.** There is no `user_id` field in the
 *     request body — not one that is ignored, not one that is validated: none. A caller
 *     cannot provision another Auth identity because there is nowhere to name one
 *     (rule 56).
 *   * **The jurisdiction is not the caller's word.** It arrives as a short-lived
 *     server-signed resolution from `jurisdiction-resolve`, verified here, and then
 *     validated AGAIN in `app.provision_user` against the registry. Two server-side
 *     checks, neither of them the client's claim (CR-035).
 */

import { type Db, Errors, json, serveUnprovisioned } from "../_shared/domain.ts";
import { verifyJurisdictionToken } from "../_shared/jurisdiction_token.ts";
import { log } from "../_shared/log.ts";

interface Body {
  /** The signed result from jurisdiction-resolve. Not a jurisdiction code. */
  resolution?: string;
  /** One of the three shipping locales (rule 9). The server validates it. */
  locale?: string;
}

interface ProvisionRow {
  user_id: string;
  jurisdiction_code: string;
  locale: string;
  age_eligibility_state: string;
  created: boolean;
}

/** PostgreSQL SQLSTATEs raised by app.provision_user, mapped to refusals. */
function mapProvisionError(err: unknown): never {
  const code = (err as { code?: string })?.code;
  const message = String((err as { message?: string })?.message ?? "");

  // `no_data_found` in PL/pgSQL is P0002, not 02000 — the correction preserved with
  // rule 78. Not raised here, but the lookup table is the same one.
  if (code === "23503" || message.includes("jurisdiction_unknown")) {
    throw Errors.invalid("jurisdiction_not_available");
  }
  if (code === "23514" || message.includes("registration_closed")) {
    throw Errors.invalid("jurisdiction_not_available");
  }
  if (message.includes("locale_unsupported")) throw Errors.invalid("locale_unsupported");
  if (message.includes("account_deleted")) throw Errors.conflict("account_deleted");
  throw err;
}

serveUnprovisioned({ name: "account-provision" }, async (req, identity, db: Db) => {
  if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

  const body = (await req.json().catch(() => ({}))) as Body;

  // Forged, tampered, expired, malformed and absent all arrive here as null and leave as
  // one refusal. Telling a caller which it was says which half to work on.
  const claim = await verifyJurisdictionToken(body.resolution);
  if (!claim) throw Errors.invalid("jurisdiction_resolution_invalid");

  const locale = body.locale ?? "en-CA";

  let rows: ProvisionRow[];
  try {
    // CR-061: no invitation. The closed beta is controlled by store distribution, not here.
    rows = await db.callFn("app.provision_user", {
      p_user_id: identity.authUserId,
      p_jurisdiction_code: claim.jurisdictionCode,
      p_locale: locale,
      p_correlation_id: identity.correlationId,
    }) as ProvisionRow[];
  } catch (err) {
    mapProvisionError(err);
  }

  if (rows.length === 0) throw Errors.internal();
  const row = rows[0];

  // CR-027 concept 2, recorded now that a domain user exists to record it against.
  //
  // `app.mark_account_verified` has existed since 0018 and NOTHING EVER CALLED IT —
  // only fixtures did, and `tests/e2e/seed.sh` documents the workaround in its header.
  // That is the same defect as CR-035 one step along: the Auth service confirmed the
  // contact, the domain never learned, and onboarding routed the user back to the
  // contact screen they had just completed, for ever.
  //
  // It sets `account_verified_at` and nothing else. It does not touch
  // `age_eligibility_state`, and this account stays non-interactive (rule 64).
  if (identity.contactConfirmed) {
    await db.callFn("app.mark_account_verified", {
      p_user_id: row.user_id,
      p_correlation_id: identity.correlationId,
    });
  }

  // `created` distinguishes the first call from a retry, and is reported rather than
  // hidden: an idempotent endpoint that cannot say whether it did anything is impossible
  // to verify. It is NOT a different outcome — both are 200, and both return the same
  // account.
  log.info("account.provisioned", {
    function: "account-provision",
    user_id: row.user_id,
    jurisdiction_code: row.jurisdiction_code,
    correlation_id: identity.correlationId,
    created: row.created,
  });

  return json({
    user_id: row.user_id,
    jurisdiction_code: row.jurisdiction_code,
    locale: row.locale,
    // Always `unknown` on a fresh account. Returned so the client routes from the
    // SERVER's answer rather than assuming what provisioning implies (rule 6).
    age_eligibility_state: row.age_eligibility_state,
    created: row.created,
  });
});
