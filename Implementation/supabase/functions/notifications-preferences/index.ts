/**
 * notifications-preferences — M8-C. The recipient's timezone and quiet window.
 *
 * **The timezone is STORED, not inferred at send time** (TDD B8). The client reports the
 * device's IANA zone on launch and after a change; the scheduler reads it back. Inferring
 * a zone at send time from an IP or a jurisdiction is how a notification arrives in
 * somebody's night while the server believes it is afternoon.
 *
 * **A jurisdiction is not a timezone.** `CA-ON` spans one; `CA` spans six, and `US` spans
 * more. Nothing here derives a zone from the user's jurisdiction, and there is no
 * parameter that would let it.
 *
 * **A null leaves the stored value alone.** A client that sends only a timezone on launch
 * must not wipe a quiet window the person set; clearing the window is an explicit call.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

/** `HH:MM` or `HH:MM:SS`, 24-hour. Validated here so the refusal names the field. */
const TIME = /^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$/;

/** An IANA zone name. Shape only — the DATABASE decides whether it exists, against
 *  `pg_timezone_names`, because "America/Toronto" and "Not/AZone" look identical. */
const ZONE = /^[A-Za-z][A-Za-z0-9_+-]*(\/[A-Za-z0-9_+-]+){0,2}$/;

interface Body {
  timezone?: string;
  quiet_start?: string | null;
  quiet_end?: string | null;
  push_enabled?: boolean;
  /** Explicitly removes the window. Needed because null means "leave alone". */
  clear_quiet_hours?: boolean;
}

interface PrefsRow {
  timezone: string | null;
  quiet_start: string | null;
  quiet_end: string | null;
  push_enabled: boolean;
}

serve(
  { name: "notifications-preferences", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "GET" && req.method !== "POST") {
      throw Errors.invalid("method_not_allowed");
    }

    if (req.method === "POST") {
      const b = await body<Body>(req);

      if (b.timezone !== undefined) {
        if (typeof b.timezone !== "string" || !ZONE.test(b.timezone)) {
          throw Errors.invalid("timezone_invalid");
        }
      }
      for (
        const [field, value] of [
          ["quiet_start", b.quiet_start],
          ["quiet_end", b.quiet_end],
        ] as const
      ) {
        if (value !== undefined && value !== null && !TIME.test(String(value))) {
          throw Errors.invalid(`${field}_invalid`);
        }
      }
      // A window is a PAIR. Refused here so the message names the problem, and refused
      // again in the domain function and by the table constraint.
      if ((b.quiet_start == null) !== (b.quiet_end == null)) {
        throw Errors.invalid("quiet_hours_need_both");
      }

      if (b.clear_quiet_hours === true) {
        try {
          await db.callFn("app.clear_quiet_hours", { p_user: caller.userId });
        } catch (err) {
          classify(err, "notifications.clear_quiet_hours", caller, {});
        }
      }

      try {
        await db.callFn("app.set_notification_preferences", {
          p_user: caller.userId,
          p_timezone: b.timezone ?? null,
          p_quiet_start: b.quiet_start ?? null,
          p_quiet_end: b.quiet_end ?? null,
          p_push_enabled: typeof b.push_enabled === "boolean" ? b.push_enabled : null,
        });
      } catch (err) {
        classify(err, "notifications.preferences", caller, {
          [SqlState.invalidParameter]: new DomainError("timezone_invalid", 400),
          [SqlState.checkViolation]: new DomainError("quiet_hours_need_both", 400),
        });
      }
    }

    let rows: PrefsRow[] = [];
    try {
      rows = await db.query(
        `select u.timezone,
                n.quiet_start::text as quiet_start,
                n.quiet_end::text   as quiet_end,
                coalesce(n.push_enabled, true) as push_enabled
           from app.users u
           left join app.notification_preferences n on n.user_id = u.id
          where u.id = $1`,
        [caller.userId],
      );
    } catch (err) {
      classify(err, "notifications.preferences_read", caller, {});
    }

    const p = rows[0];

    // A SLEEP SCHEDULE IS PERSONAL DATA. Whether a window is set is operationally useful;
    // what hours somebody keeps is not something to put in a log store outside Canada
    // (rule 50).
    log.info("notifications.preferences_read", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      cache_hit: p?.quiet_start != null,
    });

    return json({
      timezone: p?.timezone ?? null,
      quiet_start: p?.quiet_start ?? null,
      quiet_end: p?.quiet_end ?? null,
      push_enabled: p?.push_enabled ?? true,
    });
  },
);
