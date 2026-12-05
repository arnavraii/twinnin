/**
 * jurisdiction-resolve — CR-035. The pre-auth half of account creation.
 *
 * D-UX-02 and FDD B1 put jurisdiction resolution BEFORE account creation, so this runs
 * with no session and no identity. That makes it the most exposed endpoint in the
 * product, and it is built accordingly:
 *
 *   * It reads `app.public_jurisdiction`, an approved projection of a display name and
 *     two booleans. **`policy` is internal at any grant level** (rule 73) — the release
 *     state, the gate count, the approver and the policy version are not returned, and a
 *     client that could read them would learn our launch plan.
 *   * It answers only about a jurisdiction the caller names. There is no listing, because
 *     a public list of where registration is open is a launch schedule.
 *   * It decides nothing. It reports whether registration is available and signs that
 *     result so `account-provision` can verify it server-side. The token grants nothing
 *     on its own (see `_shared/jurisdiction_token.ts`).
 *
 * **It does not create anything.** An unknown jurisdiction and a closed one are both
 * ordinary answers, not errors — a caller learning that registration is closed in Yukon
 * is the product working, and it is the same thing the sign-up screen has to say.
 */

import { Errors, json, servePublic } from "../_shared/domain.ts";
import { issueJurisdictionToken } from "../_shared/jurisdiction_token.ts";
import { log } from "../_shared/log.ts";

interface Body {
  /** ISO 3166-2, e.g. "CA-ON". Declared by the client; never trusted as evidence. */
  jurisdiction_code?: string;
}

interface PublicJurisdiction {
  code: string;
  display_name_en: string;
  display_name_fr: string;
  registration_open: boolean;
}

servePublic({ name: "jurisdiction-resolve" }, async (req, correlationId, db) => {
  if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

  const body = (await req.json().catch(() => ({}))) as Body;
  const code = body.jurisdiction_code;

  // Shape-checked before it reaches the database, so a malformed value is a 400 rather
  // than a query. The registry's own constraint has the same pattern.
  if (typeof code !== "string" || !/^(CA|US)-[A-Z]{2}$/.test(code)) {
    throw Errors.invalid("jurisdiction_code_required");
  }

  const rows = await db.callFn("app.public_jurisdiction", { p_code: code }) as PublicJurisdiction[];

  // An unrecognised code resolves to "not available", never to a default (rule 67). The
  // response shape is identical to a known-but-closed jurisdiction, so this endpoint
  // cannot be used to enumerate which codes exist.
  if (rows.length === 0 || !rows[0].registration_open) {
    log.info("jurisdiction.resolved", {
      function: "jurisdiction-resolve",
      jurisdiction_code: code,
      correlation_id: correlationId,
      available: false,
    });
    return json({ jurisdiction_code: code, registration_available: false });
  }

  const row = rows[0];
  log.info("jurisdiction.resolved", {
    function: "jurisdiction-resolve",
    jurisdiction_code: code,
    correlation_id: correlationId,
    available: true,
  });

  return json({
    jurisdiction_code: row.code,
    registration_available: true,
    display_name_en: row.display_name_en,
    display_name_fr: row.display_name_fr,
    // The server-verifiable result. Short-lived, signed here, checked by
    // account-provision, and useless to anyone on its own.
    resolution: await issueJurisdictionToken(row.code),
  });
});
