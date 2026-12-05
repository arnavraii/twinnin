/**
 * secret-spark-view — a CONNECTION asks to see the Secret Spark shared with them (README §5.3; 0127).
 *
 * EVERY request is authorised by `app.secret_spark_access`: who is asking, an unlocked and still-active chat between
 * exactly these two people, both able to interact, no block, no messaging restriction, the owner's CURRENT image,
 * APPROVED, and an active share for THIS person and THIS image version. Anything else gets ONE answer, 404 — never
 * why (an unshared, a revoked, a waiting and a nonexistent image look the same).
 *
 * The answer is a link that works for 60 seconds, `no-store`. It is never logged, never cached here and never sent in
 * a notification. A revocation stops every request after it; a link already handed out lasts until it expires.
 */

import { type Caller, type Db, Errors, serve } from "../_shared/domain.ts";
import { SECRET_READ_TTL, signSecretRead } from "../_shared/storage.ts";
import { log } from "../_shared/log.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

serve(
  { name: "secret-spark-view", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const body = (await req.json().catch(() => ({}))) as { connection_id?: string };
    if (typeof body.connection_id !== "string" || !UUID.test(body.connection_id)) throw Errors.invalid("connection_id_required");
    // The owner is the OTHER person on a connection the caller belongs to; a stranger's id resolves to nobody.
    const rows = await db.query<{ p: string | null }>(
      `select app.secret_spark_access($1::uuid,
                case when c.user_a = $1::uuid then c.user_b else c.user_a end) as p
         from app.connections c
        where c.id = $2::uuid and ($1::uuid in (c.user_a, c.user_b))`,
      [caller.userId, body.connection_id],
    );
    const path = rows[0]?.p ?? null;
    const url = path ? await signSecretRead(path) : null;
    if (!url) throw Errors.notFound();
    log.info("secret_spark.viewed", { user_id: caller.userId, correlation_id: caller.correlationId, connection_id: body.connection_id });
    return new Response(JSON.stringify({ url, expires_in: SECRET_READ_TTL }), {
      headers: { "content-type": "application/json", "cache-control": "no-store" },
    });
  },
);
