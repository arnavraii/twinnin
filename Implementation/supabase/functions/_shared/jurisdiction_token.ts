/**
 * jurisdiction_token.ts — CR-035.
 *
 * D-UX-02 requires jurisdiction to resolve BEFORE account creation, which means the only
 * party holding the resolved jurisdiction at provisioning time is the client. CR-035 is
 * explicit that an arbitrary jurisdiction code supplied by a client is **not sufficient
 * evidence**, so the resolution step issues a short-lived server-signed result and
 * `account-provision` verifies it.
 *
 * This is the narrowest mechanism that meets that bar: an HMAC over the jurisdiction code
 * and an expiry, with a server-held secret. No session, no new table, no new dependency.
 * It is **not** a bearer credential and grants nothing on its own — it attests that THIS
 * server resolved THIS jurisdiction recently, and the caller still has to authenticate.
 *
 * It is deliberately **not** bound to a user: it is issued before authentication exists,
 * which is the whole point of the pre-auth step. Binding would require the very identity
 * the step precedes. The consequence is stated rather than hidden: a token can be reused
 * by whoever holds it within its lifetime, which buys an attacker nothing they could not
 * get by calling the public endpoint themselves.
 *
 * **Rule 50.** Nothing here logs a token, and the failure reasons returned to a caller are
 * one opaque code — a verifier that says WHY it refused is an oracle.
 */

const SECRET = Deno.env.get("TWINNIN_JURISDICTION_SECRET") ?? "";

/** Ten minutes. Long enough to finish a sign-in, short enough to be uninteresting. */
const TTL_SECONDS = 600;

function b64url(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes))
    .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function unb64url(s: string): Uint8Array {
  const pad = s.replace(/-/g, "+").replace(/_/g, "/");
  const bin = atob(pad + "=".repeat((4 - pad.length % 4) % 4));
  return Uint8Array.from(bin, (c) => c.charCodeAt(0));
}

async function key(): Promise<CryptoKey> {
  if (!SECRET) {
    // Fails closed and loudly at the point of use. A signer with an empty secret would
    // produce tokens anyone could forge, which is worse than not issuing one.
    throw new Error("TWINNIN_JURISDICTION_SECRET is not configured");
  }
  return await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(SECRET),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign", "verify"],
  );
}

export interface JurisdictionClaim {
  jurisdictionCode: string;
  expiresAt: number;
}

/** Issues a resolution result. Called only by the public resolve endpoint. */
export async function issueJurisdictionToken(code: string): Promise<string> {
  const payload = JSON.stringify({
    j: code,
    exp: Math.floor(Date.now() / 1000) + TTL_SECONDS,
  });
  const body = b64url(new TextEncoder().encode(payload));
  const mac = await crypto.subtle.sign("HMAC", await key(), new TextEncoder().encode(body));
  return `${body}.${b64url(new Uint8Array(mac))}`;
}

/**
 * Verifies a resolution result and returns its claim, or null.
 *
 * Null for every failure — forged, tampered, expired, malformed, absent. The caller maps
 * all of them to one refusal, because distinguishing "expired" from "bad signature" tells
 * a forger which half to work on.
 */
export async function verifyJurisdictionToken(
  token: string | undefined | null,
): Promise<JurisdictionClaim | null> {
  if (!token || typeof token !== "string") return null;
  const dot = token.indexOf(".");
  if (dot <= 0 || dot === token.length - 1) return null;

  const body = token.slice(0, dot);
  let mac: Uint8Array;
  try {
    mac = unb64url(token.slice(dot + 1));
  } catch {
    return null;
  }

  // `crypto.subtle.verify` is constant-time; a hand-rolled string comparison of the two
  // signatures would not be.
  let ok = false;
  try {
    ok = await crypto.subtle.verify(
      "HMAC",
      await key(),
      mac as Uint8Array<ArrayBuffer>,
      new TextEncoder().encode(body),
    );
  } catch {
    return null;
  }
  if (!ok) return null;

  let claim: { j?: unknown; exp?: unknown };
  try {
    claim = JSON.parse(new TextDecoder().decode(unb64url(body)));
  } catch {
    return null;
  }

  const code = claim.j;
  const exp = claim.exp;
  if (typeof code !== "string" || typeof exp !== "number") return null;
  // Signed but stale. The signature being valid is exactly why the expiry has to be
  // checked here rather than trusted to have been checked somewhere upstream.
  if (exp * 1000 <= Date.now()) return null;
  if (!/^(CA|US)-[A-Z]{2}$/.test(code)) return null;

  return { jurisdictionCode: code, expiresAt: exp };
}
