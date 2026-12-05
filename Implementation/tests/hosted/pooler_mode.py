"""pooler_mode.py — CR-052: put DEV's Edge Functions on the transaction pooler, or roll back to direct.

    python -I tests/hosted/pooler_mode.py adopt      # pooler, pool size 25 (the tuned value)
    python -I tests/hosted/pooler_mode.py rollback   # direct connections, platform-default pool size
    python -I tests/hosted/pooler_mode.py status

Each change is VERIFIED by connection holder (`Supavisor` vs `postgres.js`), not assumed. The
pooler URL is built from the server-side environment and is never printed (rule 50).
"""
import sys
import time
import os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import db_pooling_eval as E  # noqa: E402
import pool_tuning as T  # noqa: E402

base = E.base
TUNED_POOL_SIZE = 25   # measured 2026-11-18: meets the targets at 20 users and under stress; peak 31-34 of 57


def status(probe):
    return {"switch_set": E.secret_present(), "pool_size": T.pool_size(), "holders": E.holders()}


def main(mode):
    probe = base.build_profile("pm-probe", "CA-ON", base.NEARBY, "Pm")
    if mode == "adopt":
        T.pool_size(TUNED_POOL_SIZE)
        url = os.environ["SUPABASE_DB_URL"].replace(":5432/", ":6543/")
        E.mgmt("POST", "/secrets", [{"name": E.SECRET, "value": url}])
        ok, h = E.wait_for([probe], pooled=True)
    elif mode == "rollback":
        E.mgmt("DELETE", "/secrets", [E.SECRET])
        T.pool_size(None)
        ok, h = E.wait_for([probe], pooled=False)
    else:
        print(status(probe))
        return 0
    s = status(probe)
    print("%s: verified=%s · switch set=%s · pool size=%s · holders=%s" % (mode, ok, s["switch_set"],
                                                                           s["pool_size"], h))
    return 0 if ok else 3


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "status"))
