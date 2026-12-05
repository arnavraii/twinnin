"""fr_m11h_new42_import.py — the product owner's decision on the 42 newer M11-H fr-CA pairs (2026-11-26).

    python -I tests/l10n/fr_m11h_new42_import.py [--apply]

"Approve all 42 … with 4 edits" (reactionSurprised, reactionSeeYourPoint, callGameChoose, admin invIntro); the other 38
exactly as drafted. Validates before writing and refuses on any mismatch: every key in its OWN resource, an approved-as-
drafted string unchanged since the table was produced, an edit keeping the English placeholders. Records each decision
in the ledger as PRODUCT-OWNER EDITORIAL approval — never linguistic certification. Row 42 (the Game Now push template)
is two ledger items, its title and its body; the database text already equals the approved draft (read, never written
here). The 109 earlier approvals are not touched.
"""

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fr_review as fr  # noqa: E402

LEDGER = Path(__file__).resolve().parents[2] / "l10n" / "fr-review" / "ledger.json"
NOTE = ("M11-H product-owner editorial decision on the 42 newer pairs, 2026-11-26 (4 edits, 38 as drafted); "
        "editorial approval, not independent linguistic certification")

APP = ['reactionSurprised', 'reactionSeeYourPoint', 'reactionKeepGoing', 'reactionWasFun', 'reactionsCaption',
       'reactionTheirs', 'reactionFailed', 'callGamePlay', 'callGameChoose', 'callGameInvited', 'callGameAccept',
       'callGameDecline', 'callGameSent', 'callGameContinue', 'callGameBackToCall', 'callGameOnCall',
       'callGameFailed', 'callGameCancel']
ADMIN = ['navInvitations', 'invTitle', 'invIntro', 'invIssueTitle', 'invJurisdiction', 'invExpires', 'invDecision',
         'invIssue', 'invIssued', 'invNone', 'colJurisdiction', 'colExpires', 'colInvState', 'invRevoke',
         'invRevokeReason', 'errSwitchedOff', 'errVerificationRequired', 'errLinkUnavailable', 'errInvitationRefused',
         'invStates.active', 'invStates.revoked', 'invStates.redeemed', 'invStates.expired']
EDITS = {
    'app:reactionSurprised': 'Je ne m’y attendais pas',
    'app:reactionSeeYourPoint': 'Je vois ce que vous voulez dire',
    'app:callGameChoose': 'Choisissez un jeu pour jouer ensemble',
    'admin:invIntro': ('Chaque invitation donne accès à une seule personne dans une seule juridiction. Son lien n’est '
                       'affiché qu’une seule fois, au moment de sa création : envoyez-le uniquement à cette personne '
                       'par un canal approuvé et ne le copiez jamais dans une demande, un billet ou un journal.'),
}
PUSH = {'notif:game_now.found:title': ("Someone's ready to play", 'Une personne est prête à jouer'),
        'notif:game_now.found:body': ('Open Twinnin to decide.', 'Ouvrez Twinnin pour décider.')}


def js_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    apply = "--apply" in sys.argv
    items = {i["id"]: i for i in fr.app_items() + fr.admin_items()}
    led = json.loads(LEDGER.read_bytes().decode("utf-8"))
    problems, final = [], {}
    for kid in ["app:" + k for k in APP] + ["admin:" + k for k in ADMIN]:
        it = items.get(kid)
        if it is None:
            problems.append(kid + ": not in its resource")
            continue
        if kid in led["entries"]:
            problems.append(kid + ": already in the ledger")
        new = EDITS.get(kid, it["fr"])
        if fr.placeholders(new) != fr.placeholders(it["en"]):
            problems.append(kid + ": placeholders differ from the English")
        final[kid] = (it["en"], new, kid in EDITS)
    db = {r["k"]: r for r in fr.sql(
        "select 'notif:'||class||':title' k, title t from app.notification_templates "
        "where class='game_now.found' and locale='fr-CA' union all "
        "select 'notif:'||class||':body', body from app.notification_templates "
        "where class='game_now.found' and locale='fr-CA'")}
    for kid, (en, frt) in PUSH.items():
        if (db.get(kid) or {}).get("t") != frt:
            problems.append(kid + ": DEV text is not the approved draft")
        final[kid] = (en, frt, False)
    edits = sum(1 for v in final.values() if v[2])
    print("decisions 42 (rows) · ledger items %d · app %d · admin %d · push %d · edits %d"
          % (len(final), len(APP), len(ADMIN), len(PUSH), edits))
    if problems or len(final) != 43 or edits != 4:
        print("REFUSED:", *problems, sep="\n  ")
        return 1
    if not apply:
        print("validated — run with --apply")
        return 0

    raw = fr.APP_FR.read_bytes()
    crlf = b"\r\n" in raw
    arb = json.loads(raw.decode("utf-8"))
    for kid in ["app:" + k for k in APP]:
        arb[kid[4:]] = final[kid][1]
    text = json.dumps(arb, ensure_ascii=False, indent=2) + "\n"
    fr.APP_FR.write_bytes((text.replace("\n", "\r\n") if crlf else text).encode("utf-8"))

    js = fr.ADMIN.read_text(encoding="utf-8")
    cut = js.index("  fr: {")
    head, fb = js[:cut], js[cut:]
    for kid, new in EDITS.items():
        if kid.startswith("admin:"):
            old = "%s: %s" % (kid[6:], js_string(items[kid]["fr"]))
            assert fb.count(old) == 1, kid
            fb = fb.replace(old, "%s: %s" % (kid[6:], js_string(new)))
    fr.ADMIN.write_bytes((head + fb).encode("utf-8"))

    for kid, (en, frt, _) in final.items():
        led["entries"][kid] = {"reviewer": "product-owner-editorial", "reviewed_on": "2026-11-26",
                               "sha": fr.sha(en, frt), "approval": "product_owner_editorial", "note": NOTE}
    nl = b"\r\n" if b"\r\n" in LEDGER.read_bytes() else b"\n"
    out = json.dumps(led, ensure_ascii=False, indent=2).encode("utf-8")
    if nl == b"\r\n":
        out = out.replace(b"\n", b"\r\n")
    LEDGER.write_bytes(out + nl)

    back = {i["id"]: i for i in fr.app_items() + fr.admin_items()}
    bad = [k for k, (_, t, _) in final.items() if not k.startswith("notif:") and back[k]["fr"] != t]
    print("applied · ledger items %d · read-back mismatches %d" % (len(final), len(bad)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
