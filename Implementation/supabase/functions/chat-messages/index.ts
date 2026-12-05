/**
 * chat-messages — M8-B. Conversation history, and the resume read.
 *
 * Two cursors, one query (TDD: cursor pagination):
 *
 *   * `before_seq` pages BACKWARD through history, newest-first. That is what the
 *     surface scrolls.
 *   * `after_seq` is the RESUME read, oldest-first. That is what a client asks for when
 *     it comes back — after a reconnect, after an auth refresh, after being away.
 *
 * The resume read returns the OLDEST above the cursor on purpose. Taking the newest
 * instead looks identical in a two-message test and silently drops the middle of a
 * conversation the moment more than one page arrived while away.
 *
 * **The cursor is a sequence, never a timestamp.** Two messages can share a `created_at`,
 * and a timestamp cursor then depends on a tiebreak that is random.
 *
 * **Nothing here logs a body.** Rule 50, and the reason is not hygiene: platform logs are
 * stored outside Canada, so a logged message is an international transfer of the most
 * private content in the product. This file logs a count and two cursors.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { classify, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

/** Bounded server-side as well as in the domain function. A client does not choose the
 *  size of a response full of private content. */
const DEFAULT_LIMIT = 50;
const MAX_LIMIT = 100;

interface MessageRow {
  message_id: string;
  /** A bigint. The driver hands it over as a STRING — see `num()` below. */
  seq: number | string;
  sender_id: string;
  body: string;
  created_at: string;
}

/**
 * A bigint from the driver, as a number.
 *
 * `seq` is `bigint`, and the driver serialises it as a string because a bigint
 * does not fit a JS number safely. Passing it through unconverted made `seq` a
 * string on the wire — which would have thrown in the Dart parse, and would
 * have made every cursor comparison a STRING comparison, where "9" > "10".
 * Found by the hosted run, not by a local suite: a suite that calls a domain
 * function directly never crosses a JSON boundary.
 *
 * Safe to narrow: `seq` is a per-row counter, and Number.MAX_SAFE_INTEGER is
 * 9e15 messages.
 */
function num(value: number | string): number {
  return typeof value === "number" ? value : Number(value);
}

/** A cursor is a positive integer or nothing. A malformed one is refused rather than
 *  silently treated as "from the beginning", which would re-send a whole history. */
function cursor(raw: string | null | undefined, field: string): number | null {
  if (raw === null || raw === undefined || raw === "") return null;
  const n = Number(raw);
  if (!Number.isSafeInteger(n) || n < 0) throw Errors.invalid(`${field}_invalid`);
  return n;
}

serve(
  { name: "chat-messages", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "GET" && req.method !== "POST") {
      throw Errors.invalid("method_not_allowed");
    }

    const url = new URL(req.url);
    const b = req.method === "POST"
      ? ((await req.json().catch(() => ({}))) as Record<string, unknown>)
      : {};
    const param = (k: string): string | null => {
      const v = b[k];
      if (typeof v === "string" || typeof v === "number") return String(v);
      return url.searchParams.get(k);
    };

    const conversationId = requireUuid(param("conversation_id"), "conversation_id");
    const beforeSeq = cursor(param("before_seq"), "before_seq");
    const afterSeq = cursor(param("after_seq"), "after_seq");

    // Both at once is refused rather than guessed at. They mean opposite directions, and
    // picking one silently would make a client's bug look like missing messages.
    if (beforeSeq !== null && afterSeq !== null) {
      throw Errors.invalid("one_cursor_only");
    }

    const requested = cursor(param("limit"), "limit");
    const limit = Math.min(requested ?? DEFAULT_LIMIT, MAX_LIMIT) || DEFAULT_LIMIT;

    let rows: MessageRow[] = [];
    try {
      rows = await db.callFn("app.list_messages", {
        p_actor: caller.userId,
        p_conversation_id: conversationId,
        p_before_seq: beforeSeq,
        p_after_seq: afterSeq,
        p_limit: limit,
      });
    } catch (err) {
      // A non-participant, an inert account and a blocked pair all raise the same
      // condition and all answer 404 — the same answer a conversation that does not
      // exist gets (TDD E2).
      classify(err, "chat.messages", caller, {
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
      });
    }

    log.info("chat.history_read", {
      user_id: caller.userId,
      conversation_id: conversationId,
      correlation_id: caller.correlationId,
      // `count`, NOT `message_count`: the `message` family is denied by name in
      // _shared/log.ts, and the deny stays broad rather than being widened for a field
      // that a generic name already covers.
      count: rows.length,
      before_seq: beforeSeq,
      after_seq: afterSeq,
    });

    return json({
      // Newest-first for a backward page, oldest-first for a resume: the order the
      // domain function chose, preserved rather than re-sorted here.
      messages: rows.map((m) => ({
        id: m.message_id,
        seq: num(m.seq),
        sender_id: m.sender_id,
        body: m.body,
        created_at: m.created_at,
      })),
      // Whether another page exists, so the surface does not have to guess from a short
      // page — a page exactly `limit` long is ambiguous on its own.
      has_more: rows.length === limit,
    });
  },
);
