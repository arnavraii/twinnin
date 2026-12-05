/**
 * notifications-dispatch — M8-C. The worker that hands due notifications to the provider.
 *
 * Invoked by a scheduler, not a user, and authenticated by shared secret — the same shape
 * as `jobs-maintenance`, for the same reason: there is no user whose session could
 * authorize a fan-out across other people's devices.
 *
 * **IT CANNOT PUT CONTENT IN A PUSH.** `app.claim_notifications` returns a finished title
 * and body, built from a reviewed template plus a display name, and the notification table
 * has no column that could hold a message. This file never reads `app.messages` and has no
 * code path to it.
 *
 * **Suppression is re-checked inside the claim**, at delivery time, not at schedule time.
 * Quiet hours can hold a notification for hours, and in that window a connection can
 * close, a block can happen and an account can lose eligibility.
 *
 * **A provider rejection revokes the device.** That is how a dead device stops being in
 * the fan-out, rather than accumulating as a tail of tokens nobody can reach.
 */

import { assertRegionPinned } from "../_shared/domain.ts";
import { callFn } from "../_shared/db.ts";
import { log, logError, newCorrelationId } from "../_shared/log.ts";
import { logPushConfiguration, type PushMessage, pushProvider } from "../_shared/push.ts";
import { jobRefusal, jobSecretValid } from "../_shared/secret.ts";

interface ClaimRow {
  notification_id: string;
  recipient_id: string;
  class: string;
  conversation_id: string | null;
  connection_id: string | null;
  locale: string | null;
  title: string | null;
  body: string | null;
  device_tokens: string[] | null;
  platforms: string[] | null;
}

Deno.serve(async (req: Request): Promise<Response> => {
  const correlationId = newCorrelationId();

  // Authenticated by secret rather than by session, so `serve()` is not in the path and
  // the region guard has to be called explicitly. Without it the function executes
  // wherever the caller's x-region header says (D-M5-06, rule 47) — and this one touches
  // display names and device tokens.
  try {
    assertRegionPinned("notifications-dispatch");
  } catch {
    return new Response(JSON.stringify({ error: "region_not_pinned" }), {
      status: 503,
      headers: { "content-type": "application/json" },
    });
  }

  // M11-F F4/F5: timing-safe comparison, and the same refusal as every other scheduled job
  // (was 401 "unauthorized"; still refused, still no work done — only the shape is aligned).
  if (!(await jobSecretValid(req))) {
    log.warn("notifications.unauthenticated", { correlation_id: correlationId });
    return jobRefusal();
  }

  logPushConfiguration(correlationId);

  // WHAT THE PROVIDER ACTUALLY SAID, returned rather than logged: these ids
  // correlate to a recipient at the provider, and logs leave Canada (rule 50).
  // They exist so delivery evidence is FCM's word and not our own row.
  const accepted: string[] = [];
  let claimed: ClaimRow[] = [];
  try {
    claimed = await callFn("app.claim_notifications", { p_limit: 100 });
  } catch (err) {
    logError("notifications.claim_failed", err, { correlation_id: correlationId });
    return new Response(JSON.stringify({ error: "internal" }), {
      status: 500,
      headers: { "content-type": "application/json" },
    });
  }

  const provider = pushProvider();
  let sent = 0;
  let failed = 0;
  let undeliverable = 0;
  let devicesRevoked = 0;

  for (const row of claimed) {
    // NO REVIEWED TEMPLATE IN THE RECIPIENT'S LOCALE. Marked failed with a code rather
    // than sent with a hole in the sentence, and rather than quietly dropped — a French
    // user silently receiving nothing is a defect that hides for a release (rules 9, 10).
    if (!row.title) {
      undeliverable++;
      await complete(row.notification_id, false, "no_reviewed_template", correlationId);
      continue;
    }

    const tokens = row.device_tokens ?? [];
    if (tokens.length === 0) {
      // Nobody to deliver to. A real state, not an error: a person with no registered
      // device is simply not reachable by push.
      undeliverable++;
      await complete(row.notification_id, false, "no_device", correlationId);
      continue;
    }

    // OPAQUE ROUTING ONLY. The client re-authorizes when it opens the target, so these
    // ids grant nothing on their own — a notification is not a capability.
    const data: Record<string, string> = { class: row.class };
    if (row.conversation_id) data.conversation_id = row.conversation_id;
    if (row.connection_id) data.connection_id = row.connection_id;

    let anyOk = false;
    let lastError = "unknown";

    for (let i = 0; i < tokens.length; i++) {
      const message: PushMessage = {
        token: tokens[i],
        platform: (row.platforms ?? [])[i] ?? "android",
        title: row.title,
        body: row.body ?? undefined,
        data,
      };
      try {
        const result = await provider.send(message);
        if (result.ok) {
          anyOk = true;
          if (result.providerMessageId) accepted.push(result.providerMessageId);
        } else {
          lastError = result.errorCode ?? "provider_refused";
          if (result.tokenInvalid) {
            // The provider says this device is gone. Revoking it is what keeps the
            // fan-out from growing a tail of unreachable devices.
            await callFn("app.revoke_rejected_token", {
              p_token: tokens[i],
              p_reason: "provider_rejected",
            }).catch(() => {});
            devicesRevoked++;
          }
        }
      } catch (err) {
        // A CODE, never the thrown message: a provider error can echo back the request,
        // and the request contains a device token (0011's lesson).
        lastError = "provider_error";
        logError("notifications.provider_failed", err, {
          correlation_id: correlationId,
          operation: provider.name,
        });
      }
    }

    // ONE DEVICE REACHED IS DELIVERED. A person with a phone and a tablet is notified
    // when either takes it; counting the whole notification as failed because a stale
    // tablet token was refused would retry a push the person has already seen.
    if (anyOk) sent++;
    else failed++;
    await complete(row.notification_id, anyOk, anyOk ? null : lastError, correlationId);
  }

  // COUNTS ONLY. No recipient, no actor, no title — a title carries a display name, and a
  // display name in a log store outside Canada is a contact record (rule 50).
  log.info("notifications.dispatched", {
    correlation_id: correlationId,
    count: claimed.length,
    operation: provider.name,
  });

  return new Response(
    JSON.stringify({
      claimed: claimed.length,
      sent,
      failed,
      undeliverable,
      devices_revoked: devicesRevoked,
      provider: provider.name,
      accepted,
    }),
    { status: 200, headers: { "content-type": "application/json" } },
  );
});

async function complete(
  id: string,
  ok: boolean,
  errorCode: string | null,
  correlationId: string,
): Promise<void> {
  try {
    await callFn("app.complete_notification", {
      p_id: id,
      p_ok: ok,
      p_error_code: errorCode,
    });
  } catch (err) {
    // A notification left `pending` with its attempt counter incremented is a visible
    // state, which is better than a failure that disappears here.
    logError("notifications.complete_failed", err, { correlation_id: correlationId });
  }
}
