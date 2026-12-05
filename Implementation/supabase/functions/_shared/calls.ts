/**
 * calls.ts — the one place a decision becomes a provider credential.
 *
 * Three endpoints need "the caller may join this call, here is how": `calls-start`,
 * `calls-accept` and `calls-token` (the reconnect path). The sequence is identical in all
 * three and is written once, because the ORDER is the security property:
 *
 *     1. app.call_join_grant  — re-reads eligibility, refuses an ended call, refuses a
 *                               recipient who has not accepted, and returns a room and an
 *                               identity. NO credential.
 *     2. mintJoinToken        — signs exactly that, scoped to that room, that participant
 *                               and a few minutes.
 *
 * Reversed — mint first, check after — the token would already exist when the refusal
 * happened, which is how a leaked credential gets created by a function that returned 403.
 *
 * It is also why there is no "refresh" that trusts an old token: the reconnect path runs
 * step 1 again from scratch, so a block placed mid-call stops the next reconnect (0053,
 * suite 290 §D).
 */

import { type Caller, type Db, DomainError, Errors } from "./domain.ts";
import { classify, SqlState } from "./game.ts";
import {
  type CallMedium,
  mintJoinToken,
  providerConfig,
  ProviderNotConfigured,
} from "./livekit.ts";

export interface GrantRow {
  room_name: string;
  identity: string;
  medium: CallMedium;
  e2ee_key: string | null;
  can_publish: boolean;
  ttl_seconds: number;
}

export interface JoinPayload {
  url: string;
  token: string;
  expires_in: number;
  /** The shared media key. Both participants receive the same one; the provider never does. */
  e2ee_key: string | null;
}

/**
 * Re-checks the call and mints a token for it, or throws a DomainError.
 *
 * `call_over` and `not_accepted` are both 409: they are states, not authorization
 * failures, and a client that gets one should re-read the call rather than re-authenticate.
 * A refused eligibility check is 403 with NO reason attached — the domain function already
 * collapses a block with an ineligible counterparty, and splitting them here would undo it.
 */
export async function issueJoinToken(
  db: Db,
  caller: Caller,
  callId: string,
): Promise<JoinPayload> {
  let rows: GrantRow[] = [];
  try {
    rows = await db.callFn("app.call_join_grant", {
      p_actor: caller.userId,
      p_call_id: callId,
    });
  } catch (err) {
    classify(err, "call.grant", caller, {
      [SqlState.insufficientPrivilege]: new DomainError("call_unavailable", 403),
      [SqlState.noData]: new DomainError("not_found", 404),
      [SqlState.noDataStandard]: new DomainError("not_found", 404),
      // 0053 raises invalid_parameter_value for BOTH "the call is over" and "accept
      // first". They are deliberately not split: the client's next move is the same in
      // either case — re-read app.call_status, which is authoritative — and a caller who
      // could tell them apart could tell whether a call they were not in had been
      // answered.
      [SqlState.invalidParameter]: new DomainError("call_not_joinable", 409),
    });
  }

  const g = rows[0];
  if (!g) throw Errors.notFound();

  let minted;
  try {
    minted = await mintJoinToken({
      config: providerConfig(),
      room: g.room_name,
      identity: g.identity,
      medium: g.medium,
      ttlSeconds: Number(g.ttl_seconds),
      callId,
      correlationId: caller.correlationId,
    });
  } catch (err) {
    if (err instanceof ProviderNotConfigured) {
      // DISTINGUISHED ON PURPOSE, and it is the honest answer during M8-D: the call is
      // permitted and the product is working, but no provider credential is provisioned.
      // Returning `call_unavailable` here would make a missing configuration look like a
      // refused authorization, which is the one confusion that would hide a real defect.
      throw new DomainError("calling_not_configured", 503);
    }
    throw err;
  }

  return {
    url: minted.url,
    token: minted.token,
    expires_in: minted.expiresInSeconds,
    e2ee_key: g.e2ee_key,
  };
}
