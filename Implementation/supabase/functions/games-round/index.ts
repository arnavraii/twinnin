/**
 * games-round — the current round, in the caller's own locale.
 *
 * **The client does not choose its prompt, and cannot ask for one.** The body carries a
 * session id and nothing else; `app.construct_game_round` has no prompt parameter at all,
 * so there is no field to validate away. What the server picks, it records before either
 * participant can read a rendering.
 *
 * The endpoint is IDEMPOTENT by design, and that is not cosmetic: both participants call
 * it, and the second caller must receive the round the first one opened rather than a new
 * one. So an open round — one that not both participants have answered — is returned as
 * it stands, and a round is constructed only when none is open. Without this, the second
 * player's call would either fail or, worse, build a second round and split the pair
 * across two prompts.
 *
 * Both participants receive the SAME source and version; only the rendering differs. That
 * is the entire reason a prompt source carries no text (rule 35).
 *
 * `role` is the caller's AUTHORITATIVE role in the round, for a game whose round model
 * has a subject (Guess Me: `subject` answers for themselves, `predictor` predicts the
 * subject). It is null for every symmetric game. The server assigned it when the round
 * was constructed and it never changes afterwards, so a retry, a reconnect and a resume
 * all read the same value. **There is no request field through which a client could
 * choose it** — the body is still a session id and nothing else. The role is not
 * private: both participants know who a round is about. What stays private is what
 * either of them ANSWERED, and this endpoint has never returned that.
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import {
  body,
  classify,
  loadSession,
  requireActive,
  requirePost,
  requireUuid,
  SqlState,
  sqlState,
} from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

interface Body {
  session_id?: string;
}

interface Rendering {
  source_id: string;
  source_version: number;
  locale: string;
  prompt_text: string;
  options: Array<{ option_key: string; label: string }>;
}

serve(
  { name: "games-round", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    requirePost(req);
    const b = await body<Body>(req);
    const sessionId = requireUuid(b.session_id, "session_id");

    const session = await loadSession(db, caller, sessionId);
    requireActive(session);

    // Classified from STATE, so the client gets a stable code and the reason is the one
    // the player can act on. The domain function refuses this case too.
    if (!session.bothReady) throw new DomainError("participants_not_ready", 409);

    // An open round is one not both participants have answered. The answers table has a
    // (session, round, user) primary key, so "fewer than two" cannot mean "the same person
    // twice".
    const openRound = () =>
      db.queryOne<{ round_index: number }>(
        `select r.round_index
           from app.game_rounds r
          where r.session_id = $1
            and (select count(*) from app.game_answers a
                  where a.session_id = r.session_id
                    and a.round_index = r.round_index) < 2
          order by r.round_index desc
          limit 1`,
        [sessionId],
      );
    let open = await openRound();

    let constructed = false;
    if (!open) {
      let rows: Array<{ round_index: number }> = [];
      let servedExisting = false;
      try {
        rows = await db.callFn("app.construct_game_round", {
          p_session_id: sessionId,
          p_actor_id: caller.userId,
        });
      } catch (err) {
        // 0099 (M11-F, 2026-11-20). Both players ask for the next round at once: construction is serialised on the
        // session row, so the second caller waits and is then refused because the first caller's round is OPEN.
        // That round is exactly what the second caller should receive (rule 78) — serve it rather than refuse.
        // Only for the "still open" refusal (invalid_parameter): eligibility and ceiling refusals are never
        // converted into a served round.
        const nowOpen = sqlState(err) === SqlState.invalidParameter ? await openRound() : null;
        if (nowOpen) {
          rows = [{ round_index: nowOpen.round_index }];
          servedExisting = true;
        } else {classify(err, "game.round_construct", caller, {
            // The session was already proven to be the caller's, so this is the OTHER
            // `no_data_found`: nothing servable. No fallback to another locale, and no
            // relaxation of the parity requirement — the round simply does not happen.
            [SqlState.noData]: new DomainError("no_servable_prompt", 409),
            [SqlState.noDataStandard]: new DomainError("no_servable_prompt", 409),
            [SqlState.invalidParameter]: new DomainError("round_not_constructible", 409),
            // The reachable ceiling has fallen below the session's level, or a participant
            // is no longer age eligible. One code: separating them would disclose which.
            [SqlState.insufficientPrivilege]: new DomainError("session_not_permitted", 403),
          });}
      }
      open = { round_index: rows[0].round_index };
      constructed = !servedExisting;
    }

    const rendering = await db.queryOne<Rendering>(
      `select * from app.round_prompt_for_user($1, $2, $3)`,
      [sessionId, open.round_index, caller.userId],
    );

    if (!rendering) {
      // Parity was a precondition of selecting this prompt, so an empty result means a
      // rendering was un-reviewed mid-session. The correct response is to serve nothing —
      // never the other participant's locale (rule 35).
      log.warn("game.rendering_unavailable", {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
        session_id: sessionId,
        round_index: open.round_index,
        locale: caller.locale,
      });
      throw new DomainError("rendering_unavailable", 409);
    }

    log.info("game.round_served", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      session_id: sessionId,
      round_index: open.round_index,
      source_id: rendering.source_id,
      source_version: rendering.source_version,
      locale: rendering.locale,
      // Whether THIS call built the round, which is a server fact and not content. The
      // prompt text and the option labels are never logged.
      constructed,
    });

    // Read back from the stored round, never computed here: the round's subject is a
    // column the domain layer wrote once (0031). Null for a game with no subject.
    const role = await db.queryOne<{ role: "subject" | "predictor" | null }>(
      `select app.round_role_for_user($1, $2, $3) as role`,
      [sessionId, open.round_index, caller.userId],
    );

    return json({
      round_index: open.round_index,
      // ALWAYS present, null for a symmetric game. A field that existed only for one
      // game would be a second response shape.
      role: role?.role ?? null,
      source_id: rendering.source_id,
      source_version: rendering.source_version,
      locale: rendering.locale,
      prompt_text: rendering.prompt_text,
      // ALWAYS an array. A participant-pick prompt has option slots carrying the
      // keys `self` and `counterparty` and no labels at all (M4 §3.5), so the
      // rendering join aggregates to SQL null — and a null here is a different
      // response SHAPE, which every client then has to guess about. One of them
      // did not: the evidence harness iterated it and raised.
      options: rendering.options ?? [],
    });
  },
);
