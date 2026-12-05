"""fr_device_pass.py — M11-D: the French emulator pass, on the APPROVED wording.

    python -I tests/hosted/fr_device_pass.py     (emulator attached; environment from .env)

A connected synthetic pair is built through the hosted endpoints; the device user is given a fr-CA
profile locale AND Twinnin's own per-app language is set to fr-CA (`cmd locale set-app-locales` — the
app's language setting, never a system setting), and restored in `finally`.

Every screen visited is checked on the ACCESSIBILITY TREE against the catalogues: a label equal to an
English catalogue value whose approved French differs is ENGLISH LEAKING INTO THE FRENCH APP and fails.
Expected French labels are asserted per screen. A frame is captured only when Twinnin is in front.
Emulator scope: never reported as a physical-device result.
"""

import json
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, HERE)
import new_user_match_e2e as base  # noqa: E402
import chat_e2e as chat  # noqa: E402
import play_date_device as pdd  # noqa: E402  (build/launch, privacy-guarded capture, ui helpers)

E = os.path.join(ROOT, "hosted-evidence", "m11d-device-fr")
os.makedirs(E, exist_ok=True)
pdd.E = E
PKG = "ca.twinnin.twinnin"

EN = json.load(open(os.path.join(ROOT, "app", "lib", "l10n", "app_en.arb"), encoding="utf-8"))
FR = json.load(open(os.path.join(ROOT, "app", "lib", "l10n", "app_fr.arb"), encoding="utf-8"))
# English values whose approved French differs: seeing one of these is a leak. Single words that are
# identical or proper names (Twinnin, Canada) are excluded by the inequality.
LEAKS = {v: k for k, v in EN.items() if not k.startswith("@") and isinstance(v, str) and "{" not in v
         and v.strip() and FR.get(k) and FR[k] != v}


def labels():
    return [l.split("  ", 3)[-1].strip() for l in pdd.ui("labels").splitlines() if l.strip()]


def check(screen, *expected):
    seen = labels()
    leaked = sorted({s for s in seen if s in LEAKS})
    if leaked:
        pdd.fail("%s: English in the French app: %s" % (screen, leaked))
    for want in expected:
        if not any(want in s for s in seen):
            pdd.fail("%s: expected French label %r not found · labels: %s" % (screen, want, seen[:25]))
    print("  %s: %d labels, %d English leak(s)" % (screen, len(seen), len(leaked)))
    pdd.shot("%s.png" % screen)


def main():
    print("=== a connected pair (CA-ON: DEV has no age policy in force for CA-QC); the device user is a fr-CA user")
    a = base.build_profile("frd-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("frd-b", "CA-ON", base.TORONTO, "Bo")
    session, conv = chat.connect(a, b)
    if conv is None:
        pdd.fail("the pair could not be connected")
        return pdd.finish()
    base.sql("update app.users set locale = 'fr-CA' where id = '%s'" % a["id"])
    try:
        pdd.adb("shell", "cmd", "locale", "set-app-locales", PKG, "--locales", "fr-CA")
        if not pdd.build_and_launch(a["email"]):
            pdd.fail("the app did not build, install or come to the front")
            return pdd.finish()
        pdd.adb("shell", "cmd", "locale", "set-app-locales", PKG, "--locales", "fr-CA")
        pdd.adb("shell", "am", "force-stop", PKG)
        pdd.adb("shell", "am", "start", "-n", PKG + "/.MainActivity")
        time.sleep(24)
        if pdd.on_screen("Sachez quand on vous répond"):
            print("  the notifications offer (French) is in front — Pas maintenant")
            check("00-offre-notifications", "Pas maintenant")
            pdd.tap("Pas maintenant")
            time.sleep(4)
        check("01-decouvrir", "Liens", "Vous")
        pdd.tap("Jouer") and time.sleep(5)
        check("02-jouer")
        pdd.tap("Liens") and time.sleep(5)
        check("03-liens", "Bo")
        pdd.tap("Bo") and time.sleep(5)
        check("04-lien", "Bloquer", "Signaler")
        pdd.adb("shell", "am", "force-stop", PKG)
        pdd.adb("shell", "am", "start", "-n", PKG + "/.MainActivity")
        time.sleep(20)
        pdd.tap("Vous") and time.sleep(5)
        check("05-vous")
    finally:
        # The app's language is restored to follow the system, whatever happened.
        pdd.adb("shell", "cmd", "locale", "set-app-locales", PKG, "--locales", "")
        print("  per-app language restored (follows the system)")
    return pdd.finish()


if __name__ == "__main__":
    sys.exit(main())
