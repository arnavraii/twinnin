/**
 * gateway.ts — the API gateway for the local end-to-end stack.
 *
 * The hosted platform puts a gateway in front of three services and routes by
 * path prefix. Locally there is no such gateway, so this stands one up: the
 * minimum routing needed for the SAME function source, the SAME supabase-js
 * calls and the SAME client code to run without a single conditional for
 * "local".
 *
 *   /auth/v1/*           -> GoTrue
 *   /rest/v1/*           -> PostgREST
 *   /functions/v1/<name> -> the Deno process serving that function
 *
 * WHAT THIS IS NOT. It is not the hosted platform, and a pass here is not a
 * hosted pass (rule 60). PostgREST's role mapping, GoTrue's token issuance and
 * the domain SQL are the real implementations, so this proves the authoritative
 * path end to end — but function region pinning, the hosted gateway's own
 * behaviour, Storage and Realtime do not exist here. `tests/hosted/` is what
 * proves those, and it needs the DEV project's credentials.
 *
 * Usage: deno run --allow-net --allow-env tests/e2e/gateway.ts
 * Env:   GATEWAY_PORT, GOTRUE_URL, POSTGREST_URL, FUNCTION_PORTS (name=port,…)
 */

const PORT = Number(Deno.env.get("GATEWAY_PORT") ?? "54321");
// Loopback by default. The local stack overrides it so the function
// containers can reach this process through the Docker host alias.
const BIND = Deno.env.get("GATEWAY_BIND") ?? "127.0.0.1";
const GOTRUE = Deno.env.get("GOTRUE_URL") ?? "http://127.0.0.1:9999";
const POSTGREST = Deno.env.get("POSTGREST_URL") ?? "http://127.0.0.1:3000";

const functionPorts = new Map<string, number>();
for (const pair of (Deno.env.get("FUNCTION_PORTS") ?? "").split(",")) {
  const [name, port] = pair.split("=");
  if (name && port) functionPorts.set(name.trim(), Number(port));
}

function targetFor(url: URL): string | null {
  if (url.pathname.startsWith("/auth/v1/")) {
    return GOTRUE + url.pathname.replace("/auth/v1", "") + url.search;
  }
  if (url.pathname.startsWith("/rest/v1/")) {
    return POSTGREST + url.pathname.replace("/rest/v1", "") + url.search;
  }
  if (url.pathname.startsWith("/functions/v1/")) {
    const name = url.pathname.slice("/functions/v1/".length).split("/")[0];
    const port = functionPorts.get(name);
    // An unrouted function name is a 404, never a fallthrough to another
    // service: a typo that silently reached PostgREST would look like a
    // permission error and send someone debugging RLS.
    return port ? `http://127.0.0.1:${port}/` : null;
  }
  return null;
}

Deno.serve({ port: PORT, hostname: BIND }, async (req) => {
  const url = new URL(req.url);
  const target = targetFor(url);

  if (!target) {
    return new Response(JSON.stringify({ error: "not_routed" }), {
      status: 404,
      headers: { "content-type": "application/json" },
    });
  }

  const headers = new Headers(req.headers);
  headers.delete("host");
  headers.delete("content-length");

  try {
    const upstream = await fetch(target, {
      method: req.method,
      headers,
      body: req.method === "GET" || req.method === "HEAD"
        ? undefined
        : await req.arrayBuffer(),
    });

    const out = new Headers(upstream.headers);
    out.delete("content-encoding");
    out.delete("content-length");
    return new Response(upstream.body, { status: upstream.status, headers: out });
  } catch (err) {
    // The upstream URL is logged because every value in it is a local port, and
    // the message is the harness's own. No request body and no header is
    // touched — a request to /auth/v1/verify carries a one-time code, and to
    // /functions/v1/discovery-decide carries which way someone swiped.
    console.error(`gateway: upstream unreachable ${target} ${(err as Error).name}`);
    return new Response(JSON.stringify({ error: "upstream_unreachable" }), {
      status: 502,
      headers: { "content-type": "application/json" },
    });
  }
});

console.log(`gateway listening on ${BIND}:${PORT}`);
