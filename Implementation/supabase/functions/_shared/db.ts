/**
 * db.ts — the server's own path to PostgreSQL.
 *
 * **A direct, server-only connection. Not the Data API.** That distinction is the
 * whole point of this file, and it was arrived at rather than assumed.
 *
 * The domain layer previously reached PostgreSQL through PostgREST, using
 * `supabase-js` with the service-role key. That works, but it forces a choice
 * nobody wanted to make: PostgREST can only reach a schema listed in the
 * project's `db_schema`, so the server's own implementation detail would have
 * required **exposing `app` and `policy` on the client-facing Data API**.
 *
 * What that would have cost, measured rather than imagined:
 *
 *   * `authenticated` would gain direct REST read on 25 `app` tables and direct
 *     INSERT/UPDATE/DELETE on `profiles`, `profile_preferences`,
 *     `profile_interests` and `date_plan_option_votes`. A client could PATCH its
 *     own preferences straight past the validation in `preferences-update` —
 *     RLS would still check *whose* row it is, but RLS cannot check whether a
 *     transition is legal (rule 42), which is exactly the control being skipped.
 *   * `policy` would become reachable on the Data API, and policy is internal:
 *     release-state internals, assurance rules and retention configuration are
 *     not client surface at any grant level.
 *
 * None of that is needed. A server connects to its own database; it does not
 * need its database published to the internet to do so. The connection string
 * is a **server-only secret** the platform already provides to Edge Functions,
 * it never reaches a client, and nothing about it widens what the Data API
 * serves. So `db_schema` stays `public,graphql_public` and the bypass surface
 * is not created in the first place.
 *
 * `M5-Final-Architecture.md` §3 does allow **direct client READS** of profile,
 * settings and interests under RLS. That path stays available and will be opened
 * deliberately, with designed grants and its own tests, by the milestone whose
 * client actually reads those tables. It is not opened here as a side effect of
 * how the server happens to talk to Postgres.
 *
 * Authentication is unaffected: identity still comes from the auth service over
 * HTTP, which is a client-facing API by design and not the Data API.
 */

import postgres from "npm:postgres@3.4.5";
import { logError } from "./log.ts";

// CR-052 EVALUATION SWITCH (M11-F, 2026-11-18). The platform's SUPABASE_DB_URL inside Edge
// Functions is a DIRECT connection (observed: backends appear as `postgres.js`, not `Supavisor`),
// so every isolate holds its own pool and connection demand scales with the number of busy
// functions. When TWINNIN_DB_POOLER_URL is set, the same server-only connection goes through the
// transaction pooler instead. UNSET = behaviour unchanged. Server-only either way (rule 73): the
// string is a secret, never logged, never sent to a client.
const DB_URL = Deno.env.get("TWINNIN_DB_POOLER_URL") || Deno.env.get("SUPABASE_DB_URL");

/** Only ever literals from this codebase. Checked so they cannot become input. */
const QUALIFIED_NAME = /^[a-z_][a-z0-9_]*\.[a-z_][a-z0-9_]*$/;
const IDENTIFIER = /^[a-z_][a-z0-9_]*$/;

let client: ReturnType<typeof postgres> | null = null;

/**
 * The connection, created once per isolate and reused.
 *
 * `prepare: false` so the connection is safe behind the transaction-mode pooler, where a
 * prepared statement from one request can be handed a different backend on the next.
 * (CR-052: until that switch is set, SUPABASE_DB_URL is a direct connection, not the pooler.)
 */
export function db(): ReturnType<typeof postgres> {
  if (!DB_URL) {
    throw new Error(
      "SUPABASE_DB_URL is not set. The domain layer reaches PostgreSQL " +
        "directly; without it there is no path to the database.",
    );
  }
  client ??= postgres(DB_URL, {
    prepare: false,
    max: 2,
    idle_timeout: 20,
    connect_timeout: 10,
    // The connection string is a secret; the library must never put it, or a
    // parameter value, into output that reaches a log (rule 50).
    onnotice: () => {},
    debug: false,
  });
  return client;
}

/**
 * Calls a SECURITY DEFINER domain function and returns its rows.
 *
 * The function name is interpolated because PostgreSQL has no parameter form
 * for an identifier. Every argument is parameterised, and the name is asserted
 * to be a plain qualified identifier — so a call site cannot pass user input
 * here even by mistake.
 */
export async function callFn<T = Record<string, unknown>>(
  name: string,
  args: Record<string, unknown> = {},
): Promise<T[]> {
  if (!QUALIFIED_NAME.test(name)) {
    throw new Error(`refusing to call a non-literal function name: ${name}`);
  }
  const keys = Object.keys(args);
  for (const k of keys) {
    if (!IDENTIFIER.test(k)) {
      throw new Error(`refusing to use a non-literal parameter name: ${k}`);
    }
  }
  // NAMED arguments, not positional. Every one of these functions has between
  // three and nine parameters, several of them nullable and adjacent in type —
  // `p_signal_value` and `p_signal_type` are both nullable text, side by side.
  // Positional arguments would compile, run, and silently swap them. Naming
  // them removes the ordering risk completely and keeps each call site as
  // readable as the one it replaced.
  const placeholders = keys.map((k, i) => `${k} => $${i + 1}`).join(", ");
  const values = keys.map((k) => args[k]);
  const text = `select * from ${name}(${placeholders})`;
  return (await db().unsafe(text, values as never)) as unknown as T[];
}

/** Calls a domain function and returns its single scalar result, or null. */
export async function callScalar<T>(
  name: string,
  args: Record<string, unknown> = {},
): Promise<T | null> {
  const rows = await callFn<Record<string, unknown>>(name, args);
  if (rows.length === 0) return null;
  const row = rows[0];
  const keys = Object.keys(row);
  return (keys.length === 1 ? row[keys[0]] : row) as T;
}

/** A parameterised query. Text is always a literal from this codebase. */
export async function query<T = Record<string, unknown>>(
  text: string,
  args: readonly unknown[] = [],
): Promise<T[]> {
  return (await db().unsafe(text, args as never)) as unknown as T[];
}

/** The first row, or null. */
export async function queryOne<T = Record<string, unknown>>(
  text: string,
  args: readonly unknown[] = [],
): Promise<T | null> {
  const rows = await query<T>(text, args);
  return rows.length > 0 ? rows[0] : null;
}

/**
 * Runs several statements in ONE transaction.
 *
 * Used where rule 44 requires the audit row and the change it records to share
 * a transaction and the domain function does not already do both.
 */
export async function transaction<T>(
  fn: (tx: ReturnType<typeof postgres>) => Promise<T>,
): Promise<T> {
  return (await db().begin(fn as never)) as T;
}

/** Surfaces a database error without putting its text or parameters in a log. */
export function dbError(
  event: string,
  err: unknown,
  fields: Parameters<typeof logError>[2] = {},
) {
  logError(event, err, fields);
}
