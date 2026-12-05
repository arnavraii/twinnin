#!/usr/bin/env python3
"""deploy_function.py — deploy one edge function to the Canadian DEV project.

    set -a; . ./.env; set +a
    python -I tests/hosted/deploy_function.py media-slot [more...]

Bundles the function's directory plus `_shared` and uploads it through the
Management API, **pinned to ca-central-1**. Pinning is not optional: functions
deploy globally by default, and one touching personal data outside the Canadian
region is a residency failure the code itself then refuses at runtime
(rule 47, `assertRegionPinned`).

DEV ONLY — the project ref is the Canadian DEV project, and the access token is
read from the environment and never printed (rule 50).
"""

import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

PROJECT = "xzscnstibtjcdgsygqlt"
REGION = "ca-central-1"
ROOT = Path(__file__).resolve().parents[2] / "supabase" / "functions"


def _no_gateway_jwt() -> set:
    """Functions whose config.toml section says `verify_jwt = false`."""
    out, section = set(), None
    for line in (ROOT.parent / "config.toml").read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line.startswith("[functions.") and line.endswith("]"):
            section = line[len("[functions."):-1]
        elif line.startswith("["):
            section = None
        elif section and line.replace(" ", "") == "verify_jwt=false":
            out.add(section)
    return out


NO_GATEWAY_JWT = _no_gateway_jwt()


def multipart(fields, files):
    boundary = "----twinnin" + os.urandom(8).hex()
    out = bytearray()
    for name, value in fields:
        out += f"--{boundary}\r\n".encode()
        out += f'Content-Disposition: form-data; name="{name}"\r\n\r\n'.encode()
        out += value.encode() + b"\r\n"
    for name, filename, data in files:
        out += f"--{boundary}\r\n".encode()
        out += (
            f'Content-Disposition: form-data; name="{name}"; filename="{filename}"\r\n'
        ).encode()
        out += b"Content-Type: application/typescript\r\n\r\n"
        out += data + b"\r\n"
    out += f"--{boundary}--\r\n".encode()
    return bytes(out), boundary


def deploy(slug: str) -> bool:
    entry = ROOT / slug / "index.ts"
    if not entry.exists():
        print(f"  {slug}: no index.ts")
        return False

    files = [("file", f"{slug}/index.ts", entry.read_bytes())]
    for shared in sorted((ROOT / "_shared").glob("*.ts")):
        if shared.name.endswith("_test.ts"):
            continue
        files.append(("file", f"_shared/{shared.name}", shared.read_bytes()))

    # The gateway JWT setting comes from supabase/config.toml, the declared source. This was a
    # hard-coded True until M11-F: redeploying jobs-maintenance or assurance-callback silently
    # turned on JWT verification and would have locked out the scheduler and the provider
    # (found by security_probe_e2e §1c, 2026-11-18).
    metadata = {
        "name": slug,
        "entrypoint_path": f"{slug}/index.ts",
        "verify_jwt": slug not in NO_GATEWAY_JWT,
    }
    body, boundary = multipart([("metadata", json.dumps(metadata))], files)

    url = (
        f"https://api.supabase.com/v1/projects/{PROJECT}/functions/deploy"
        f"?slug={slug}"
    )
    request = urllib.request.Request(
        url,
        data=body,
        method="POST",
        headers={
            "Authorization": "Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"],
            "Content-Type": f"multipart/form-data; boundary={boundary}",
            # THE REGION PIN. Deploying without it puts a function that touches
            # personal data wherever the platform feels like.
            "x-region": REGION,
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=180) as response:
            out = json.load(response)
            print(f"  {slug}: v{out.get('version')} {out.get('status')}")
            return True
    except urllib.error.HTTPError as error:
        print(f"  {slug}: HTTP {error.code} {error.read()[:200].decode(errors='replace')}")
        return False


def main() -> int:
    slugs = sys.argv[1:]
    if not slugs:
        print(__doc__, file=sys.stderr)
        return 2
    failures = sum(0 if deploy(s) else 1 for s in slugs)
    print(f"{len(slugs) - failures}/{len(slugs)} deployed")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
