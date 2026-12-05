/**
 * games-state — what this participant can currently do: a pending invitation, or
 * a session already under way.
 *
 * **Why this endpoint exists, since the M7 backend is otherwise closed to further
 * expansion (rule 78).** The renderer could not be reached without it. An invitee
 * is never told their invitation's id — the inviter receives it — and a
 * participant returning to the app has no way to learn the id of the session they
 * are already in. Without this, the only way into the stage would be for a test
 * harness to hand the client an id, which is not the flow the product ships. That
 * is a concrete renderer requirement rather than speculative backend work.
 *
 * It is READ-ONLY and deliberately thin. What it does NOT return, each for a
 * reason:
 *
 *   * **no answers, and nothing about the counterparty's answer.** Reading the
 *     other participant's choice is `games-reveal`'s decision to make, and it
 *     releases nothing until both answers are committed;
 *   * **no readiness or decision timestamps.** Who arrived first, and how long
 *     someone has been deciding, are the materials a progress indicator would be
 *     built from (rule 29);
 *   * **no Keep Talking state.** That decision is private, and a session-state
 *     endpoint is exactly where it would leak;
 *   * **no round or prompt.** The round is `games-round`'s to construct and
 *     serve, and duplicating it here would be a second path to a prompt.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log, logError } from "../_shared/log.ts";

interface InvitationRow {
  id: string;
  game_type: string;
  is_invitee: boolean;
  counterparty_name: string;
}

interface SessionRow {
  id: string;
  game_type: string;
  intensity_level: string;
  both_ready: boolean;
  counterparty_name: string;
  counterparty_id: string;
  rounds_played: number;
}

serve(
  { name: "games-state", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "GET" && req.method !== "POST") {
      throw Errors.invalid("method_not_allowed");
    }

    let invitations: InvitationRow[] = [];
    let sessions: SessionRow[] = [];

    try {
      invitations = await db.query<InvitationRow>(
        `select i.id,
                i.game_type::text as game_type,
                (i.invitee_id = $1) as is_invitee,
                p.display_name    as counterparty_name
           from app.game_invitations i
           join app.profiles p
             on p.user_id = case when i.inviter_id = $1
                                 then i.invitee_id else i.inviter_id end
          where i.status = 'pending'
            and (i.inviter_id = $1 or i.invitee_id = $1)
          order by i.created_at desc
          limit 20`,
        [caller.userId],
      );

      sessions = await db.query<SessionRow>(
        `select s.id,
                s.game_type::text       as game_type,
                s.intensity_level::text as intensity_level,
                (s.ready_lo_at is not null and s.ready_hi_at is not null)
                                        as both_ready,
                p.display_name          as counterparty_name,
                p.user_id::text         as counterparty_id,
                (select count(*) from app.game_rounds r where r.session_id = s.id)
                                        as rounds_played
           from app.game_sessions s
           join app.profiles p
             on p.user_id = case when s.user_lo = $1 then s.user_hi else s.user_lo end
          where s.status = 'active'
            and (s.user_lo = $1 or s.user_hi = $1)
          order by s.created_at desc
          limit 5`,
        [caller.userId],
      );
    } catch (err) {
      logError("game.state_failed", err, {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
      });
      throw Errors.internal();
    }

    log.info("game.state_read", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      count: invitations.length + sessions.length,
    });

    return json({
      invitations: invitations.map((i) => ({
        id: i.id,
        game_type: i.game_type,
        // Which side of the invitation the caller is on, so the client can offer
        // "accept" or "waiting for them" without guessing from a timestamp.
        is_invitee: i.is_invitee,
        counterparty_name: i.counterparty_name,
      })),
      sessions: sessions.map((s) => ({
        id: s.id,
        game_type: s.game_type,
        intensity_level: s.intensity_level,
        both_ready: s.both_ready,
        counterparty_name: s.counterparty_name,
        // FDD 5.8: report and block stay reachable from the game room, so the stage needs to say WHOM. The
        // participant already knows this person (they are playing with them); it is not a disclosure.
        counterparty_id: s.counterparty_id,
        rounds_played: Number(s.rounds_played),
      })),
    });
  },
);
