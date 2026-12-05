/**
 * secret-spark-shared — which of the caller's connections have shared a Secret Spark with them RIGHT NOW (so a chat
 * can offer "View Secret Spark"). Answered by the same check as every view; connection ids only, no image data.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "secret-spark-shared", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const rows = await db.query<{ connection_id: string }>(
      `select connection_id from app.secret_sparks_shared_with($1::uuid) where connection_id is not null`,
      [caller.userId],
    );
    log.info("secret_spark.shared_listed", { user_id: caller.userId, correlation_id: caller.correlationId, count: rows.length });
    return json({ connections: rows.map((r) => r.connection_id) });
  },
);
