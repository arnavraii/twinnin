"""Builds three synthetic `.invalid` users locally and prints ONLY their short-lived access tokens as
a JSON list, for the US probe VMs. The service key used to build them never leaves this machine."""
import json
import os
import sys
import io
import contextlib

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import new_user_match_e2e as base  # noqa: E402

TOKENS = {}
_caller = base.caller


def _capture(tok):
    fn = _caller(tok)
    TOKENS[fn] = tok
    return fn


base.caller = _capture
users = []
with contextlib.redirect_stdout(io.StringIO()):
    for i in range(3):
        users.append(base.build_profile("usp-%d" % i, "CA-ON", base.NEARBY, "Us%d" % i))
if any(u is None for u in users):
    sys.exit(1)
print(json.dumps([TOKENS[u["call"]] for u in users]))
