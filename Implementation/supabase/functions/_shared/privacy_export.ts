/**
 * privacy_export.ts — M11-B: one export build pass, independent of where its effects go (testable with fakes).
 *
 * The DATABASE decides whether anything may run: `privacy.claim_export_build` refuses while
 * `export_execution` is off or the object lifetime is undefined. The document is built in the database from
 * the redaction rules (`privacy.build_export_document`) — this code never chooses what is included. It
 * stores the document and records the outcome; ANY failure (build, encode, upload) is recorded FAILED with
 * a code, so a request is `ready` only when its object really exists.
 *
 * The object path is the request id — never anything about the person — and is never logged (rule 50).
 */

export interface ExportDeps {
  claim: (limit: number) => Promise<{ request_id: string; attempt: number }[]>;
  build: (requestId: string) => Promise<unknown>;
  upload: (path: string, body: Uint8Array<ArrayBuffer>) => Promise<boolean>;
  complete: (
    requestId: string,
    ok: boolean,
    path: string | null,
    sha256: string | null,
    bytes: number | null,
    errorCode: string | null,
  ) => Promise<void>;
}

export interface ExportPass {
  disabled: boolean;
  claimed: number;
  ready: number;
  failed: number;
}

async function sha256Hex(bytes: Uint8Array<ArrayBuffer>): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest("SHA-256", bytes));
  return Array.from(d, (b) => b.toString(16).padStart(2, "0")).join("");
}

export async function runExportPass(deps: ExportDeps, limit = 5): Promise<ExportPass> {
  let claimed: { request_id: string; attempt: number }[];
  try {
    claimed = await deps.claim(limit);
  } catch (e) {
    const msg = String((e as { message?: string })?.message ?? e);
    if (msg.includes("export_execution_disabled") || msg.includes("export_object_ttl_undefined")) {
      return { disabled: true, claimed: 0, ready: 0, failed: 0 };
    }
    throw e;
  }
  let ready = 0;
  let failed = 0;
  for (const c of claimed) {
    const path = `${c.request_id}.json`;
    let code: string | null = null;
    try {
      const doc = await deps.build(c.request_id);
      const bytes = new TextEncoder().encode(JSON.stringify(doc));
      if (await deps.upload(path, bytes)) {
        await deps.complete(c.request_id, true, path, await sha256Hex(bytes), bytes.length, null);
        ready++;
        continue;
      }
      code = "upload_failed";
    } catch {
      code = "build_failed";
    }
    await deps.complete(c.request_id, false, null, null, null, code);
    failed++;
  }
  return { disabled: false, claimed: claimed.length, ready, failed };
}
