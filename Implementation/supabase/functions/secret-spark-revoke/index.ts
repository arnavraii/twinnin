/**
 * secret-spark-revoke — the owner withdraws a share. Never blocked (not by a restriction, not by an ended chat):
 * withdrawing what one gave is always possible. Takes effect for every view after it; a 60-second link already
 * handed out stays usable until it expires (storage.ts SECRET_READ_TTL).
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log } from "../_shared/log.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

serve(
  { name: "secret-spark-revoke", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const body = (await req.json().catch(() => ({}))) as { connection_id?: string };
    if (typeof body.connection_id !== "string" || !UUID.test(body.connection_id)) throw Errors.invalid("connection_id_required");
    await db.query(`select app.revoke_secret_spark($1::uuid, $2::uuid)`, [caller.userId, body.connection_id]);
    log.info("secret_spark.revoked", { user_id: caller.userId, correlation_id: caller.correlationId, connection_id: body.connection_id });
    return json({ revoked: true });
  },
);
