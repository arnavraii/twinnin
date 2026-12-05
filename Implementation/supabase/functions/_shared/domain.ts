/**
 * domain.ts — the authoritative mutation boundary.
 *
 * Rule 42 / FDD E1 / TDD E1: this layer is the ONLY writer of authoritative state.
 * RLS is defence in depth and never the sole control over an authoritative mutation.
 *
 * Two paths, and the distinction is the whole point:
 *   - `db()` from ./db.ts: a DIRECT, server-only PostgreSQL connection. Writes
 *     authoritative state. Its connection string never leaves the server, and
 *     because it is not the Data API it requires no schema to be published to
 *     clients. See db.ts for why that mattered.
 *   - callerClient(): the caller's own JWT, used ONLY to establish identity
 *     against the auth service. That is a client-facing API by design; it is
 *     not the Data API and reaches no application table.
 */

import { RESTRICTION_TARGETS } from "./restriction.ts";
import { RATE_BUCKETS } from "./ratelimit.ts";
import { createClient, type SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { callFn, query, queryOne } from "./db.ts";
import { correlationIdFrom, log, logError } from "./log.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;

/** Region pinning is asserted, not assumed: the platform default is global (D-M5-06). */
const EXPECTED_REGION = Deno.env.get("TWINNIN_EXPECTED_REGION") ?? "ca-central-1";

/**
 * The Data API client, service role.
 *
 * **Retained only for the four M5 assurance and maintenance functions**, which
 * have not been migrated to the direct connection in `db.ts`. They are not
 * exercised by the M6 end-to-end path, and rewriting nineteen call sites in
 * consent- and destruction-handling code that no test drives would be risk
 * taken for no M6 benefit.
 *
 * The consequence is stated rather than hidden: **those four functions reach
 * PostgreSQL through PostgREST, so they require `app` and `policy` to be
 * exposed on the Data API, and they therefore do not work against the hosted
 * project as configured.** That is not a regression — they have never worked
 * hosted, because `service_role` holds no privileges in those schemas — but it
 * is now a known and recorded gap rather than an undiscovered one. See CR-032.
 *
 * Nothing new should use this. New work uses `db.ts`.
 */
export function serviceClient(): SupabaseClient {
  return createClient(
    SUPABASE_URL,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  );
}

function callerClient(jwt: string): SupabaseClient {
  return createClient(SUPABASE_URL, ANON_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: `Bearer ${jwt}` } },
  });
}

// ---------------------------------------------------------------- errors
export class DomainError extends Error {
  constructor(
    public readonly code: string,
    public readonly status: number,
    message?: string,
  ) {
    super(message ?? code);
    this.name = "DomainError";
  }
}

export const Errors = {
  unauthenticated: () => new DomainError("unauthenticated", 401),
  notEligible: () => new DomainError("not_age_eligible", 403),
  accountNotVerified: () => new DomainError("account_not_verified", 403),
  additionalVerificationRequired: () => new DomainError("additional_verification_required", 403),
  forbidden: () => new DomainError("forbidden", 403),
  notFound: () => new DomainError("not_found", 404),
  invalid: (detail = "invalid_request") => new DomainError(detail, 400),
  conflict: (detail = "conflict") => new DomainError(detail, 409),
  internal: () => new DomainError("internal", 500),
  /** Jurisdiction policy could not be resolved. Fails CLOSED. */
  noPolicy: () => new DomainError("no_policy_in_force", 503),
};

// ---------------------------------------------------------------- caller
interface UserRow {
  id: string;
  jurisdiction_code: string;
  age_eligibility_state: Caller["ageEligibilityState"];
  account_verified_at: string | null;
  verification_state: Caller["verificationState"];
  comfort_ceiling: string;
  locale: string;
  deleted_at: string | null;
}

export interface Caller {
  userId: string;
  jurisdictionCode: string;
  /** CR-027: THE interaction gate. Not the assurance-attempt state. */
  ageEligibilityState: "unknown" | "eligible" | "ineligible" | "additional_required";
  /** CR-027 concept 2. Never implies age eligibility. */
  accountVerified: boolean;
  /** The assurance-ATTEMPT lifecycle, used by step-up only. Never the gate. */
  verificationState: "unverified" | "pending" | "verified" | "rejected";
  comfortCeiling: string;
  locale: string;
  correlationId: string;
}

export async function authenticate(req: Request): Promise<Caller> {
  const header = req.headers.get("Authorization");
  if (!header?.startsWith("Bearer ")) throw Errors.unauthenticated();
  const jwt = header.slice(7);

  const { data: authData, error: authError } = await callerClient(jwt).auth.getUser();
  if (authError || !authData.user) throw Errors.unauthenticated();

  // Identity comes from the JWT; STATE comes from the authoritative row, read
  // over the server's own connection. A client never tells us its own
  // verification state (rule 6).
  let data: UserRow | null;
  try {
    data = await queryOne<UserRow>(
      `select id, jurisdiction_code, age_eligibility_state, account_verified_at,
              verification_state, comfort_ceiling, locale, deleted_at
         from app.users
        where id = $1`,
      [authData.user.id],
    );
  } catch (err) {
    logError("authenticate.lookup_failed", err, { user_id: authData.user.id });
    throw Errors.internal();
  }
  if (!data || data.deleted_at) throw Errors.unauthenticated();

  return {
    userId: data.id,
    jurisdictionCode: data.jurisdiction_code,
    ageEligibilityState: data.age_eligibility_state,
    accountVerified: data.account_verified_at !== null,
    verificationState: data.verification_state,
    comfortCeiling: data.comfort_ceiling,
    locale: data.locale,
    correlationId: correlationIdFrom(req),
  };
}

/**
 * The Auth identity alone — a verified JWT, with NO domain user required.
 *
 * CR-035. This is the one thing `authenticate()` cannot return, because it throws
 * `unauthenticated` when `app.users` holds no row, and that is correct for every endpoint
 * but one. `account-provision` is the endpoint that creates the row, so it cannot require
 * it to already exist; the gate preceded the only endpoint that could pass it, which is
 * the defect CR-035 repairs.
 *
 * Exported for that single caller. Anything else using this is removing an authorization
 * check: `authenticate()` is where domain identity, jurisdiction, eligibility and
 * verification state come from, and none of them exist here.
 */
export async function authenticateAuthOnly(
  req: Request,
): Promise<{ authUserId: string; correlationId: string; contactConfirmed: boolean }> {
  const header = req.headers.get("Authorization");
  if (!header?.startsWith("Bearer ")) throw Errors.unauthenticated();

  const { data, error } = await callerClient(header.slice(7)).auth.getUser();
  if (error || !data.user) throw Errors.unauthenticated();

  // Identity comes from the VERIFIED token and nowhere else. There is deliberately no
  // parameter by which a caller could name the user to provision (rule 56) — see
  // `account-provision`, which has no `user_id` in its request body at all.
  //
  // CR-027 concept 2, read from the AUTH SERVICE'S OWN RECORD rather than claimed by
  // the caller (rule 6). A confirmation timestamp exists only where GoTrue completed an
  // email or SMS code, or a federated provider asserted a verified address. It is
  // concept 2 and strictly nothing else — it establishes no age, no identity and no
  // photo (rule 64).
  const u = data.user as { email_confirmed_at?: string; phone_confirmed_at?: string };
  return {
    authUserId: data.user.id,
    correlationId: correlationIdFrom(req),
    contactConfirmed: Boolean(u.email_confirmed_at ?? u.phone_confirmed_at),
  };
}

/**
 * Rule 14 as revised by CR-027: an account that is not AGE ELIGIBLE is inert and
 * invisible. Enforced at the service boundary, never in the client.
 *
 * The gate is age eligibility, not the assurance-attempt state. A user can have a
 * completed assurance attempt and still not be eligible, and -- far more commonly in MVP
 * -- can be eligible with no assurance attempt at all.
 */
/**
 * M11-A (CR-047). The person's OWN request against an approved restriction. The capability an
 * endpoint serves comes from `restriction.ts`; whether it is refused comes from the server
 * (`app.restricted_for`, the approved matrix). `account_restricted` names nothing else — the
 * person's notice (`restriction-status`) carries the kind, category and dates.
 */
export async function requireNotRestricted(name: string, caller: Caller): Promise<void> {
  if (!(name in RESTRICTION_TARGETS)) {
    // An unclassified endpoint is a build defect, and it fails closed.
    throw new DomainError("endpoint_unclassified", 500);
  }
  const capability = RESTRICTION_TARGETS[name];
  if (capability === null) return;
  const rows = await callFn<{ restricted_for: boolean }>("app.restricted_for", {
    p_user: caller.userId,
    p_capability: capability,
  });
  if (rows[0]?.restricted_for === true) throw new DomainError("account_restricted", 403);
}

/**
 * CR-055. The person's OWN request while their jurisdiction is suspended. Asked BEFORE the restriction
 * gate so a suspension is never presented as an account restriction (no SF-09, nothing to appeal). A
 * protected endpoint (capability `null`) is never refused here. What the jurisdiction permits is policy
 * data read by `app.jurisdiction_interaction_permitted`; the counterparty side is answered inside the
 * domain functions by `app.restricted_for`, whose refusal names nothing.
 */
export async function requireJurisdictionAvailable(name: string, caller: Caller): Promise<void> {
  if (!(name in RESTRICTION_TARGETS)) {
    throw new DomainError("endpoint_unclassified", 500);
  }
  if (RESTRICTION_TARGETS[name] === null) return;
  const rows = await callFn<{ jurisdiction_interaction_permitted: boolean }>(
    "app.jurisdiction_interaction_permitted",
    { p_user: caller.userId },
  );
  if (rows[0]?.jurisdiction_interaction_permitted !== true) {
    throw new DomainError("jurisdiction_unavailable", 403);
  }
}

/**
 * CR-051 (F1). Server-enforced throttling — a THIRD gate, after eligibility and restriction and
 * inside neither. Which buckets an endpoint draws on comes from `ratelimit.ts` (protected safety
 * paths draw on none); the ceilings are policy rows read by `app.rate_limit_take`. An unlisted
 * endpoint fails closed. An over-limit request is refused before the handler does any work, and
 * the refusal names only the bucket in the operational log — never content or a target.
 */
export async function enforceRateLimit(name: string, caller: Caller): Promise<void> {
  if (!(name in RATE_BUCKETS)) throw new DomainError("endpoint_unclassified", 500);
  const buckets = RATE_BUCKETS[name];
  if (buckets === null) return;
  const rows = await callFn<{ allowed: boolean; bucket: string | null }>("app.rate_limit_take", {
    p_user: caller.userId,
    p_buckets: buckets.join(","),
  });
  if (rows[0]?.allowed !== true) {
    log.warn("request.rate_limited", {
      function: name,
      bucket: rows[0]?.bucket ?? null,
      correlation_id: caller.correlationId,
      user_id: caller.userId,
    });
    throw new DomainError("rate_limited", 429);
  }
}

export function requireAgeEligible(caller: Caller): void {
  if (caller.ageEligibilityState !== "eligible") throw Errors.notEligible();
}

/** CR-027 concept 2, checked separately. Never a substitute for age eligibility. */
export function requireAccountVerified(caller: Caller): void {
  if (!caller.accountVerified) throw Errors.accountNotVerified();
}

// ---------------------------------------------------------------- policy resolution
export interface ResolvedPolicy {
  jurisdictionCode: string;
  policyId: string;
  policyVersion: number;
  releaseState: "dev" | "internal" | "closed_beta" | "public";
  ageFloor: number;
  drinkingAge: number | null;
  contentCeiling: string;
  cacheToken: string;
}

/**
 * Policy cache with the invalidation contract from TDD E6: short bounded TTL, and every
 * policy write advances a version token that invalidates the cache. The token is checked
 * before a cached entry is trusted, so a stale entry can never produce a decision.
 */
const POLICY_TTL_MS = 30_000;
const policyCache = new Map<string, { at: number; token: string; value: ResolvedPolicy }>();
let cachedToken: { at: number; token: string } | null = null;

async function currentPolicyToken(): Promise<string> {
  if (cachedToken && Date.now() - cachedToken.at < POLICY_TTL_MS) return cachedToken.token;
  let row: { token: string } | null = null;
  try {
    row = await queryOne<{ token: string }>(
      "select token from policy.cache_token where id = true",
    );
  } catch (err) {
    logError("policy.token_read_failed", err);
    throw Errors.noPolicy();
  }
  if (!row) {
    logError("policy.token_read_failed", new Error("no cache token row"));
    throw Errors.noPolicy();
  }
  cachedToken = { at: Date.now(), token: row.token };
  return row.token;
}

export async function resolvePolicy(
  _db: unknown,
  jurisdictionCode: string,
): Promise<ResolvedPolicy> {
  const token = await currentPolicyToken();
  const hit = policyCache.get(jurisdictionCode);
  if (hit && hit.token === token && Date.now() - hit.at < POLICY_TTL_MS) {
    log.debug("policy.cache_hit", { jurisdiction_code: jurisdictionCode, cache_hit: true });
    return hit.value;
  }

  let rows: Record<string, never>[] = [];
  try {
    rows = await callFn("policy.resolve", { p_jurisdiction: jurisdictionCode });
  } catch (err) {
    // Fails closed. An unresolvable jurisdiction is never treated as permissive.
    logError("policy.resolve_failed", err, { jurisdiction_code: jurisdictionCode });
    throw Errors.noPolicy();
  }
  if (rows.length === 0) {
    logError("policy.resolve_failed", new Error("no policy in force"), {
      jurisdiction_code: jurisdictionCode,
    });
    throw Errors.noPolicy();
  }

  const row = rows[0] as Record<string, never>;
  const value: ResolvedPolicy = {
    jurisdictionCode: row.jurisdiction_code,
    policyId: row.policy_id,
    policyVersion: row.policy_version,
    releaseState: row.release_state,
    ageFloor: row.age_floor,
    drinkingAge: row.drinking_age,
    contentCeiling: row.content_ceiling,
    cacheToken: row.cache_token,
  };
  policyCache.set(jurisdictionCode, { at: Date.now(), token, value });
  return value;
}

/** Per-pair rules take the stricter of the two (rule 11). Resolved once, in the database. */
export async function pairCeiling(
  _db: unknown,
  jurisdictionA: string,
  jurisdictionB: string,
  mutuallyAccepted: string,
): Promise<{
  effectiveCeiling: string;
  policyAId: string;
  policyAVersion: number;
  policyBId: string;
  policyBVersion: number;
}> {
  let rows: Record<string, never>[] = [];
  try {
    rows = await callFn("policy.pair_ceiling", {
      p_jurisdiction_a: jurisdictionA,
      p_jurisdiction_b: jurisdictionB,
      p_accepted: mutuallyAccepted,
    });
  } catch (err) {
    logError("policy.pair_ceiling_failed", err);
    throw Errors.noPolicy();
  }
  if (rows.length === 0) {
    logError("policy.pair_ceiling_failed", new Error("no pair ceiling"));
    throw Errors.noPolicy();
  }
  const row = rows[0] as Record<string, never>;
  return {
    effectiveCeiling: row.effective_ceiling,
    policyAId: row.policy_a_id,
    policyAVersion: row.policy_a_version,
    policyBId: row.policy_b_id,
    policyBVersion: row.policy_b_version,
  };
}

// ---------------------------------------------------------------- handler wrapper
/**
 * `db` is the direct connection's helper surface, not a Data API client. It is
 * passed rather than imported at each call site so that a handler cannot reach
 * the database without going through this wrapper's authentication and gating.
 */
export interface Db {
  callFn: typeof callFn;
  query: typeof query;
  queryOne: typeof queryOne;
}

export const domainDb: Db = { callFn, query, queryOne };

export type Handler = (req: Request, caller: Caller, db: Db) => Promise<Response>;

export interface HandlerOptions {
  /**
   * Most endpoints are gated on AGE ELIGIBILITY. Opt out explicitly, never by omission
   * (rule 14) -- a handler that forgets is gated, not open.
   */
  requiresAgeEligibility?: boolean;
  name: string;
}

export function serve(opts: HandlerOptions, handler: Handler): void {
  Deno.serve(async (req: Request) => {
    const started = Date.now();
    let caller: Caller | null = null;
    try {
      assertRegionPinned(opts.name);
      caller = await authenticate(req);
      if (opts.requiresAgeEligibility !== false) requireAgeEligible(caller);
      // M11-A (CR-047). A SECOND gate beside eligibility, never inside it (rule 63). Unlisted
      // endpoint: refused, not open (fail closed). Read live on every call.
      // CR-055. The jurisdiction gate comes first: a suspended jurisdiction is not a restriction.
      await requireJurisdictionAvailable(opts.name, caller);
      await requireNotRestricted(opts.name, caller);
      await enforceRateLimit(opts.name, caller);

      const res = await handler(req, caller, domainDb);
      log.info("request.completed", {
        function: opts.name,
        status: res.status,
        duration_ms: Date.now() - started,
        correlation_id: caller.correlationId,
        user_id: caller.userId,
      });
      return res;
    } catch (err) {
      const de = err instanceof DomainError ? err : Errors.internal();
      if (!(err instanceof DomainError)) {
        logError("request.unhandled", err, {
          function: opts.name,
          correlation_id: caller?.correlationId,
        });
      } else {
        log.warn("request.rejected", {
          function: opts.name,
          error_code: de.code,
          status: de.status,
          correlation_id: caller?.correlationId,
          user_id: caller?.userId,
        });
      }
      return json({ error: de.code, correlation_id: caller?.correlationId }, de.status);
    }
  });
}

/**
 * CR-035. The wrapper for the ONE endpoint that may run before a domain user exists.
 *
 * Identical to `serve()` in region pinning, error mapping and logging, and different in
 * exactly one respect: it resolves the Auth identity without requiring `app.users`. It is
 * a named exception with a single caller, not an option on the ordinary wrapper — an
 * option would be one boolean away from switching off authorization everywhere, and a
 * handler that forgets must be gated rather than open (the same reasoning as
 * `requiresAgeEligibility`).
 */
export function serveUnprovisioned(
  opts: { name: string },
  handler: (
    req: Request,
    identity: { authUserId: string; correlationId: string; contactConfirmed: boolean },
    db: Db,
  ) => Promise<Response>,
): void {
  Deno.serve(async (req: Request) => {
    const started = Date.now();
    // The annotation now names what authenticateAuthOnly returns (contactConfirmed included); it used to
    // hide that field from the type checker while the handler read it at runtime.
    let identity: { authUserId: string; correlationId: string; contactConfirmed: boolean } | null =
      null;
    try {
      assertRegionPinned(opts.name);
      identity = await authenticateAuthOnly(req);

      const res = await handler(req, identity, domainDb);
      log.info("request.completed", {
        function: opts.name,
        status: res.status,
        duration_ms: Date.now() - started,
        correlation_id: identity.correlationId,
        user_id: identity.authUserId,
      });
      return res;
    } catch (err) {
      return errorResponse(err, opts.name, identity?.correlationId, identity?.authUserId);
    }
  });
}

/**
 * CR-035. The wrapper for an endpoint with NO authentication at all.
 *
 * One caller: `jurisdiction-resolve`, which must run before an account exists and
 * therefore before any identity does. It reads an approved public projection and nothing
 * else — `app.public_jurisdiction`, a display name and two booleans. It must never grow a
 * path to anything a caller could not already see.
 */
export function servePublic(
  opts: { name: string },
  handler: (req: Request, correlationId: string, db: Db) => Promise<Response>,
): void {
  Deno.serve(async (req: Request) => {
    const started = Date.now();
    const correlationId = correlationIdFrom(req);
    try {
      assertRegionPinned(opts.name);
      const res = await handler(req, correlationId, domainDb);
      log.info("request.completed", {
        function: opts.name,
        status: res.status,
        duration_ms: Date.now() - started,
        correlation_id: correlationId,
      });
      return res;
    } catch (err) {
      return errorResponse(err, opts.name, correlationId, undefined);
    }
  });
}

/** The shared tail of all three wrappers. Server prose never reaches a caller. */
function errorResponse(
  err: unknown,
  fnName: string,
  correlationId: string | undefined,
  userId: string | undefined,
): Response {
  const de = err instanceof DomainError ? err : Errors.internal();
  if (!(err instanceof DomainError)) {
    logError("request.unhandled", err, { function: fnName, correlation_id: correlationId });
  } else {
    log.warn("request.rejected", {
      function: fnName,
      error_code: de.code,
      status: de.status,
      correlation_id: correlationId,
      user_id: userId,
    });
  }
  return json({ error: de.code, correlation_id: correlationId }, de.status);
}

/**
 * D-M5-06: functions touching personal data must be pinned to ca-central-1, because the
 * platform default is global execution. An unpinned function is a residency defect, so it
 * refuses to serve rather than quietly running in the wrong country.
 *
 * EXPORTED because two functions -- assurance-callback and jobs-maintenance -- are
 * authenticated by shared secret rather than a user JWT, so they call Deno.serve directly
 * and do NOT go through serve(). They were therefore bypassing this guard and executing
 * in us-east-1 when invoked with x-region, which the hosted verification caught. Any
 * function that does not use serve() MUST call this itself as its first action.
 */
export function assertRegionPinned(fnName: string): void {
  const region = Deno.env.get("SB_REGION") ?? Deno.env.get("DENO_REGION");
  if (!region) return; // local dev has no region header
  if (region !== EXPECTED_REGION) {
    log.error("region.not_pinned", { function: fnName, region });
    throw new DomainError("region_not_pinned", 503);
  }
}

export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}
