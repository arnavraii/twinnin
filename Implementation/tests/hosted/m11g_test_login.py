"""m11g_test_login.py — prints the RESERVED DEV test phone login (`+15555550100`) and its fixed code, read from
DEV-TEST-LOGINS.md, for m11g_device.sh to type. Synthetic: a NANP 555-01xx number reserved for fiction (rule 59);
`sms_test_otp` means no SMS is sent. The caller never echoes it.
"""
import re
from pathlib import Path

for line in (Path(__file__).resolve().parent / "DEV-TEST-LOGINS.md").read_text(encoding="utf-8").splitlines():
    m = re.match(r"\|\s*`(\+15555550100)`\s*\|\s*`(\d+)`", line)
    if m:
        print(m.group(1), m.group(2))
        break
