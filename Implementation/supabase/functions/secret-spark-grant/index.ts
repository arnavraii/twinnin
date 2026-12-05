/**
 * secret-spark-grant — the OWNER shares their APPROVED Secret Spark with ONE connection whose chat is unlocked
 * (mutual Keep Talking). Off by default; never triggered by a match, a game, a purchase or a subscription (README §5).
 * `app.grant_secret_spark` checks everything; this endpoint only names the outcome.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { log } from "../_shared/log.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

serve(
  { name: "secret-spark-grant", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const body = (await req.json().catch(() => ({}))) as { connection_id?: string };
    if (typeof body.connection_id !== "string" || !UUID.test(body.connection_id)) throw Errors.invalid("connection_id_required");
    try {
      await db.query(`select app.grant_secret_spark($1::uuid, $2::uuid)`, [caller.userId, body.connection_id]);
    } catch (err) {
      if ((err as { code?: string })?.code === "55000") {
        const msg = String((err as { message?: string })?.message ?? "");
        // Only two answers: the IMAGE is not approved yet, or this connection cannot be shared with. Never why.
        throw new DomainError(msg.includes("not_approved") ? "not_approved" : "not_shareable", 409);
      }
      throw err;
    }
    log.info("secret_spark.granted", { user_id: caller.userId, correlation_id: caller.correlationId, connection_id: body.connection_id });
    return json({ shared: true });
  },
);
