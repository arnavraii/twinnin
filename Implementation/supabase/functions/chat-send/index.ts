/**
 * chat-send — M8-B. The only way a message enters the product.
 *
 * **The sender is the authenticated caller and nothing else.** There is no sender field
 * in the request and no code path that reads one. A `sender_id` in a body would be the
 * single worst parameter in this codebase: it would let anyone send a message as anyone.
 *
 * **Idempotent on a client token.** The client mints one per message and reuses it for
 * every retry of that message, so a send whose response was lost does not become a second
 * message when the person taps again. An identical retry returns the original with
 * `deduped: true`; the SAME token with a DIFFERENT body is a 409, because a token
 * identifies one message and accepting a second body under it would turn a retry into an
 * edit — which nothing has decided (rule 78's answer-lock precedent).
 *
 * **Nothing here logs the body, its length, or a hash of it.** Rule 50, and not as
 * hygiene: platform logs are stored outside Canada, so a logged message is an
 * international transfer of the most private content in the product. A length is close to
 * content for a short message, and a hash is a confirmation oracle for a guessed one.
 *
 * Over length is REFUSED, never truncated. Delivering half of what someone wrote is worse
 * than asking them to shorten it.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

/** Mirrors app.messages' constraint. Checked here too, so the refusal is a 400 with a
 *  stable code rather than a database error classified after the fact. */
const BODY_MAX = 4000;

interface Body {
  conversation_id?: string;
  body?: string;
  client_token?: string;
}

interface SendRow {
  message_id: string;
  /**
   * A bigint, which the driver serialises as a STRING because a bigint does not
   * fit a JS number safely. Converted below: unconverted it reaches the client
   * as a string, and every cursor comparison becomes a string comparison where
   * "9" > "10".
   */
  seq: number | string;
  created_at: string;
  deduped: boolean;
}

serve(
  { name: "chat-send", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);

    const conversationId = requireUuid(b.conversation_id, "conversation_id");
    // REQUIRED, not defaulted. Minting one here would make every retry a new message,
    // which is the exact failure the token exists to prevent.
    const clientToken = requireUuid(b.client_token, "client_token");

    if (typeof b.body !== "string") throw Errors.invalid("body_required");
    if (b.body.trim().length === 0) throw Errors.invalid("body_empty");
    if (b.body.length > BODY_MAX) throw Errors.invalid("body_too_long");

    let rows: SendRow[] = [];
    try {
      rows = await db.callFn("app.send_message", {
        p_actor: caller.userId,
        p_conversation_id: conversationId,
        p_body: b.body,
        p_client_token: clientToken,
      });
    } catch (err) {
      classify(err, "chat.send", caller, {
        // EVERY refusal of the eligibility chain is one code. The reason is deliberately
        // NOT returned here: `unavailable` already collapses a blocked pair with an
        // ineligible counterparty in the domain function, and splitting them at the
        // endpoint would undo that. The client reads `chat-header` for a reason it is
        // allowed to know.
        [SqlState.insufficientPrivilege]: new DomainError("cannot_send", 403),
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
        [SqlState.invalidParameter]: new DomainError("invalid_body", 400),
        [SqlState.checkViolation]: new DomainError("invalid_body", 400),
        [SqlState.uniqueViolation]: new DomainError("client_token_reused", 409),
      });
    }

    const r = rows[0];

    log.info("chat.message_sent", {
      user_id: caller.userId,
      conversation_id: conversationId,
      correlation_id: caller.correlationId,
      message_id: r?.message_id ?? null,
      seq: r?.seq === undefined || r?.seq === null ? null : Number(r.seq),
      deduped: r?.deduped ?? false,
    });

    return json({
      id: r?.message_id ?? null,
      // Converted, for the reason on the field above: a bigint reaching the
      // client as a string makes every cursor comparison a string comparison.
      seq: r?.seq === undefined || r?.seq === null ? null : Number(r.seq),
      created_at: r?.created_at ?? null,
      // The client needs this to tell "my retry worked" from "I sent it twice". Without
      // it a retry after a timeout looks like a duplicate the UI has to guess about.
      deduped: r?.deduped ?? false,
    }, 201);
  },
);
