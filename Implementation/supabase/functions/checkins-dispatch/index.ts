/**
 * checkins-dispatch — M9-C. The worker that turns a missed check-in into a message to the
 * person's trusted contact, and a resolved one into "they have checked in".
 *
 * Invoked by a scheduler, not a user, and authenticated by shared secret — the shape of
 * `notifications-dispatch`, for the same reason: no user's session could authorize a
 * message to someone else's contact.
 *
 * **WHAT IT CAN SAY.** A reviewed template, the name the person typed, and — only if they
 * chose — the date's time and the place. `app.claim_checkin_work` has no column for the
 * other participant, so this file has no way to name them.
 *
 * **NOT DELIVERED IS NOT NOTIFIED.** A provider failure is recorded as a failure, the
 * check-in stays `due`, and the next run retries. In production no provider is approved, so
 * every attempt fails closed — visibly — rather than pretending.
 *
 * **NOTHING SENT IS LOGGED.** Not the address, not the text, not the name: counts and codes.
 *
 * DEV ONLY: `at` (an ISO instant) lets the hosted suite run the clock forward instead of
 * waiting out a grace period. It is refused outside DEV.
 */

import { assertRegionPinned } from "../_shared/domain.ts";
import { callFn } from "../_shared/db.ts";
import { log, logError, newCorrelationId } from "../_shared/log.ts";
import {
  confirmLink,
  type ContactChannel,
  contactNotifier,
  DevOutbox,
  formatWhen,
  maskAddress,
  type MessageParts,
  renderConfirmRequest,
  renderContactMessage,
} from "../_shared/contact_notify.ts";
import { languageFor, PlacesClient } from "../_shared/places.ts";
import { jobRefusal, jobSecretValid } from "../_shared/secret.ts";

const IS_DEV = (Deno.env.get("TWINNIN_ENV") ?? "dev") !== "production";

interface WorkRow {
  checkin_id: string;
  kind: "alert" | "resolution";
  contact_channel: ContactChannel;
  contact_address: string;
  contact_name: string;
  sender_name: string;
  contact_locale: string;
  sender_timezone: string | null;
  share_time: boolean;
  share_venue: boolean;
  date_at: string | null;
  venue_source: string | null;
  venue_provider_ref: string | null;
  venue_name: string | null;
  venue_address: string | null;
}

interface RequestRow {
  contact_id: string;
  channel: ContactChannel;
  address: string;
  contact_name: string;
  sender_name: string;
  locale: string;
  token: string;
}

function respond(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

Deno.serve(async (req: Request): Promise<Response> => {
  const correlationId = newCorrelationId();
  try {
    assertRegionPinned("checkins-dispatch");
  } catch {
    return respond({ error: "region_not_pinned" }, 503);
  }
  // M11-F F4/F5: timing-safe comparison and the one shared job refusal.
  if (!(await jobSecretValid(req))) {
    log.warn("checkins.unauthenticated", { correlation_id: correlationId });
    return jobRefusal();
  }

  let at = new Date().toISOString();
  try {
    const body = await req.json().catch(() => ({})) as { at?: string };
    if (typeof body.at === "string") {
      if (!IS_DEV) return respond({ error: "clock_override_refused" }, 400);
      if (Number.isNaN(Date.parse(body.at))) return respond({ error: "invalid_at" }, 400);
      at = new Date(body.at).toISOString();
    }
  } catch { /* an empty body is the scheduler's normal call */ }

  let notifier;
  try {
    notifier = contactNotifier();
  } catch {
    notifier = null;
  }

  const partsCache = new Map<string, MessageParts>();
  const partsFor = async (locale: string): Promise<MessageParts> => {
    let parts = partsCache.get(locale);
    if (!parts) {
      const rows = await callFn<{ kind: string; text: string }>(
        "app.checkin_message_parts",
        { p_locale: locale },
      );
      parts = Object.fromEntries(rows.map((r) => [r.kind, r.text])) as unknown as MessageParts;
      partsCache.set(locale, parts);
    }
    return parts;
  };
  let delivered = 0;
  let failed = 0;

  // M9-D. CONFIRMATION REQUESTS FIRST — the only thing a contact can receive before they
  // agree. No provider, no request: nobody can agree, and nothing will ever escalate.
  const requests = await callFn<RequestRow>("app.claim_contact_requests", {
    p_now: at,
    p_limit: 50,
  });
  let requested = 0;
  for (const q of requests) {
    try {
      const text = renderConfirmRequest(
        await partsFor(q.locale),
        q.sender_name,
        confirmLink(q.token),
      );
      if (!notifier) {
        await callFn("app.record_contact_request_delivery", {
          p_contact_id: q.contact_id,
          p_delivered: false,
          p_provider: "none",
          p_ref: null,
          p_error_code: "no_provider",
          p_now: at,
        });
        failed++;
        continue;
      }
      const result = await notifier.send({ channel: q.channel, address: q.address, text });
      await callFn("app.record_contact_request_delivery", {
        p_contact_id: q.contact_id,
        p_delivered: result.delivered,
        p_provider: notifier.name,
        p_ref: result.ref,
        p_error_code: result.errorCode,
        p_now: at,
      });
      if (result.delivered) requested++;
      else failed++;
    } catch (err) {
      failed++;
      logError("checkins.request_failed", err, { correlation_id: correlationId });
      await callFn("app.record_contact_request_delivery", {
        p_contact_id: q.contact_id,
        p_delivered: false,
        p_provider: notifier?.name ?? "none",
        p_ref: null,
        p_error_code: "send_threw",
        p_now: at,
      }).catch(() => {});
    }
  }

  const work = await callFn<WorkRow>("app.claim_checkin_work", { p_now: at, p_limit: 50 });

  for (const w of work) {
    try {
      const parts = await partsFor(w.contact_locale);

      const when = w.date_at ? formatWhen(w.date_at, w.contact_locale, w.sender_timezone) : null;
      const venue = await venueLine(w);
      const text = renderContactMessage(w.kind, parts, { sender: w.sender_name, when, venue });

      if (!notifier) {
        // NO PROVIDER: a failure, recorded as one. Never a notification.
        await callFn("app.record_checkin_delivery", {
          p_checkin_id: w.checkin_id,
          p_kind: w.kind,
          p_delivered: false,
          p_provider: "none",
          p_ref: null,
          p_error_code: "no_provider",
          p_now: at,
        });
        failed++;
        continue;
      }

      const result = await notifier.send({
        channel: w.contact_channel,
        address: w.contact_address,
        text,
      });
      await callFn("app.record_checkin_delivery", {
        p_checkin_id: w.checkin_id,
        p_kind: w.kind,
        p_delivered: result.delivered,
        p_provider: notifier.name,
        p_ref: result.ref,
        p_error_code: result.errorCode,
        p_now: at,
      });
      if (result.delivered) delivered++;
      else failed++;
    } catch (err) {
      failed++;
      logError("checkins.delivery_failed", err, { correlation_id: correlationId });
      await callFn("app.record_checkin_delivery", {
        p_checkin_id: w.checkin_id,
        p_kind: w.kind,
        p_delivered: false,
        p_provider: notifier?.name ?? "none",
        p_ref: null,
        p_error_code: "send_threw",
        p_now: at,
      }).catch(() => {});
    }
  }

  const purged = await callFn<{ purge_checkin_contacts: number }>(
    "app.purge_checkin_contacts",
    { p_now: at },
  );

  // COUNTS ONLY.
  log.info("checkins.dispatched", {
    correlation_id: correlationId,
    count: work.length,
    requested,
    delivered,
    failed,
    purged: purged[0]?.purge_checkin_contacts ?? 0,
  });

  return respond({
    claimed: work.length,
    requested,
    delivered,
    failed,
    purged: purged[0]?.purge_checkin_contacts ?? 0,
    provider: notifier?.name ?? "none",
    // DEV ONLY, to the job's own caller: what a contact WOULD have received, with the
    // address masked, so the hosted suite can prove it carries only approved details.
    ...(IS_DEV && notifier instanceof DevOutbox
      ? {
        outbox: notifier.sent.map((m) => ({
          channel: m.channel,
          to: maskAddress(m.channel, m.address),
          text: m.text,
        })),
      }
      : {}),
  });
});

/** The place, if the person chose to share it — fetched now for a Google venue, never stored. */
async function venueLine(w: WorkRow): Promise<string | null> {
  if (!w.share_venue) return null;
  if (w.venue_source === "google_places" && w.venue_provider_ref) {
    try {
      const d = await new PlacesClient().display(
        w.venue_provider_ref,
        languageFor(w.contact_locale),
        false,
      );
      return [d.name, d.address].filter((x) => x).join(", ") || null;
    } catch {
      // UNAVAILABLE IS OMITTED, never invented: the alert still goes, without the place.
      return null;
    }
  }
  return [w.venue_name, w.venue_address].filter((x) => x).join(", ") || null;
}
