/**
 * safety-block — M8-A. Block a user.
 *
 * **Never paywalled, never entitlement-checked.** There is no entitlement lookup in this
 * file and none in `app.block_user`. A safety control behind a purchase is not a safety
 * control, and this is the product owner's standing instruction, not an implementation
 * preference.
 *
 * **It requires age eligibility and nothing else.** `requiresAgeEligibility` is on because
 * an account that is not eligible is inert and has nobody to block (rule 14, rule 63) —
 * not as a gate on safety.
 *
 * **The response says nothing about the other person.** It reports only what the caller
 * did. Whether the subject exists, whether they had already blocked the caller, and what
 * state their account is in are all absent, and `app.block_user` returns the same shape
 * for an account that does not exist — otherwise the safety control doubles as an
 * account-existence oracle.
 *
 * **Nothing here is logged beyond opaque ids.** Who blocked whom is a safety record, and
 * platform logs are stored outside Canada (rule 50). The log line carries the caller, the
 * correlation id and whether a connection ended; the subject id is not written to it,
 * because a log store outside the primary region has no need of the pairing.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  user_id?: string;
}

serve(
  { name: "safety-block", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const subjectId = requireUuid(b.user_id, "user_id");

    if (subjectId === caller.userId) throw Errors.invalid("cannot_block_self");

    let rows: Array<{
      blocked: boolean;
      connection_ended: boolean;
      match_ended: boolean;
    }> = [];

    try {
      rows = await db.callFn("app.block_user", {
        p_actor: caller.userId,
        p_subject: subjectId,
      });
    } catch (err) {
      classify(err, "safety.block", caller, {
        [SqlState.checkViolation]: new DomainError("cannot_block_self", 400),
      });
    }

    log.info("safety.block_recorded", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      // Operational shape only: whether a relationship ended, so a support question about
      // a vanished conversation can be answered. Not WHO.
      connection_ended: rows[0]?.connection_ended ?? false,
    });

    return json({
      blocked: true,
      // What the CALLER's own surfaces must now drop. Not a fact about the other person.
      connection_ended: rows[0]?.connection_ended ?? false,
      match_ended: rows[0]?.match_ended ?? false,
    });
  },
);
