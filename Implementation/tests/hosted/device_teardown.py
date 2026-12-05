"""device_teardown.py — M11-F. Removes the discovery location cells of the synthetic accounts a device
journey created, so device QA stops contaminating discovery for the next run.

    python -I tests/hosted/device_teardown.py since          # prints the database's now()
    python -I tests/hosted/device_teardown.py clear <since>  # clears cells for accounts created since

WHY. Every journey builds fresh accounts at Toronto coordinates, and discovery serves at most 20
candidates. Over a day of reruns the partner's feed filled with leftover test accounts and the
onboarding journey failed on a saturated feed — twice, each time cleared by hand (product owner,
2026-11-19: "test-harness debt"). The fix is ISOLATION by the suite's own data, never a change to
the feed limit (rule 82).

SCOPE, AND ONLY THIS. Accounts on `.invalid` whose address is one the device harness generates
(`newmatch.<label>.<stamp>@twinnin-dev.invalid`, `newuser.<stamp>@twinnin-dev.invalid`) AND that
were created at or after <since>. The accounts, their matches, conversations and audit stay; only
the location cell goes, which is exactly what takes an account out of discovery. Named fixtures
are never touched. Prints a count, never an address or a coordinate (rule 50).
"""

import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GENERATED = r"^(newmatch\.[a-z0-9.-]+|newuser\.[0-9]+)@twinnin-dev\.invalid$"


def sql(statement):
    out = subprocess.run([sys.executable, "-I", os.path.join(HERE, "mgmt_sql.py"), statement],
                         capture_output=True, text=True).stdout
    rows = json.loads(out or "[]")
    if isinstance(rows, dict):
        raise SystemExit("teardown query failed")
    return rows


def main():
    if len(sys.argv) >= 2 and sys.argv[1] == "since":
        print(sql("select now()::text as t")[0]["t"])
        return 0
    if len(sys.argv) == 3 and sys.argv[1] == "clear":
        since = sys.argv[2].replace("'", "")
        rows = sql(
            "with d as (delete from app.user_location_cells l using auth.users u "
            "where u.id = l.user_id and u.email ~ '%s' and u.created_at >= '%s'::timestamptz "
            "returning 1) select count(*) as n from d" % (GENERATED, since))
        print("teardown: location cells removed for this run's generated accounts: %s" % rows[0]["n"])
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
