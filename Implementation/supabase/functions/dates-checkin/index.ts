/**
 * dates-checkin — M9-C. DT-17: the person's own safety check-in for a confirmed date.
 *
 * Actions: `view` (the caller's own check-in for the plan, or none), `settings` (the form's
 * policy values), `schedule`, `ok` (I'm
 * OK — before or after the contact is told) and `cancel` (before the time; after an alert,
 * it means the same as `ok`, because the contact is owed a follow-up either way).
 *
 * **PRIVATE.** Every action is the caller's own. The other participant cannot read, set or
 * resolve it, and cannot learn that one exists: a check-in that is not yours is "not found".
 *
 * **NEVER LOGGED BEYOND A CODE.** The contact's name and address, the name the person signs
 * with, and the time are all left out; rule 50 denies the `contact`, `sender` and
 * `phone`/`email` families by name.
 *
 * Opt-in, per plan, and never paywalled (M0 A6) — there is no entitlement check on this
 * path, deliberately.
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  action?: "view" | "settings" | "schedule" | "ok" | "cancel";
  plan_id?: string;
  checkin_id?: string;
  due_at?: string;
  grace_minutes?: number;
  sender_name?: string;
  contact_name?: string;
  contact_channel?: "sms" | "email";
  contact_address?: string;
  contact_locale?: string;
  share_time?: boolean;
  share_venue?: boolean;
}

const REFUSALS = [
  "plan_not_confirmed",
  "due_in_past",
  "due_outside_window",
  "grace_out_of_range",
  "checkin_limit",
  "checkin_exists",
  // M9-D: new contacts asked per day — each request is a message to a stranger.
  "contact_request_limit",
];

serve(
  { name: "dates-checkin", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const action = b.action ?? "view";

    try {
      if (action === "view") {
        const planId = requireUuid(b.plan_id, "plan_id");
        const rows = await db.callFn("app.my_checkin", {
          p_actor: caller.userId,
          p_plan_id: planId,
        });
        return json({ checkin: rows[0] ?? null });
      }

      // The form's values, from the same policy rows the server enforces (0072). Not
      // personal: the same for everyone, and never a copy compiled into the client.
      if (action === "settings") {
        const rows = await db.callFn("app.checkin_settings", {});
        return json({ settings: rows[0] ?? null });
      }

      if (action === "schedule") {
        const planId = requireUuid(b.plan_id, "plan_id");
        if (typeof b.due_at !== "string" || Number.isNaN(Date.parse(b.due_at))) {
          throw new DomainError("due_at_required", 400);
        }
        if (b.contact_channel !== "sms" && b.contact_channel !== "email") {
          throw new DomainError("contact_channel_required", 400);
        }
        if (!["en-CA", "en-US", "fr-CA"].includes(b.contact_locale ?? "")) {
          throw new DomainError("contact_locale_required", 400);
        }
        const rows = await db.callFn<Record<string, unknown>>("app.schedule_checkin", {
          p_actor: caller.userId,
          p_plan_id: planId,
          p_due_at: new Date(b.due_at).toISOString(),
          p_grace_minutes: typeof b.grace_minutes === "number" ? Math.trunc(b.grace_minutes) : null,
          p_sender_name: b.sender_name ?? "",
          p_contact_name: b.contact_name ?? "",
          p_contact_channel: b.contact_channel,
          p_contact_address: b.contact_address ?? "",
          p_contact_locale: b.contact_locale,
          p_share_time: b.share_time === true,
          p_share_venue: b.share_venue === true,
        });
        log.info("dates.checkin_scheduled", {
          user_id: caller.userId,
          correlation_id: caller.correlationId,
          plan_id: planId,
        });
        return json(rows[0] ?? {}, 201);
      }

      if (action === "ok" || action === "cancel") {
        const id = requireUuid(b.checkin_id, "checkin_id");
        const rows = await db.callFn<{ state: string; contact_will_be_told: boolean }>(
          "app.resolve_checkin",
          { p_actor: caller.userId, p_checkin_id: id, p_cancel: action === "cancel" },
        );
        log.info("dates.checkin_resolved", {
          user_id: caller.userId,
          correlation_id: caller.correlationId,
          state: rows[0]?.state ?? null,
        });
        return json(rows[0] ?? {});
      }

      throw new DomainError("unknown_action", 400);
    } catch (err) {
      if (err instanceof DomainError) throw err;
      // A NAMED REFUSAL, so the surface can say which rule applied.
      const message = (err as { message?: string })?.message ?? "";
      const named = REFUSALS.find((r) => message.includes(r));
      if (named) throw new DomainError(named, 422);
      classify(err, "dates.checkin", caller, {
        [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
        // A malformed phone number or email, refused by the table's own constraint.
        [SqlState.checkViolation]: new DomainError("contact_invalid", 422),
        [SqlState.invalidParameter]: new DomainError("invalid_body", 400),
      });
    }
  },
);
