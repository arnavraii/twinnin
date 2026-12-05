/**
 * operator.ts — M10-B. The wrapper for INTERNAL ADMIN endpoints. A named exception, like
 * `serveUnprovisioned`, never an option on the consumer `serve()`.
 *
 * **WHO.** The bearer token is verified by the auth service (`authenticateAuthOnly`), and the
 * verified subject is resolved to an ACTIVE operator by `app.operator_context` on EVERY call —
 * role and permissions come from the server, never from the request. A consumer account is
 * never an operator (0076). The ISSUER is configuration, so production can move operators to
 * a separate identity provider without touching a handler.
 *
 * **WHERE FROM.** The admin tool is a separate web app. CORS answers ONLY its configured
 * origin (`TWINNIN_ADMIN_ORIGIN`); the consumer app never needs CORS and gets none here.
 *
 * **WHAT IS LOGGED.** The operator id, the action, status and timing. Never a narrative, an
 * internal note, a report reason or the people in a report (rule 50).
 */

import {
  assertRegionPinned,
  authenticateAuthOnly,
  type Db,
  domainDb,
  DomainError,
} from "./domain.ts";
import { log, logError } from "./log.ts";

export interface Operator {
  operatorId: string;
  role: string;
  displayName: string;
  permissions: string[];
  correlationId: string;
}

const ISSUER = Deno.env.get("TWINNIN_OPERATOR_ISSUER") ?? "supabase";
const ADMIN_ORIGIN = Deno.env.get("TWINNIN_ADMIN_ORIGIN") ?? "http://127.0.0.1:8787";

function cors(req: Request): Record<string, string> {
  return req.headers.get("Origin") === ADMIN_ORIGIN
    ? {
      "Access-Control-Allow-Origin": ADMIN_ORIGIN,
      "Access-Control-Allow-Headers": "authorization, content-type, apikey, x-region",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Vary": "Origin",
    }
    : {};
}

export function operatorJson(req: Request, body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", "cache-control": "no-store", ...cors(req) },
  });
}

export function serveOperator(
  opts: { name: string },
  handler: (req: Request, op: Operator, db: Db) => Promise<Response>,
): void {
  Deno.serve(async (req: Request) => {
    if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors(req) });
    const started = Date.now();
    let op: Operator | null = null;
    try {
      assertRegionPinned(opts.name);
      const identity = await authenticateAuthOnly(req);
      const rows = await domainDb.callFn<{
        operator_id: string;
        role: string;
        display_name: string;
        permissions: string[];
      }>("app.operator_context", { p_auth_subject: identity.authUserId, p_issuer: ISSUER })
        .catch(() => []);
      if (!rows[0]) throw new DomainError("not_an_operator", 403);
      op = {
        operatorId: rows[0].operator_id,
        role: rows[0].role,
        displayName: rows[0].display_name,
        permissions: rows[0].permissions,
        correlationId: identity.correlationId,
      };
      const res = await handler(req, op, domainDb);
      log.info("admin.request_completed", {
        function: opts.name,
        status: res.status,
        duration_ms: Date.now() - started,
        correlation_id: op.correlationId,
        operator_id: op.operatorId,
      });
      return res;
    } catch (err) {
      const de = err instanceof DomainError ? err : new DomainError("internal", 500);
      if (!(err instanceof DomainError)) {
        logError("admin.request_unhandled", err, {
          function: opts.name,
          correlation_id: op?.correlationId,
        });
      } else {
        log.warn("admin.request_rejected", {
          function: opts.name,
          error_code: de.code,
          status: de.status,
          correlation_id: op?.correlationId,
          operator_id: op?.operatorId,
        });
      }
      return operatorJson(req, { error: de.code }, de.status);
    }
  });
}
