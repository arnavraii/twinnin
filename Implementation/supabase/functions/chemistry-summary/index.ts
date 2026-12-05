/**
 * chemistry-summary — the per-dimension chemistry result for a pair, as the SERVER
 * permits it to be rendered.
 *
 * **The client reads `presentation` and never infers eligibility** (rule 77). The response
 * therefore carries the server's decision and the basis for it, and deliberately does NOT
 * carry the raw evidence counts a client could use to compute its own verdict:
 * `relevant_responses` and `evidence_eligibility` are the engine's internals, and a client
 * holding them would eventually use them.
 *
 * In the `unavailable` state there is no value and none is sent — no band, no numeral, no
 * zero, no interpolation, no carry-forward (rule 31). **No relevant evidence is NOT zero
 * compatibility**, and `unavailable_reason` says which of the three it is:
 * `insufficient_evidence`, `no_approved_rule` or `no_approved_bands`.
 *
 * D-M4-12 is OPEN, so `app.chemistry_rules` ships EMPTY and every dimension currently
 * resolves to `unavailable` with reason `no_approved_rule`. That is the correct output of
 * a correct engine with no approved rules, and it must not be dressed up: there is no
 * placeholder percentage, no "coming soon" value and no invented band.
 *
 * The PAIR is resolved server-side from the session. A counterparty id in the body would
 * let a caller ask for chemistry against someone they have never played.
 */

import { type Caller, type Db, json, serve } from "../_shared/domain.ts";
import { body, loadSession, requirePost, requireUuid } from "../_shared/game.ts";
import { log, logError } from "../_shared/log.ts";
import { Errors } from "../_shared/domain.ts";

interface Body {
  session_id?: string;
}

interface Row {
  dimension_code: string;
  label_key: string;
  presentation: string;
  unavailable_reason: string | null;
  evidence_eligibility: string;
  relevant_responses: string;
  basis_rounds: number;
  rule_version: number | null;
  band: number | null;
  basis_stated: boolean;
}

serve(
  { name: "chemistry-summary", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const sessionId = requireUuid(b.session_id, "session_id");

    const session = await loadSession(db, caller, sessionId);

    let rows: Row[] = [];
    try {
      rows = await db.callFn<Row>("app.chemistry_presentation", {
        p_user_a: caller.userId,
        p_user_b: session.counterpartyId,
      });
    } catch (err) {
      logError("chemistry.presentation_failed", err, {
        user_id: caller.userId,
        session_id: sessionId,
        correlation_id: caller.correlationId,
      });
      throw Errors.internal();
    }

    log.info("chemistry.presented", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      session_id: sessionId,
      count: rows.length,
    });

    return json({
      dimensions: rows.map((r) => ({
        dimension_code: r.dimension_code,
        // A string key, resolved to copy by the client's own locale bundle. The server
        // never sends rendered band copy, so a band cannot arrive in the wrong language.
        label_key: r.label_key,
        // The ONLY field that decides what renders.
        presentation: r.presentation,
        // Present only when unavailable, and it is a reason — not a value.
        unavailable_reason: r.unavailable_reason,
        // Null unless the server authorised a qualitative band. There is no numeric field
        // in this response at all: no session-level numeric chemistry score exists at MVP
        // without a separately approved rule (rule 36), so there is nothing to carry one.
        band: r.presentation === "qualitative" ? r.band : null,
        // Every displayed value states its basis (rule 31).
        basis_stated: r.basis_stated,
        basis_rounds: r.basis_stated ? r.basis_rounds : null,
        rule_version: r.rule_version,
      })),
    });
  },
);
