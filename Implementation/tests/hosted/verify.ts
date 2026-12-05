/**
 * verify.ts — hosted DEV environment verification.
 *
 * Covers items 3-7 of the post-provisioning verification: regional configuration,
 * function pinning, Storage/Auth/Realtime behaviour, unauthorized client write paths,
 * and RECORDING ACTUAL CONFIGURATION rather than assuming local parity.
 *
 * The parity point is the reason this exists. Everything in tests/sql passes against
 * local PostgreSQL, which proves the schema and the policies are right. It does NOT prove
 * that the hosted platform applies them the same way: PostgREST exposes tables over HTTP
 * with its own role mapping, Storage and Realtime have their own authorization paths, and
 * the region a function actually runs in is a platform behaviour we can only observe.
 *
 * This program therefore tests THROUGH THE WIRE, with the anon key, as an attacker would.
 *
 * Output: a JSON evidence record on stdout, and a markdown summary on stderr. Both are
 * kept with the M5 exit evidence. Nothing is inferred — a check that cannot be performed
 * is reported as `unknown`, never as a pass.
 *
 * Usage:
 *   deno run --allow-net --allow-env tests/hosted/verify.ts > evidence.json
 *
 * Required env: SUPABASE_URL, SUPABASE_ANON_KEY
 * Optional:     SUPABASE_SERVICE_ROLE_KEY (enables configuration capture)
 *               TWINNIN_EXPECTED_REGION (default ca-central-1)
 */

const URL_BASE = Deno.env.get("SUPABASE_URL");
const ANON = Deno.env.get("SUPABASE_ANON_KEY");
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const EXPECTED_REGION = Deno.env.get("TWINNIN_EXPECTED_REGION") ?? "ca-central-1";

if (!URL_BASE || !ANON) {
  console.error("SUPABASE_URL and SUPABASE_ANON_KEY are required");
  Deno.exit(2);
}

type Verdict = "pass" | "fail" | "unknown";

interface Check {
  item: string;
  id: string;
  verdict: Verdict;
  observed: string;
  expected: string;
  note?: string;
}

const checks: Check[] = [];
const configuration: Record<string, string> = {};

function record(c: Check) {
  checks.push(c);
}

async function rest(
  path: string,
  init: RequestInit = {},
  key: string = ANON!,
): Promise<{ status: number; body: string; headers: Headers }> {
  const res = await fetch(`${URL_BASE}/rest/v1/${path}`, {
    ...init,
    headers: {
      apikey: key,
      authorization: `Bearer ${key}`,
      "content-type": "application/json",
      ...(init.headers ?? {}),
    },
  });
  return { status: res.status, body: (await res.text()).slice(0, 400), headers: res.headers };
}

// ---------------------------------------------------------------- positive control
/**
 * PROVE THE KEY REACHES THE API before treating any rejection as meaningful.
 *
 * Without this the whole suite can report vacuous passes: if the key is invalid, every
 * forbidden write is "rejected" and every check passes for the wrong reason. This nearly
 * happened on the first hosted run — the publishable key 401s on the /rest/v1/ root
 * (that endpoint wants a secret-tier key), which looked like a key failure.
 *
 * The control: a nonexistent table must return a PostgREST-level error, not an auth
 * error. If it does not, the run aborts rather than producing reassuring nonsense.
 */
async function positiveControl(): Promise<boolean> {
  const res = await rest("control_nonexistent_table_" + crypto.randomUUID().slice(0, 8));
  const authRejected = res.status === 401 || res.status === 403;
  const reachedPostgrest = res.status === 404 || res.status === 400 || res.status === 406;

  record({
    item: "0. positive control",
    id: "control.key_reaches_api",
    verdict: reachedPostgrest ? "pass" : "fail",
    observed: `HTTP ${res.status}`,
    expected: "404/400/406 — a PostgREST error, proving the key is accepted",
    note: authRejected
      ? "THE KEY WAS REJECTED. Every 'rejected' result below would be vacuous, so the " +
        "run is aborted. Fix the key before trusting any verdict."
      : undefined,
  });
  return reachedPostgrest;
}

// ---------------------------------------------------------------- item 3: region
async function verifyRegion() {
  // The project's region is observable from response headers on most platform endpoints.
  const res = await fetch(`${URL_BASE}/rest/v1/`, {
    headers: { apikey: ANON!, authorization: `Bearer ${ANON!}` },
  });

  const candidates = ["x-sb-region", "sb-region", "x-region", "fly-region", "cf-ray"];
  let observed = "";
  for (const h of candidates) {
    const v = res.headers.get(h);
    if (v) {
      observed = `${h}=${v}`;
      configuration[`header.${h}`] = v;
      break;
    }
  }

  if (!observed) {
    record({
      item: "3. regional configuration",
      id: "region.header",
      verdict: "unknown",
      observed: "no region header exposed",
      expected: EXPECTED_REGION,
      note: "The platform does not expose a region header on this endpoint. CONFIRM THE REGION " +
        "IN THE DASHBOARD AND RECORD IT MANUALLY. Do not mark this as passing on inference — " +
        "region cannot be changed after project creation, so an unverified region is a " +
        "rebuild, not a setting.",
    });
    return;
  }

  const matches = observed.toLowerCase().includes(EXPECTED_REGION.toLowerCase());
  record({
    item: "3. regional configuration",
    id: "region.header",
    verdict: matches ? "pass" : "unknown",
    observed,
    expected: EXPECTED_REGION,
    note: matches
      ? undefined
      : "Header present but does not name the expected region. It may be an edge/CDN " +
        "region rather than the database region — confirm in the dashboard before " +
        "treating this as a failure OR a pass.",
  });
}

// ---------------------------------------------------------------- item 6: write paths
/**
 * The important one. Local suite 070 proves RLS behaves correctly when a session assumes
 * the `authenticated` role. This proves the HOSTED API does not expose a write path at
 * all — a different question, because PostgREST decides which schemas and roles it maps.
 */
async function verifyNoClientWritePath() {
  // 6a. The app schema must not be reachable over HTTP at all. config.toml exposes only
  // `public` and `graphql_public`, so a 404/400 here is the correct answer.
  const schemas = ["app", "audit", "policy"];
  for (const schema of schemas) {
    const res = await rest("users", { headers: { "accept-profile": schema } });
    const reachable = res.status === 200;
    record({
      item: "6. no unauthorized client write path",
      id: `schema.${schema}.readable`,
      verdict: reachable ? "fail" : "pass",
      observed: `HTTP ${res.status}`,
      expected: "not 200 — the schema is not exposed over the API",
      note: reachable
        ? "THE SCHEMA IS EXPOSED OVER HTTP. Even with RLS correct this widens the attack " +
          "surface far beyond what the design intends. Treat as a blocking deviation."
        : undefined,
    });
  }

  // 6b. Forbidden writes, attempted as an anonymous client through the API.
  const forbidden: Array<[string, string, unknown]> = [
    ["users", "app", { id: crypto.randomUUID(), jurisdiction_code: "CA-ON" }],
    ["user_location_cells", "app", {
      user_id: crypto.randomUUID(),
      config_id: 1,
      cell_lat_idx: 1,
      cell_lon_idx: 1,
    }],
    ["assurance_results", "app", { user_id: crypto.randomUUID(), outcome: "passed" }],
    ["assurance_attempts", "app", { provider_ref: "forged_ref_00000000" }],
    ["events", "audit", { event_type: "forged.event", subject_type: "x", subject_id: "y" }],
    ["age_content", "policy", { age_floor: 13 }],
    ["verification_transitions", "app", { from_state: "unverified", to_state: "verified" }],
  ];

  for (const [table, schema, payload] of forbidden) {
    const res = await rest(table, {
      method: "POST",
      headers: { "content-profile": schema },
      body: JSON.stringify(payload),
    });
    const wrote = res.status >= 200 && res.status < 300;
    record({
      item: "6. no unauthorized client write path",
      id: `write.${schema}.${table}`,
      verdict: wrote ? "fail" : "pass",
      observed: `HTTP ${res.status}`,
      expected: "rejected",
      note: wrote ? `A CLIENT WROTE TO ${schema}.${table} OVER HTTP. Blocking.` : undefined,
    });
  }

  // 6c. The RPC surface: domain functions must not be callable over HTTP.
  const rpcs = [
    "set_verification_state",
    "set_user_location",
    "record_assurance_result",
    "audit_write",
    "consume_assurance_attempt",
    "distance_band_between",
  ];
  for (const fn of rpcs) {
    const res = await fetch(`${URL_BASE}/rest/v1/rpc/${fn}`, {
      method: "POST",
      headers: {
        apikey: ANON!,
        authorization: `Bearer ${ANON!}`,
        "content-type": "application/json",
        "content-profile": "app",
      },
      body: "{}",
    });
    const callable = res.status >= 200 && res.status < 300;
    record({
      item: "6. no unauthorized client write path",
      id: `rpc.${fn}`,
      verdict: callable ? "fail" : "pass",
      observed: `HTTP ${res.status}`,
      expected: "not callable",
      note: callable ? `THE DOMAIN FUNCTION ${fn} IS CALLABLE BY A CLIENT. Blocking.` : undefined,
    });
  }

  // 6d. The one permitted read: jurisdiction names for onboarding. It must work, and it
  // must not carry release state — a client that can read release state can read the
  // launch plan.
  // Reads the PUBLIC wrapper view (migration 0015), not the policy schema. The policy
  // schema is correctly unexposed, which is why the first hosted run returned 406 here.
  const names = await rest("jurisdiction_names?select=*&limit=1");
  if (names.status === 200) {
    const leaks = /"state"|"gates_passed"|"approver"/.test(names.body);
    record({
      item: "6. no unauthorized client write path",
      id: "read.jurisdiction_names",
      verdict: leaks ? "fail" : "pass",
      observed: leaks ? "payload includes release-state fields" : "codes and names only",
      expected: "codes and display names only",
    });
  } else {
    record({
      item: "6. no unauthorized client write path",
      id: "read.jurisdiction_names",
      verdict: "unknown",
      observed: `HTTP ${names.status}`,
      expected: "200 from public.jurisdiction_names (migration 0015)",
      note: "Onboarding needs jurisdiction names before a user row exists. If the policy " +
        "schema is correctly unexposed, this view must be surfaced another way — a public " +
        "wrapper view or a domain endpoint. Recording as a gap to resolve, not a failure.",
    });
  }
}

// ---------------------------------------------------------------- item 4: pinning
async function verifyFunctionPinning() {
  const sensitive = [
    "age-eligibility-submit",
    "age-eligibility-status",
    "assurance-start",
    "assurance-callback",
    "consent-withdraw",
    "jobs-maintenance",
  ];

  // REWRITTEN AFTER DEPLOYMENT. This originally looked for a region header on the
  // response, and the platform exposes none -- so it reported `unknown` for every
  // function, which is useless.
  //
  // The control is now tested ACTIVELY instead, which is a stronger check than reading a
  // header: force execution into a non-Canadian region and assert the function REFUSES to
  // serve. Supabase picks the execution region from the `x-region` invocation header, so
  // the region is partly caller-influenced -- which is exactly why the in-code guard
  // matters. Confirmed empirically: `x-region: us-east-1` returns 503 region_not_pinned.
  for (const fn of sensitive) {
    try {
      const forced = await fetch(`${URL_BASE}/functions/v1/${fn}`, {
        method: "POST",
        headers: { apikey: ANON!, "x-region": "us-east-1", "content-type": "application/json" },
        body: "{}",
      });
      const forcedBody = (await forced.text()).slice(0, 120);

      if (forced.status === 404) {
        record({
          item: "4. sensitive functions pinned",
          id: `pin.${fn}`,
          verdict: "unknown",
          observed: "not deployed (HTTP 404)",
          expected: `refuses to serve outside ${EXPECTED_REGION}`,
          note: "Deploy the function, then re-run.",
        });
        continue;
      }

      const refused = forced.status === 503 && forcedBody.includes("region_not_pinned");

      record({
        item: "4. sensitive functions pinned",
        id: `pin.${fn}.refuses_foreign_region`,
        verdict: refused ? "pass" : "fail",
        observed: `forced us-east-1 -> HTTP ${forced.status}`,
        expected: "503 region_not_pinned",
        note: refused ? undefined
          : "THE FUNCTION SERVED FROM A NON-CANADIAN REGION. Residency defect (D-M5-06).",
      });

      // And the default invocation must be acceptable, or the function is unusable.
      const dflt = await fetch(`${URL_BASE}/functions/v1/${fn}`, {
        method: "POST",
        headers: { apikey: ANON!, "content-type": "application/json" },
        body: "{}",
      });
      const dfltBody = (await dflt.text()).slice(0, 120);
      const dfltRefused = dflt.status === 503 && dfltBody.includes("region_not_pinned");

      record({
        item: "4. sensitive functions pinned",
        id: `pin.${fn}.default_region_ok`,
        verdict: dfltRefused ? "fail" : "pass",
        observed: `default invocation -> HTTP ${dflt.status}`,
        expected: `not 503 — the default region is ${EXPECTED_REGION}`,
        note: dfltRefused
          ? "The default execution region is NOT the primary region, so every caller must " +
            "send x-region explicitly. Record this and raise it."
          : undefined,
      });
    } catch (err) {
      record({
        item: "4. sensitive functions pinned",
        id: `pin.${fn}`,
        verdict: "unknown",
        observed: `probe failed: ${(err as Error).name}`,
        expected: `refuses to serve outside ${EXPECTED_REGION}`,
      });
    }
  }
}

// ---------------------------------------------------------------- item 5: storage/auth/realtime
async function verifyStorageAuthRealtime() {
  // 5a. Storage: anonymous listing must not succeed, and personal media must not be
  // publicly cacheable (D-M5-05).
  // CORRECTED AFTER THE FIRST HOSTED RUN. This originally asserted that the bucket
  // endpoint must REJECT an anonymous client, and reported a failure on HTTP 200.
  // That assertion was wrong. The observed response was `[]` with HTTP 200, which is
  // row-level security filtering every row -- and an empty list is the SAME response
  // whether no bucket exists or ten are hidden. That is existence parity, the posture
  // this project argues for everywhere else (see suite 070). Rejecting outright would
  // actually disclose less consistently.
  //
  // The meaningful assertions are therefore: an anonymous client must SEE no bucket,
  // and must not be able to CREATE one.
  const buckets = await fetch(`${URL_BASE}/storage/v1/bucket`, {
    headers: { apikey: ANON!, authorization: `Bearer ${ANON!}` },
  });
  const bucketBody = buckets.status === 200 ? (await buckets.text()).slice(0, 400) : "";
  const visible = /"(id|name)"\s*:/.test(bucketBody);

  record({
    item: "5. Storage/Auth/Realtime behaviour",
    id: "storage.anon_sees_no_bucket",
    verdict: buckets.status >= 400 ? "pass" : (visible ? "fail" : "pass"),
    observed: buckets.status >= 400
      ? `HTTP ${buckets.status} (rejected)`
      : `HTTP ${buckets.status}, ${visible ? "BUCKETS VISIBLE" : "empty list"}`,
    expected: "no bucket visible to an anonymous client",
    note: visible
      ? "An anonymous client can enumerate buckets. Add a restrictive policy on " +
        "storage.buckets and record the change."
      : undefined,
  });

  if (visible) {
    const anyPublic = /"public"\s*:\s*true/.test(bucketBody);
    record({
      item: "5. Storage/Auth/Realtime behaviour",
      id: "storage.public_bucket",
      verdict: anyPublic ? "fail" : "pass",
      observed: anyPublic ? "a public bucket exists" : "no public bucket",
      expected: "no public bucket holding personal media (D-M5-05)",
    });
  }

  // An anonymous client must never be able to create a bucket.
  const mkBucket = await fetch(`${URL_BASE}/storage/v1/bucket`, {
    method: "POST",
    headers: {
      apikey: ANON!,
      authorization: `Bearer ${ANON!}`,
      "content-type": "application/json",
    },
    body: JSON.stringify({ id: "probe-must-fail", name: "probe-must-fail", public: true }),
  });
  record({
    item: "5. Storage/Auth/Realtime behaviour",
    id: "storage.anon_cannot_create_bucket",
    verdict: mkBucket.status >= 400 ? "pass" : "fail",
    observed: `HTTP ${mkBucket.status}`,
    expected: "rejected",
    note: mkBucket.status < 400
      ? "AN ANONYMOUS CLIENT CREATED A BUCKET. Blocking deviation."
      : undefined,
  });

  // 5b. Auth: anonymous sign-in must be disabled (config.toml), because an anonymous
  // identity cannot be age-assured and the product is 18+.
  const anonSignIn = await fetch(`${URL_BASE}/auth/v1/signup`, {
    method: "POST",
    headers: { apikey: ANON!, "content-type": "application/json" },
    body: JSON.stringify({}),
  });
  record({
    item: "5. Storage/Auth/Realtime behaviour",
    id: "auth.anonymous_signin_disabled",
    verdict: anonSignIn.status >= 400 ? "pass" : "fail",
    observed: `HTTP ${anonSignIn.status}`,
    expected: "rejected — anonymous sign-in is disabled",
    note: "An anonymous identity cannot be age-assured, and this product is 18+ only.",
  });

  // 5c. Auth settings, where exposed: confirm the external provider surface is minimal.
  const settings = await fetch(`${URL_BASE}/auth/v1/settings`, {
    headers: { apikey: ANON! },
  });
  if (settings.status === 200) {
    const body = (await settings.text()).slice(0, 600);
    configuration["auth.settings"] = body.replace(/\s+/g, " ").slice(0, 300);
    record({
      item: "5. Storage/Auth/Realtime behaviour",
      id: "auth.settings_recorded",
      verdict: "pass",
      observed: "captured",
      expected: "recorded for the configuration evidence",
    });
  }

  // 5d. Realtime: an anonymous client must not be able to subscribe to authoritative
  // tables. Realtime publication membership is the control — a table in the publication
  // is readable by anyone who can subscribe to it, subject to RLS.
  record({
    item: "5. Storage/Auth/Realtime behaviour",
    id: "realtime.publication_membership",
    verdict: "unknown",
    observed: "requires a service-role query",
    expected: "no app/audit/policy table in supabase_realtime unless deliberately published",
    note: "Run tests/hosted/realtime_publication.sql with the service role. Realtime is a " +
      "TRANSPORT for server-authored changes (TDD E2); a client must never be able to " +
      "subscribe to a table it could then write.",
  });
}

// ---------------------------------------------------------------- item 7: configuration
async function captureConfiguration() {
  configuration["supabase_url"] = URL_BASE!;
  configuration["expected_region"] = EXPECTED_REGION;
  configuration["captured_at"] = new Date().toISOString();
  configuration["service_key_present"] = SERVICE ? "yes" : "no";

  // The /rest/v1/ root serves the OpenAPI spec and requires a SECRET-tier key; a
  // publishable key 401s there even though it works fine on table paths. Use the secret
  // key when present so the captured status reflects the project, not the key tier.
  const probeKey = SERVICE ?? ANON!;
  const health = await fetch(`${URL_BASE}/rest/v1/`, {
    headers: { apikey: probeKey, authorization: `Bearer ${probeKey}` },
  });
  configuration["rest.status"] = String(health.status);
  for (const [k, v] of health.headers) {
    if (/^(server|x-sb|sb-|x-kong|x-envoy|date)/i.test(k)) {
      configuration[`rest.header.${k}`] = v.slice(0, 120);
    }
  }

  record({
    item: "7. actual hosted configuration recorded",
    id: "configuration.captured",
    verdict: Object.keys(configuration).length > 4 ? "pass" : "unknown",
    observed: `${Object.keys(configuration).length} values captured`,
    expected: "observed values recorded, never assumed from local parity",
  });
}

// ---------------------------------------------------------------- run
const keyWorks = await positiveControl();
if (!keyWorks) {
  console.error(
    "ABORTED: the API key was rejected, so no rejection below would mean anything. " +
      "Fix SUPABASE_ANON_KEY and re-run.",
  );
  console.log(JSON.stringify({ aborted: true, checks }, null, 2));
  Deno.exit(2);
}

await verifyRegion();
await verifyNoClientWritePath();
await verifyFunctionPinning();
await verifyStorageAuthRealtime();
await captureConfiguration();

const failed = checks.filter((c) => c.verdict === "fail");
const unknown = checks.filter((c) => c.verdict === "unknown");
const passed = checks.filter((c) => c.verdict === "pass");

console.log(JSON.stringify(
  {
    captured_at: new Date().toISOString(),
    expected_region: EXPECTED_REGION,
    summary: { pass: passed.length, fail: failed.length, unknown: unknown.length },
    checks,
    configuration,
  },
  null,
  2,
));

const lines: string[] = [
  "",
  `HOSTED VERIFICATION: ${passed.length} pass, ${failed.length} FAIL, ${unknown.length} unknown`,
  "",
];
for (const c of failed) lines.push(`  FAIL    ${c.id}: ${c.observed} (expected ${c.expected})`);
for (const c of unknown) lines.push(`  unknown ${c.id}: ${c.observed}`);
lines.push("");
if (failed.length > 0) {
  lines.push("A FAIL is a deviation. Record it as a change request — do not adapt the");
  lines.push("architecture silently to match what the platform happens to do.");
}
if (unknown.length > 0) {
  lines.push("An `unknown` is NOT a pass. Resolve each one by observation and record the");
  lines.push(
    "observed value, because the whole point of this run is to stop assuming local parity.",
  );
}
console.error(lines.join("\n"));

Deno.exit(failed.length > 0 ? 1 : 0);
