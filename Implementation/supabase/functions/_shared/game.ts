/**
 * game.ts — shared concerns for the M7 game endpoints.
 *
 * Two of them, and both exist to avoid a pattern that looked tempting:
 *
 * **1. Error classification without reading an error message.** The domain functions
 * raise a handful of SQLSTATEs, and several of them carry more than one meaning —
 * `invalid_parameter_value` is both "the session is not active" and "your answer is
 * already locked". The obvious fix is to match on the message text. That is brittle (a
 * reworded `raise` silently changes an API contract) and risky (a message is built from
 * row values and could carry one into a response). So instead each endpoint reads the
 * session's STATE first and classifies from that. The state is the thing the caller
 * actually needs to know about, and it is stable in a way a message is not.
 *
 * **2. Participant authorization at the boundary AS WELL AS in the function.** Reading the
 * session scoped to the caller gives a clean 404 for "not yours", indistinguishable from
 * "does not exist". It is NOT the control: every domain function in 0026/0027 performs its
 * own participant check and would refuse regardless, which is what rule 42 requires. This
 * is the outer layer of two, not a replacement for one.
 */

import { type Caller, type Db, DomainError, Errors } from "./domain.ts";
import { logError } from "./log.ts";

/**
 * The SQLSTATEs the game domain functions raise, by name rather than by digits.
 *
 * `noData` is **P0002, not 02000**. `raise ... using errcode = 'no_data_found'` inside
 * PL/pgSQL raises the PL/pgSQL condition NO_DATA_FOUND, whose SQLSTATE is P0002; 02000 is
 * the SQL-standard no-data class and is what a `select into strict` with no rows reports.
 * Both are mapped, because the two look identical in the migration source and a future
 * `strict` would otherwise fall through to a 500. Found by the hosted run: a round that
 * does not exist was answering `internal` rather than 404.
 */
export const SqlState = {
  noData: "P0002",
  noDataStandard: "02000",
  invalidParameter: "22023",
  checkViolation: "23514",
  uniqueViolation: "23505",
  insufficientPrivilege: "42501",
} as const;

export function sqlState(err: unknown): string | undefined {
  const code = (err as { code?: unknown })?.code;
  return typeof code === "string" ? code : undefined;
}

export const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function requireUuid(value: unknown, field: string): string {
  if (typeof value !== "string" || !UUID.test(value)) {
    throw Errors.invalid(`${field}_required_uuid`);
  }
  return value;
}

export function requirePost(req: Request): void {
  if (req.method !== "POST") throw Errors.invalid("method_not_allowed");
}

export async function body<T>(req: Request): Promise<Partial<T>> {
  return (await req.json().catch(() => ({}))) as Partial<T>;
}

/**
 * Maps a database error to a stable client-facing code, or rethrows as internal.
 *
 * An UNMAPPED error is never guessed at: it is logged by code and type and returned as
 * `internal`. A default of "conflict" would turn a genuine fault into a 409 the client
 * would retry forever.
 */
export function classify(
  err: unknown,
  fn: string,
  caller: Caller,
  map: Record<string, DomainError>,
): never {
  const code = sqlState(err);
  const mapped = code ? map[code] : undefined;
  if (mapped) throw mapped;
  logError(`${fn}.failed`, err, {
    user_id: caller.userId,
    correlation_id: caller.correlationId,
  });
  throw Errors.internal();
}

export interface SessionState {
  id: string;
  status: "active" | "complete" | "abandoned";
  gameType: string;
  intensityLevel: string;
  bothReady: boolean;
  /** The other participant. Used to resolve a pair server-side, never taken from a body. */
  counterpartyId: string;
}

/**
 * Loads a session the caller participates in, or 404.
 *
 * The 404 is deliberately the same for a session that does not exist and one that belongs
 * to someone else — "exists but not yours" must not be distinguishable (TDD E2).
 */
export async function loadSession(
  db: Db,
  caller: Caller,
  sessionId: string,
): Promise<SessionState> {
  let row: Record<string, string | boolean> | null;
  try {
    row = await db.queryOne(
      `select s.id,
              s.status::text          as status,
              s.game_type::text       as game_type,
              s.intensity_level::text as intensity_level,
              (s.ready_lo_at is not null and s.ready_hi_at is not null) as both_ready,
              case when s.user_lo = $2 then s.user_hi else s.user_lo end as counterparty_id
         from app.game_sessions s
        where s.id = $1
          and (s.user_lo = $2 or s.user_hi = $2)`,
      [sessionId, caller.userId],
    );
  } catch (err) {
    logError("game.session_lookup_failed", err, {
      user_id: caller.userId,
      session_id: sessionId,
      correlation_id: caller.correlationId,
    });
    throw Errors.internal();
  }
  if (!row) throw Errors.notFound();
  return {
    id: row.id as string,
    status: row.status as SessionState["status"],
    gameType: row.game_type as string,
    intensityLevel: row.intensity_level as string,
    bothReady: row.both_ready === true,
    counterpartyId: row.counterparty_id as string,
  };
}

/** The session must be active for play. A stable code per state, not per message. */
export function requireActive(session: SessionState): void {
  if (session.status !== "active") {
    throw new DomainError(`session_${session.status}`, 409);
  }
}
