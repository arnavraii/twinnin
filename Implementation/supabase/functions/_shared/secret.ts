/**
 * secret.ts — shared-secret checks for the endpoints a scheduler or a provider calls, not a person
 * (M11-F F4 / F5).
 *
 * **Timing-safe.** Both values are hashed to SHA-256 and the two 32-byte digests are compared with
 * a loop whose length never depends on the input, so neither the secret's bytes nor its length can
 * be recovered from response time. A plain `!==` returns at the first differing character.
 *
 * **One refusal shape for scheduled jobs** (`jobs-maintenance`, `checkins-dispatch`,
 * `notifications-dispatch`): an opaque `200 {"error":"unavailable"}` — the shape M5 approved for
 * `jobs-maintenance`. The authorization semantics are unchanged: no secret, no work. The provider
 * callback (`assurance-callback`) keeps its own approved constant-length response and uses only the
 * comparison from here.
 */

const encoder = new TextEncoder();

export async function secretMatches(presented: string, expected: string | undefined): Promise<boolean> {
  // A missing configured secret refuses everything — including an empty presented value.
  if (!expected) return false;
  const [a, b] = await Promise.all([
    crypto.subtle.digest("SHA-256", encoder.encode(presented)),
    crypto.subtle.digest("SHA-256", encoder.encode(expected)),
  ]);
  const x = new Uint8Array(a);
  const y = new Uint8Array(b);
  let diff = 0;
  for (let i = 0; i < 32; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

/** The scheduled-job secret header, checked against `TWINNIN_JOB_SECRET`. */
export function jobSecretValid(req: Request): Promise<boolean> {
  return secretMatches(req.headers.get("x-job-secret") ?? "", Deno.env.get("TWINNIN_JOB_SECRET"));
}

/** The one refusal every scheduled job returns. */
export function jobRefusal(): Response {
  return new Response(JSON.stringify({ error: "unavailable" }), {
    status: 200,
    headers: { "content-type": "application/json" },
  });
}
