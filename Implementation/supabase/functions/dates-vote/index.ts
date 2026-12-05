/**
 * dates-vote — M9-A. Records this caller's vote, and returns what the SERVER decided.
 *
 * **The client never confirms.** There is no `confirmed` parameter and no way to send one.
 * `app.vote_date_option` records one vote and then asks `app.try_confirm_date_plan`, which
 * computes confirmation from authoritative votes inside the same transaction (rule 6). A
 * caller learns whether the plan confirmed; it cannot cause it to.
 *
 * **A vote is coordination, not consent.** Unlike Keep Talking (rule 78), votes are visible
 * to both participants by design (FDD B4) — so there is nothing to conceal here, and the
 * confirmation result is returned plainly rather than collapsed into one word.
 *
 * **Idempotent.** A retried vote is the same vote; it does not raise, because a flaky
 * network should not look like a refusal.
 */

import { type Caller, type Db, DomainError, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  option_id?: string;
  withdraw?: boolean;
}

interface VoteRow {
  voted: boolean;
  confirmed_option_id: string | null;
}

serve(
  { name: "dates-vote", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const optionId = requireUuid(b.option_id, "option_id");

    if (b.withdraw === true) {
      try {
        await db.callFn("app.unvote_date_option", {
          p_actor: caller.userId,
          p_option_id: optionId,
        });
      } catch (err) {
        classify(err, "dates.unvote", caller, {
          [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
          [SqlState.noData]: new DomainError("not_found", 404),
          [SqlState.noDataStandard]: new DomainError("not_found", 404),
          [SqlState.invalidParameter]: new DomainError("plan_closed", 409),
        });
      }
      log.info("dates.vote_withdrawn", {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
      });
      return json({ voted: false, confirmed_option_id: null });
    }

    let rows: VoteRow[] = [];
    try {
      rows = await db.callFn("app.vote_date_option", {
        p_actor: caller.userId,
        p_option_id: optionId,
      });
    } catch (err) {
      classify(err, "dates.vote", caller, {
        [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
        [SqlState.invalidParameter]: new DomainError("plan_closed", 409),
      });
    }

    const r = rows[0];
    if (!r) throw Errors.internal();

    log.info("dates.voted", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      confirmed: r.confirmed_option_id !== null,
    });

    return json({ voted: r.voted, confirmed_option_id: r.confirmed_option_id });
  },
);
