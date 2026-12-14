/**
 * Private media, and the signatures that reach it.
 *
 * **There is no public URL for a profile photo.** The bucket is private; every
 * read and every write goes through a signature this server mints, scoped to one
 * object and valid for minutes (rule 47 — personal media is signed and
 * non-cached). A path is not a capability: knowing where an object lives grants
 * nothing.
 *
 * **Rule 50.** A signed URL is a bearer credential for a photograph of a real
 * person. It is never logged, never put in an analytics property and never
 * carried in an error. Nothing in this file writes to the log.
 */

const BUCKET = "profile-media";

/** Minutes, not hours. Long enough to load a screen, short enough to be useless later. */
const READ_TTL_SECONDS = 300;
const UPLOAD_TTL_SECONDS = 120;

function serviceHeaders(): HeadersInit {
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  return {
    "authorization": `Bearer ${key}`,
    "apikey": key,
    "content-type": "application/json",
  };
}

/**
 * The same credentials WITHOUT a content type, for a DELETE. Storage refuses a body-less request that declares
 * `application/json` ("Body cannot be empty", 400) — found by CR-066's hosted run (2026-11-28): every object delete
 * sent through `serviceHeaders()` had been failing, so a rejected photo's object was never actually removed.
 */
function deleteHeaders(): HeadersInit {
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  return { "authorization": `Bearer ${key}`, "apikey": key };
}

function base(): string {
  return (Deno.env.get("SUPABASE_URL") ?? "").replace(/\/$/, "");
}

/**
 * The object key for one user's photo.
 *
 * **The owner's id is the first path segment**, so a key is self-describing and
 * a storage policy can be written against it. The rest is random: a predictable
 * key would let someone who learned the scheme ask for a signature on a specific
 * object, and the only thing standing between them and the photo would be the
 * check that they own it.
 */
export function objectKey(userId: string, extension: string): string {
  return `${userId}/${crypto.randomUUID()}.${extension}`;
}

export function extensionFor(contentType: string): string | null {
  switch (contentType) {
    case "image/jpeg":
      return "jpg";
    case "image/png":
      return "png";
    case "image/webp":
      return "webp";
    default:
      return null;
  }
}

/** A one-object, short-lived upload URL. */
export async function signUpload(path: string): Promise<string | null> {
  const res = await fetch(
    `${base()}/storage/v1/object/upload/sign/${BUCKET}/${path}`,
    {
      method: "POST",
      headers: serviceHeaders(),
      body: JSON.stringify({ expiresIn: UPLOAD_TTL_SECONDS }),
    },
  );
  if (!res.ok) return null;
  const body = await res.json().catch(() => null) as { url?: string } | null;
  return body?.url ? `${base()}/storage/v1${body.url}` : null;
}

/** A one-object, short-lived read URL. */
export async function signRead(path: string): Promise<string | null> {
  const res = await fetch(`${base()}/storage/v1/object/sign/${BUCKET}/${path}`, {
    method: "POST",
    headers: serviceHeaders(),
    body: JSON.stringify({ expiresIn: READ_TTL_SECONDS }),
  });
  if (!res.ok) return null;
  const body = await res.json().catch(() => null) as { signedURL?: string } | null;
  return body?.signedURL ? `${base()}/storage/v1${body.signedURL}` : null;
}

/** Deletes the object. Used when media is removed or rejected. */
export async function removeObject(path: string): Promise<boolean> {
  const res = await fetch(`${base()}/storage/v1/object/${BUCKET}/${path}`, {
    method: "DELETE",
    headers: deleteHeaders(),
  });
  return res.ok;
}

/**
 * M11-B: removal with an outcome a retry can rely on. `absent` — the object is already gone (a previous
 * attempt succeeded, or it never landed) — is a successful end state for an idempotent cleanup; anything
 * else that is not a 2xx is `failed`, never assumed done. The path is never logged (rule 50).
 */
export type RemoveOutcome = "removed" | "absent" | "failed";

export async function removeObjectOutcome(path: string): Promise<RemoveOutcome> {
  let res: Response;
  try {
    res = await fetch(`${base()}/storage/v1/object/${BUCKET}/${path}`, {
      method: "DELETE",
      headers: deleteHeaders(),
    });
  } catch {
    return "failed";
  }
  if (res.ok) return "removed";
  const body = await res.text().catch(() => "");
  // Storage answers a missing object with 404, or 400 carrying `"error":"not_found"`.
  if (res.status === 404 || /"(error|statusCode)"\s*:\s*"(not_found|404)"/.test(body)) {
    return "absent";
  }
  return "failed";
}

export const MEDIA_BUCKET = BUCKET;

// ---------------------------------------------------------------- SECRET SPARK (0127)
/**
 * The PRIVATE bucket for Secret Spark images (owner, 2026-12-04). Never public; never `profile-media`. A read is signed
 * ONLY after `app.secret_spark_access` (or the owner's own path) said yes, and only for SECRET_READ_TTL seconds: an
 * already-issued link stays usable until it expires, which is why it is this short. Revocation therefore takes effect
 * for every request after it, and within SECRET_READ_TTL for a link already handed out — never "instantly" for a copy
 * already downloaded or photographed, and nothing here claims otherwise.
 */
export const SECRET_BUCKET = "secret-spark";
export const SECRET_READ_TTL = 60;

export async function signSecretUpload(path: string): Promise<string | null> {
  const res = await fetch(`${base()}/storage/v1/object/upload/sign/${SECRET_BUCKET}/${path}`, {
    method: "POST",
    headers: serviceHeaders(),
    body: JSON.stringify({ expiresIn: UPLOAD_TTL_SECONDS }),
  });
  if (!res.ok) return null;
  const body = await res.json().catch(() => null) as { url?: string } | null;
  return body?.url ? `${base()}/storage/v1${body.url}` : null;
}

export async function signSecretRead(path: string): Promise<string | null> {
  const res = await fetch(`${base()}/storage/v1/object/sign/${SECRET_BUCKET}/${path}`, {
    method: "POST",
    headers: serviceHeaders(),
    body: JSON.stringify({ expiresIn: SECRET_READ_TTL }),
  });
  if (!res.ok) return null;
  const body = await res.json().catch(() => null) as { signedURL?: string } | null;
  return body?.signedURL ? `${base()}/storage/v1${body.signedURL}` : null;
}

// ---------------------------------------------------------------- VIDEO VERIFICATION (0140, CR-085)
/**
 * Two PRIVATE buckets with their own lifecycle. `verification-captures` holds a guided capture only until its manual
 * decision (then it is deleted); `training-captures` is written ONLY where every legal key is recorded (none is). A
 * capture is read only by the owner-only reviewer, through a link that lives VERIFICATION_READ_TTL seconds.
 */
export const VERIFICATION_BUCKET = "verification-captures";
export const TRAINING_BUCKET = "training-captures";
export const VERIFICATION_READ_TTL = 120;

export async function signVerificationUpload(path: string): Promise<string | null> {
  const res = await fetch(`${base()}/storage/v1/object/upload/sign/${VERIFICATION_BUCKET}/${path}`, {
    method: "POST",
    headers: serviceHeaders(),
    body: JSON.stringify({ expiresIn: UPLOAD_TTL_SECONDS }),
  });
  if (!res.ok) return null;
  const body = await res.json().catch(() => null) as { url?: string } | null;
  return body?.url ? `${base()}/storage/v1${body.url}` : null;
}

export async function signVerificationRead(path: string): Promise<string | null> {
  const res = await fetch(`${base()}/storage/v1/object/sign/${VERIFICATION_BUCKET}/${path}`, {
    method: "POST",
    headers: serviceHeaders(),
    body: JSON.stringify({ expiresIn: VERIFICATION_READ_TTL }),
  });
  if (!res.ok) return null;
  const body = await res.json().catch(() => null) as { signedURL?: string } | null;
  return body?.signedURL ? `${base()}/storage/v1${body.signedURL}` : null;
}

/** Copies a verification capture into the training bucket. `true` only on the storage service's own success. */
export async function copyToTraining(from: string, to: string): Promise<boolean> {
  try {
    const res = await fetch(`${base()}/storage/v1/object/copy`, {
      method: "POST",
      headers: serviceHeaders(),
      body: JSON.stringify({
        bucketId: VERIFICATION_BUCKET,
        sourceKey: from,
        destinationBucket: TRAINING_BUCKET,
        destinationKey: to,
      }),
    });
    return res.ok;
  } catch {
    return false;
  }
}

/** The buckets a removal may name: the two media buckets and the two verification buckets. Anything else is refused. */
const REMOVABLE = new Set([SECRET_BUCKET, VERIFICATION_BUCKET, TRAINING_BUCKET]);

/** Removal with an outcome, in a NAMED bucket this app writes. Anything else is refused, not attempted. */
export async function removeObjectOutcomeIn(bucket: string, path: string): Promise<RemoveOutcome> {
  if (bucket === BUCKET) return removeObjectOutcome(path);
  if (!REMOVABLE.has(bucket)) return "failed";
  let res: Response;
  try {
    res = await fetch(`${base()}/storage/v1/object/${bucket}/${path}`, {
      method: "DELETE",
      headers: deleteHeaders(),
    });
  } catch {
    return "failed";
  }
  if (res.ok) return "removed";
  const body = await res.text().catch(() => "");
  if (res.status === 404 || /"(error|statusCode)"\s*:\s*"(not_found|404)"/.test(body)) return "absent";
  return "failed";
}
export const READ_TTL = READ_TTL_SECONDS;

// ---------------------------------------------------------------- M11-B: data-rights exports
/**
 * The PRIVATE bucket for data-rights exports — never public, never cached. It is NOT created on DEV:
 * export execution is switched off, and creating it belongs to turning export on (register P-7).
 */
export const EXPORT_BUCKET = "data-exports";

/** Stores one export document. `false` on any failure — the build is then recorded FAILED, never ready. */
export async function uploadExport(path: string, body: Uint8Array<ArrayBuffer>): Promise<boolean> {
  try {
    const res = await fetch(`${base()}/storage/v1/object/${EXPORT_BUCKET}/${path}`, {
      method: "POST",
      headers: { ...serviceHeaders(), "content-type": "application/json", "x-upsert": "false" },
      body,
    });
    return res.ok;
  } catch {
    return false;
  }
}

/** A one-object read URL for an export, living exactly `ttlSeconds` (the approved link lifetime). */
export async function signExport(path: string, ttlSeconds: number): Promise<string | null> {
  const res = await fetch(`${base()}/storage/v1/object/sign/${EXPORT_BUCKET}/${path}`, {
    method: "POST",
    headers: serviceHeaders(),
    body: JSON.stringify({ expiresIn: ttlSeconds }),
  });
  if (!res.ok) return null;
  const json = await res.json().catch(() => null) as { signedURL?: string } | null;
  return json?.signedURL ? `${base()}/storage/v1${json.signedURL}` : null;
}
