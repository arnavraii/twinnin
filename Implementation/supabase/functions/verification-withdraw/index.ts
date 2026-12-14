/**
 * verification-withdraw — 0140 (CR-085). Withdraws a video-verification or AI-training consent. PROTECTED: never
 * refused by a restriction, never throttled, and it works with every verification switch OFF (rule 57 — withdrawal
 * is never blocked).
 *
 * The domain function records the withdrawal and returns every object it covers; each is deleted HERE, now, and the
 * answer reports how many deletions the storage service confirmed — never assumed (rule 58). Withdrawing verification
 * withdraws training too. An earned reward is never revoked.
 * **NEVER LOGGED:** the kind or any path (rule 50) — ids and counts only.
 */
import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { removeObjectOutcomeIn } from "../_shared/storage.ts";
import { consentKind } from "../_shared/verification.ts";
import { log } from "../_shared/log.ts";

serve(
  { name: "verification-withdraw", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const b = (await req.json().catch(() => ({}))) as { kind?: string };
    const kind = consentKind(b.kind);
    if (!kind) throw Errors.invalid("kind_invalid");
    const objects = await db.query<{ bucket: string; object_path: string }>(
      `select bucket, object_path from app.verification_withdraw($1::uuid, $2::app.verification_consent_kind)`,
      [caller.userId, kind],
    );
    let deleted = 0;
    for (const o of objects) {
      const outcome = await removeObjectOutcomeIn(o.bucket, o.object_path);
      if (outcome === "removed" || outcome === "absent") deleted++;
    }
    log.info("verification.withdrawn", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      count: objects.length,
    });
    return json({ withdrawn: true, objects: objects.length, deleted });
  },
);
