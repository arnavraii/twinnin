/**
 * privacy_export_test.ts — M11-B. One export pass with fakes, plus a static guard on the operator surface.
 *
 * Rules under test: nothing runs while disabled; a request is completed READY only when its object was
 * really stored; any failure is recorded FAILED with a code; real errors are not swallowed; and no
 * operator endpoint can reach an execution function (requesting is not executing). Positive controls paired.
 */

import { assertEquals, assertRejects } from "jsr:@std/assert@1";
import { runExportPass } from "./privacy_export.ts";

function harness(opts: { claimError?: Error; buildFails?: boolean; uploadOk?: boolean }) {
  const completed: {
    id: string;
    ok: boolean;
    path: string | null;
    code: string | null;
    sha: string | null;
  }[] = [];
  const uploads: string[] = [];
  return {
    completed,
    uploads,
    deps: {
      claim: (_n: number) =>
        opts.claimError
          ? Promise.reject(opts.claimError)
          : Promise.resolve([{ request_id: "r1", attempt: 1 }]),
      build: (_id: string) =>
        opts.buildFails ? Promise.reject(new Error("boom")) : Promise.resolve({ data: { x: 1 } }),
      upload: (path: string, _b: Uint8Array<ArrayBuffer>) => {
        uploads.push(path);
        return Promise.resolve(opts.uploadOk ?? true);
      },
      complete: (
        id: string,
        ok: boolean,
        path: string | null,
        sha: string | null,
        _bytes: number | null,
        code: string | null,
      ) => {
        completed.push({ id, ok, path, code, sha });
        return Promise.resolve();
      },
    },
  };
}

Deno.test("switched off: nothing is built or stored", async () => {
  const h = harness({ claimError: new Error("export_execution_disabled") });
  assertEquals(await runExportPass(h.deps), { disabled: true, claimed: 0, ready: 0, failed: 0 });
  assertEquals(h.uploads, []);
  assertEquals(h.completed, []);
});

Deno.test("no object lifetime: also disabled, nothing built", async () => {
  const h = harness({ claimError: new Error("export_object_ttl_undefined") });
  assertEquals((await runExportPass(h.deps)).disabled, true);
  assertEquals(h.uploads, []);
});

Deno.test("positive control: a stored export is completed ready, with its hash; the path is the request id", async () => {
  const h = harness({});
  const r = await runExportPass(h.deps);
  assertEquals(r.ready, 1);
  assertEquals(h.completed[0].ok, true);
  assertEquals(h.completed[0].path, "r1.json");
  assertEquals(h.completed[0].sha?.length, 64);
});

Deno.test("a failed upload is recorded FAILED — never ready", async () => {
  const h = harness({ uploadOk: false });
  const r = await runExportPass(h.deps);
  assertEquals([r.ready, r.failed], [0, 1]);
  assertEquals(h.completed[0], {
    id: "r1",
    ok: false,
    path: null,
    code: "upload_failed",
    sha: null,
  });
});

Deno.test("a failed build is recorded FAILED and nothing is stored", async () => {
  const h = harness({ buildFails: true });
  await runExportPass(h.deps);
  assertEquals(h.uploads, []);
  assertEquals(h.completed[0].code, "build_failed");
});

Deno.test("any other claim error is NOT swallowed", async () => {
  await assertRejects(() =>
    runExportPass(harness({ claimError: new Error("connection reset") }).deps)
  );
});

Deno.test("no operator endpoint can reach execution, retention or a raw build", async () => {
  const fns = new URL("../", import.meta.url);
  for (
    const name of ["admin-support", "admin-moderation", "admin-analytics", "admin-users", "admin-media"] // admin-invitations removed by CR-061; admin-media added by CR-066
  ) {
    const src = await Deno.readTextFile(new URL(`${name}/index.ts`, fns));
    for (
      const forbidden of [
        "execute_account_deletion",
        "run_retention",
        "build_export_document",
        "claim_export_build",
        "claim_storage_cleanup",
      ]
    ) {
      assertEquals(src.includes(forbidden), false, `${name} must not call ${forbidden}`);
    }
  }
  // Positive control: the scan reads real sources — admin-support does name the request functions.
  const support = await Deno.readTextFile(new URL("admin-support/index.ts", fns));
  assertEquals(support.includes("privacy.operator_request_data_export"), true);
});
