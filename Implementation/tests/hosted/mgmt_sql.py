#!/usr/bin/env python3
"""mgmt_sql.py — one statement against the DEV project, for the device harnesses.

    python -I mgmt_sql.py "<sql>"
        Runs the statement through the Management API and prints the rows as
        compact JSON. An HTTP failure prints {"_error": ...} — never a row set,
        so a caller comparing against an expected result fails closed.

    python -I mgmt_sql.py --text-in-tree <rows.json> <tree.txt>
        Exits 0 only when the first row's `prompt_text` appears in the dumped
        accessibility tree. Compared as text read from files, so a non-ASCII
        prompt never has to survive a shell argument.

DEV ONLY. The project ref below is the Canadian DEV project; the token is read
from the environment and is never printed (rule 50).
"""

import json
import os
import sys
import urllib.error
import urllib.request

PROJECT = "xzscnstibtjcdgsygqlt"


# `python -I` ignores PYTHON* environment variables, PYTHONIOENCODING included, so the
# encoding is set here rather than by the caller. Without it a French prompt is written
# out in the console's code page and read back as a decode error — which is how one
# fr-CA check failed against a rendering that was in fact correct.
sys.stdout.reconfigure(encoding="utf-8")


def query(statement: str) -> int:
    request = urllib.request.Request(
        f"https://api.supabase.com/v1/projects/{PROJECT}/database/query",
        data=json.dumps({"query": statement}).encode(),
        method="POST",
        headers={
            "Authorization": "Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"],
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            print(json.dumps(json.load(response), separators=(",", ":"),
                             ensure_ascii=False))
        return 0
    except urllib.error.HTTPError as error:
        print(json.dumps({"_error": error.read()[:200].decode(errors="replace")}))
        return 1


def text_in_tree(rows_path: str, tree_path: str) -> int:
    with open(rows_path, encoding="utf-8") as handle:
        rows = json.load(handle)
    with open(tree_path, encoding="utf-8") as handle:
        tree = handle.read()
    if not isinstance(rows, list) or not rows:
        return 1
    return 0 if rows[0].get("prompt_text", "\0") in tree else 1


def main() -> int:
    if len(sys.argv) == 4 and sys.argv[1] == "--text-in-tree":
        return text_in_tree(sys.argv[2], sys.argv[3])
    if len(sys.argv) == 2:
        return query(sys.argv[1])
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
