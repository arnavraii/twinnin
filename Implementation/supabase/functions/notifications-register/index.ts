/**
 * notifications-register — M8-C. A device's push token, and its removal.
 *
 * **Ownership is the authenticated caller's and is never a parameter.** There is no
 * `user_id` in the request body, so a token can only ever be registered for whoever is
 * holding the session — the same discipline as a message's sender.
 *
 * **A token has exactly one live owner.** `app.register_device_token` revokes any live row
 * for the same token under a different user. That is not tidiness: a device signs out and
 * signs in as somebody else, presents the same provider token, and without this the next
 * notification for the previous user lands on a stranger's lock screen.
 *
 * **No token value is ever logged**, by this file or by anything downstream. Rule 50
 * denies the `token` family by name, and a push token addresses one person's device.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

const PLATFORMS = new Set(["android", "ios"]);

/** A provider token is long but not unbounded; refusing an absurd one keeps a
 *  pathological value out of the table rather than discovering it at send time. */
const TOKEN_MAX = 4096;

interface Body {
  token?: string;
  platform?: string;
  /** `true` removes it — the sign-out path. Omitting the token revokes every device. */
  revoke?: boolean;
  reason?: string;
}

serve(
  { name: "notifications-register", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);

    if (b.revoke === true) {
      // SIGN-OUT. A null token revokes every device this account has, which is what a
      // sign-out means on a device somebody may not be holding any more.
      const token = typeof b.token === "string" && b.token.trim().length > 0 ? b.token : null;
      let rows: Array<Record<string, number>> = [];
      try {
        rows = await db.callFn("app.revoke_device_token", {
          p_user: caller.userId,
          p_token: token,
          // A fixed vocabulary, not free text from a client: a reason is stored and
          // anything a client can write into a stored field is content.
          p_reason: b.reason === "rotated" ? "rotated" : "signed_out",
        });
      } catch (err) {
        classify(err, "notifications.revoke", caller, {});
      }
      const revoked = Number(Object.values(rows[0] ?? {})[0] ?? 0);
      log.info("notifications.devices_revoked", {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
        // A COUNT. Never the token, and never which device.
        count: revoked,
      });
      return json({ revoked });
    }

    if (typeof b.token !== "string" || b.token.trim().length === 0) {
      throw Errors.invalid("token_required");
    }
    if (b.token.length > TOKEN_MAX) throw Errors.invalid("token_too_long");
    if (typeof b.platform !== "string" || !PLATFORMS.has(b.platform)) {
      throw Errors.invalid("platform_required");
    }

    let rows: Array<Record<string, string>> = [];
    try {
      rows = await db.callFn("app.register_device_token", {
        p_user: caller.userId,
        p_token: b.token,
        p_platform: b.platform,
      });
    } catch (err) {
      classify(err, "notifications.register", caller, {
        [SqlState.invalidParameter]: new DomainError("token_required", 400),
        [SqlState.checkViolation]: new DomainError("token_required", 400),
      });
    }

    const id = Object.values(rows[0] ?? {})[0] ?? null;

    // The DEVICE ROW's id, which is ours and opaque, never the provider token.
    log.info("notifications.device_registered", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      operation: b.platform,
    });

    return json({ device_id: id }, 201);
  },
);
