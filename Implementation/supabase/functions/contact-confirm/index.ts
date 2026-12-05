/**
 * contact-confirm — M9-D. The trusted contact's OWN answer: agree, decline, or — once agreed
 * — withdraw.
 *
 * **THE CALLER IS NOT A TWINNIN USER.** They hold one thing: the one-time token from the
 * request message. There is no user session to check, so the token IS the authority, and it
 * is only ever compared as a hash (0074). A wrong, used-up or expired token is "not found",
 * with no hint of whether it ever existed.
 *
 * `view` returns what the page shows — the description of what Twinnin may send, in the
 * contact's language, with the name the person chose — and never the contact's address or
 * anything about the date. `decide` records the answer. A decline or withdrawal deletes the
 * contact's details at once and is audited (rule 44).
 *
 * **THE PAGE ITSELF IS EXTERNALLY GATED** with the delivery provider: a contact reaches it from
 * a link in an SMS or email that, in production, nothing yet sends. This endpoint is what that
 * page calls.
 *
 * **NOTHING IDENTIFYING IS LOGGED** — not the token (rule 50's `token` family), not the state
 * the contact chose: counts and codes only.
 */

import { assertRegionPinned } from "../_shared/domain.ts";
import { callFn } from "../_shared/db.ts";
import { log, logError, newCorrelationId } from "../_shared/log.ts";

const TOKEN = /^[0-9a-f]{64}$/;

function respond(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

Deno.serve(async (req: Request): Promise<Response> => {
  const correlationId = newCorrelationId();
  try {
    assertRegionPinned("contact-confirm");
  } catch {
    return respond({ error: "region_not_pinned" }, 503);
  }
  if (req.method !== "POST") return respond({ error: "method_not_allowed" }, 405);

  const b = await req.json().catch(() => ({})) as {
    action?: string;
    token?: string;
    accept?: boolean;
  };
  if (typeof b.token !== "string" || !TOKEN.test(b.token)) {
    return respond({ error: "not_found" }, 404);
  }

  try {
    if ((b.action ?? "view") === "view") {
      const rows = await callFn<{
        state: string;
        locale: string;
        sender_name: string;
        description: string;
      }>("app.contact_confirmation_view", { p_token: b.token });
      const r = rows[0];
      if (!r) return respond({ error: "not_found" }, 404);
      return respond({ state: r.state, locale: r.locale, description: r.description });
    }
    if (b.action === "decide") {
      if (typeof b.accept !== "boolean") return respond({ error: "decision_required" }, 400);
      const rows = await callFn<{ decide_contact_confirmation: string }>(
        "app.decide_contact_confirmation",
        { p_token: b.token, p_accept: b.accept },
      );
      // THAT, NEVER WHAT.
      log.info("contact.decision_recorded", { correlation_id: correlationId });
      return respond({ state: rows[0]?.decide_contact_confirmation ?? null });
    }
    return respond({ error: "unknown_action" }, 400);
  } catch (err) {
    const code = (err as { code?: string })?.code;
    if (code === "P0002" || code === "02000") return respond({ error: "not_found" }, 404);
    logError("contact.confirm_failed", err, { correlation_id: correlationId });
    return respond({ error: "unavailable" }, 503);
  }
});
