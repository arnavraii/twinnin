/**
 * verification — 0140 (CR-085). VIDEO SELFIE VERIFICATION for the caller, built DISABLED (every switch OFF).
 *
 * Actions (POST `{action}`):
 *   * `status`  the caller's own state, what is available, and the notice versions — states only, never a path.
 *   * `consent` record ONE consent: `video_verification` (to verify) or `ai_training` (optional, separate).
 *   * `start`   issue (or return) the open guided capture: five prompts, centre first.
 *   * `upload`  the server names the object key in the PRIVATE `verification-captures` bucket and returns a 2-minute
 *               upload URL — for `part` `selfie` (image/jpeg) or `video` (video/mp4). The client never names a path.
 *   * `confirm` the capture arrived: record its size(s) and allow-listed technical metadata; it waits for a human. With
 *               `selfie_byte_size` (CR-086) BOTH parts must have arrived.
 *   * `redeem`  the one-time contribution reward (refused while its gate is closed — it is).
 *   * `erase`   (0144) DEV-ONLY test reset of the caller's own verification: deletes every capture object now,
 *               removes the attempts and withdraws the consents. Refused on any database not marked `dev`.
 *
 * Withdrawal is NOT here: it is `verification-withdraw`, a PROTECTED path that is never restricted or throttled.
 * **NEVER LOGGED:** prompts, metadata, consent kinds or outcomes (rule 50) — ids only.
 */
import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { requireUuid } from "../_shared/game.ts";
import { removeObjectOutcomeIn, signVerificationUpload } from "../_shared/storage.ts";
import { consentKind, verificationRefusal } from "../_shared/verification.ts";
import { log } from "../_shared/log.ts";

interface Body {
  action?: string;
  kind?: string;
  notice_version?: number;
  attempt_id?: string;
  content_type?: string;
  byte_size?: number;
  selfie_byte_size?: number;
  part?: string;
  meta?: Record<string, unknown>;
}

serve(
  { name: "verification", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
    const b = (await req.json().catch(() => ({}))) as Body;
    try {
      switch (b.action) {
        case "status": {
          const rows = await db.query<{ s: Record<string, unknown> }>(
            `select app.verification_status($1::uuid) as s`,
            [caller.userId],
          );
          return json(rows[0]?.s ?? {});
        }
        case "consent": {
          const kind = consentKind(b.kind);
          if (!kind) throw Errors.invalid("kind_invalid");
          if (!Number.isInteger(b.notice_version)) throw Errors.invalid("notice_version_required");
          await db.query(
            `select app.verification_consent($1::uuid, $2::app.verification_consent_kind, $3)`,
            [
              caller.userId,
              kind,
              b.notice_version,
            ],
          );
          log.info("verification.consent_recorded", {
            user_id: caller.userId,
            correlation_id: caller.correlationId,
          });
          return json({ recorded: true });
        }
        case "start": {
          const rows = await db.query<{
            attempt_id: string;
            prompts: string[];
            expires_at: string;
            capture_seconds: number;
          }>(`select * from app.verification_start($1::uuid)`, [caller.userId]);
          const r = rows[0];
          log.info("verification.started", {
            user_id: caller.userId,
            correlation_id: caller.correlationId,
            attempt_id: r?.attempt_id,
          });
          return json({
            attempt_id: r?.attempt_id,
            prompts: r?.prompts ?? [],
            expires_at: r?.expires_at,
            capture_seconds: r?.capture_seconds,
          });
        }
        case "upload": {
          const attempt = requireUuid(b.attempt_id, "attempt_id");
          if (!["video/mp4", "image/jpeg", "image/png"].includes(b.content_type ?? "")) {
            throw Errors.invalid("content_type_invalid");
          }
          const part = b.part ?? "video";
          if (part !== "video" && part !== "selfie") throw Errors.invalid("part_invalid");
          const rows = await db.query<{ path: string }>(
            `select app.verification_claim_part($1::uuid, $2::uuid, $3, $4) as path`,
            [caller.userId, attempt, part, b.content_type],
          );
          const url = rows[0]?.path ? await signVerificationUpload(rows[0].path) : null;
          if (!url) throw new DomainError("upload_unavailable", 503);
          return json({ upload_url: url });
        }
        case "confirm": {
          const attempt = requireUuid(b.attempt_id, "attempt_id");
          const size = b.byte_size;
          if (
            !Number.isInteger(size) || (size as number) <= 0 || (size as number) > 25 * 1024 * 1024
          ) {
            throw Errors.invalid("byte_size_invalid");
          }
          const selfie = b.selfie_byte_size;
          if (selfie !== undefined) {
            if (!Number.isInteger(selfie) || selfie <= 0 || selfie > 25 * 1024 * 1024) {
              throw Errors.invalid("selfie_byte_size_invalid");
            }
            await db.query(
              `select app.verification_confirm_parts($1::uuid, $2::uuid, $3::int, $4::int, $5::text::jsonb) as n`,
              [caller.userId, attempt, size, selfie, JSON.stringify(b.meta ?? {})],
            );
            log.info("verification.captured", {
              user_id: caller.userId,
              correlation_id: caller.correlationId,
              attempt_id: attempt,
            });
            return json({ captured: true });
          }
          // `$4::text::jsonb`: ONE JSON text parsed by PostgreSQL — a bare `$4::jsonb` double-encodes (see
          // profile-prompts-set). The function returns void, so a plain int is selected instead of its value.
          await db.query(
            `select 1::int as n from app.verification_confirm($1::uuid, $2::uuid, $3::int, $4::text::jsonb)`,
            [
              caller.userId,
              attempt,
              size,
              JSON.stringify(b.meta ?? {}),
            ],
          );
          log.info("verification.captured", {
            user_id: caller.userId,
            correlation_id: caller.correlationId,
            attempt_id: attempt,
          });
          return json({ captured: true });
        }
        case "erase": {
          const objects = await db.query<{ bucket: string; object_path: string }>(
            `select bucket, object_path from app.verification_dev_erase($1::uuid)`,
            [caller.userId],
          );
          let deleted = 0;
          for (const o of objects) {
            const outcome = await removeObjectOutcomeIn(o.bucket, o.object_path);
            if (outcome === "removed" || outcome === "absent") deleted++;
          }
          log.info("verification.dev_erased", {
            user_id: caller.userId,
            correlation_id: caller.correlationId,
            count: objects.length,
          });
          return json({ erased: true, objects: objects.length, deleted });
        }
        case "redeem": {
          const rows = await db.query<{ ends_at: string }>(
            `select app.training_reward_redeem($1::uuid) as ends_at`,
            [caller.userId],
          );
          log.info("verification.reward_redeemed", {
            user_id: caller.userId,
            correlation_id: caller.correlationId,
          });
          return json({ redeemed: true, ends_at: rows[0]?.ends_at });
        }
        default:
          throw Errors.invalid("unknown_action");
      }
    } catch (err) {
      if (err instanceof DomainError) throw err;
      verificationRefusal(err);
    }
  },
);
