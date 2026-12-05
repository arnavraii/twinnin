/**
 * livekit.ts — the ONLY file in this codebase that knows which calling provider was
 * selected.
 *
 * The product owner selected LiveKit at the M8-D gate (M8D-Provider-Decision rev 2) and
 * authorized development integration. The instruction that shaped this file is:
 *
 *     "LiveKit must never decide TWINNIN eligibility. Implement server-side short-lived
 *      LiveKit token minting only after eligibility passes. Tokens must be scoped to the
 *      specific call/room and participant. No reusable/general LiveKit credentials in
 *      Flutter."
 *
 * So the shape is deliberately one-directional:
 *
 *     app.call_eligibility  ->  app.call_join_grant  ->  mintJoinToken()  ->  the client
 *
 * Nothing flows the other way. There is no code path on which a provider response, a
 * provider error, a webhook or a room state could make a call permitted — the decision is
 * already made and signed before the provider is involved at all. If LiveKit were replaced
 * tomorrow, this file changes and nothing in `app` does.
 *
 * **THE SECRET IS HERE AND NOWHERE ELSE.** It is not in the database (0053 returns a room
 * and an identity, never a credential) and it is not in the Flutter bundle. The client
 * receives a token minted for one room, one participant and a few minutes.
 *
 * **WHAT THE TOKEN CANNOT DO**, and this is the useful part. A LiveKit grant is a
 * capability list, so the MVP privacy defaults are enforced by what the token omits rather
 * than by the client choosing to behave:
 *
 *   * `roomRecord: false` — the participant cannot start an egress. Recording is off, and
 *     a client that asked for it would be refused by the provider, not trusted not to ask.
 *   * `roomAdmin`, `roomCreate`, `roomList`, `ingressAdmin` all false — a token admits one
 *     person to one room and confers no control over it or visibility of any other.
 *   * `canPublishSources` is restricted to the call's MEDIUM. A voice call's token may
 *     publish a microphone and nothing else, so "voice" is not a client-side convention
 *     that a modified build could ignore — the server will not accept the camera track.
 *   * `screen_share` is never in that list, in either medium.
 *   * `canPublishData: false` — no data channel. A data channel is an unlogged,
 *     unmoderated side channel between two users and nothing in the product needs one.
 *
 * **TRANSCRIPTION** is not requested anywhere and is off by default; there is no agent, no
 * `roomAgent` grant and nowhere to put a transcript (0053 §I asserts the absence).
 */

import { log } from "./log.ts";

/** Minted per call by `app.start_call` and never reused. */
export type CallMedium = "voice" | "video";

export interface LiveKitConfig {
  url: string;
  apiKey: string;
  apiSecret: string;
}

export interface JoinToken {
  /** The signed JWT. Short-lived, single room, single participant. */
  token: string;
  /** Where to present it. Configuration, not a secret. */
  url: string;
  expiresInSeconds: number;
}

export class ProviderNotConfigured extends Error {
  constructor(missing: string) {
    super(
      `the calling provider is not configured: ${missing} is unset. ` +
        `M8-D is development integration only; production calling is behind the ` +
        `contractual gate (written LiveKit answers, Scale activation, Canadian region ` +
        `pinning, C17) and no credential is provisioned until it closes.`,
    );
    this.name = "ProviderNotConfigured";
  }
}

/**
 * Reads the provider configuration, refusing to run on a development placeholder in
 * production.
 *
 * The same pattern as `TWINNIN_ASSURANCE_PROVIDER=stub` and `TWINNIN_PUSH_PROVIDER=stub`:
 * a development default must not be able to become a quiet production configuration. The
 * local self-hosted LiveKit used for M8-D development ships with the well-known key pair
 * `devkey` / `secret`, which is public knowledge — in production it would admit anybody to
 * any room. So it throws rather than signs.
 */
export function providerConfig(): LiveKitConfig {
  const url = Deno.env.get("LIVEKIT_URL") ?? "";
  const apiKey = Deno.env.get("LIVEKIT_API_KEY") ?? "";
  const apiSecret = Deno.env.get("LIVEKIT_API_SECRET") ?? "";

  if (!url) throw new ProviderNotConfigured("LIVEKIT_URL");
  if (!apiKey) throw new ProviderNotConfigured("LIVEKIT_API_KEY");
  if (!apiSecret) throw new ProviderNotConfigured("LIVEKIT_API_SECRET");

  const isProduction = (Deno.env.get("TWINNIN_ENV") ?? "dev") === "production";
  if (isProduction) {
    if (apiKey === "devkey" || apiSecret === "secret") {
      throw new Error(
        "refusing to sign a call token with the LiveKit development key pair in " +
          "production: devkey/secret is published in LiveKit's own documentation",
      );
    }
    if (!url.startsWith("wss://")) {
      throw new Error(
        "refusing to sign a call token for a non-TLS signalling URL in production",
      );
    }
  }
  return { url, apiKey, apiSecret };
}

/** Which track sources a participant may publish, from the call's medium. */
function publishSources(medium: CallMedium): string[] {
  // SCREEN SHARE IS IN NEITHER LIST. Nothing in the product offers it, and a grant that
  // permitted it would let a modified client share a screen into a dating call.
  return medium === "video" ? ["camera", "microphone"] : ["microphone"];
}

function b64url(bytes: Uint8Array): string {
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function b64urlText(text: string): string {
  return b64url(new TextEncoder().encode(text));
}

/**
 * Signs a LiveKit access token for ONE participant in ONE room.
 *
 * HS256, which is what LiveKit verifies with the API secret. Written out rather than taken
 * from the server SDK: this is a 40-line JWT, and `livekit-server-sdk` is a Node package
 * whose transitive dependencies would all become part of an edge function that touches
 * personal data. The grant is small enough to read, which is the point — every capability
 * the token does NOT carry is visible in one screen.
 *
 * `grant` comes from `app.call_join_grant`, which has already re-read eligibility. This
 * function does NOT decide anything; it serialises a decision.
 */
export async function mintJoinToken(args: {
  config: LiveKitConfig;
  room: string;
  identity: string;
  medium: CallMedium;
  ttlSeconds: number;
  /** For the operational log line. An opaque uuid. */
  callId: string;
  correlationId: string;
}): Promise<JoinToken> {
  const now = Math.floor(Date.now() / 1000);
  // Clamped, so a future caller cannot widen the window by passing a large number. The
  // domain function returns 300; this is the ceiling, not the value.
  const ttl = Math.min(Math.max(args.ttlSeconds, 30), 600);

  const header = { alg: "HS256", typ: "JWT" };
  const payload = {
    iss: args.config.apiKey,
    // The participant identity, which is the user's opaque id. No display name: the
    // provider has no reason to hold one (and `name` would appear in every other
    // participant's room state).
    sub: args.identity,
    // A LiveKit access token's `jti` must be unique per token; the identity plus the issue
    // time is enough and introduces no new identifier.
    jti: `${args.identity}:${now}`,
    nbf: now - 5, // a little clock tolerance, and no more
    exp: now + ttl,
    video: {
      room: args.room,
      // THE ONLY CAPABILITY THIS TOKEN GRANTS: join this one room.
      roomJoin: true,
      canPublish: true,
      canSubscribe: true,
      // Everything below is false ON PURPOSE and is listed rather than omitted, so the
      // MVP privacy defaults are readable as code instead of inferred from a default.
      canPublishData: false,
      canUpdateOwnMetadata: false,
      roomRecord: false,
      roomAdmin: false,
      roomCreate: false,
      roomList: false,
      ingressAdmin: false,
      hidden: false,
      canPublishSources: publishSources(args.medium),
    },
  };

  const signingInput = `${b64urlText(JSON.stringify(header))}.${
    b64urlText(JSON.stringify(payload))
  }`;

  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(args.config.apiSecret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(signingInput),
  );

  // NOTHING ABOUT THE TOKEN, THE ROOM OR THE KEY IS LOGGED — the room and e2ee families
  // are denied in log.ts, and the token is denied by the credential family. What is logged
  // is that a grant happened, for whom, on which call, for how long: enough to answer "why
  // could they not join" without being enough to join (rule 50).
  log.info("call.token_minted", {
    user_id: args.identity,
    call_id: args.callId,
    correlation_id: args.correlationId,
    medium: args.medium,
    duration_ms: ttl * 1000,
  });

  return {
    token: `${signingInput}.${b64url(new Uint8Array(signature))}`,
    url: args.config.url,
    expiresInSeconds: ttl,
  };
}
