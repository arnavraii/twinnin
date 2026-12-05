/**
 * secret-spark-remove — the owner deletes their Secret Spark: retired, every share revoked, the object deleted
 * (0127). Never blocked by a restriction: taking down one's own private photo is protective.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { removeObjectOutcomeIn, SECRET_BUCKET } from "../_shared/storage.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "secret-spark-remove", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const rows = await db.query<{ p: string | null }>(`select app.remove_secret_spark($1::uuid) as p`, [caller.userId]);
    const path = rows[0]?.p ?? null;
    const object = path ? await removeObjectOutcomeIn(SECRET_BUCKET, path) : "absent";
    log.info("secret_spark.removed", { user_id: caller.userId, correlation_id: caller.correlationId, object });
    return json({ removed: true, object });
  },
);
