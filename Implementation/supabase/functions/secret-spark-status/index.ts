/**
 * secret-spark-status — the OWNER's own Secret Spark: its review state, who it is shared with, and a 60-second link to
 * their own image while it is waiting or approved (README §5; 0127). Never another person's. Never logged: no path,
 * no link, no names (rule 50).
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { signSecretRead } from "../_shared/storage.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "secret-spark-status", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const status = await db.query<{ s: { spark_id: string | null; state: string | null; grants: unknown[] } }>(
      `select app.secret_spark_status($1::uuid) as s`,
      [caller.userId],
    );
    const own = await db.query<{ p: string | null }>(`select app.secret_spark_own_path($1::uuid) as p`, [caller.userId]);
    const path = own[0]?.p ?? null;
    const url = path ? await signSecretRead(path) : null;
    const s = status[0]?.s ?? { spark_id: null, state: null, grants: [] };
    log.info("secret_spark.status_read", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      has_image: s.spark_id !== null,
      shares: Array.isArray(s.grants) ? s.grants.length : 0,
    });
    return new Response(
      JSON.stringify({ state: s.state, grants: s.grants ?? [], url }),
      // Never cached anywhere: the link is a short-lived bearer credential for a private photo.
      { headers: { "content-type": "application/json", "cache-control": "no-store" } },
    );
  },
);
