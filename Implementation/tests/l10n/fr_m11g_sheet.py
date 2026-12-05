"""fr_m11g_sheet.py — M11-G (R-2, CR-059). Approval sheet for the six new strings: the sample-venue label and the
invitation-entry screen.

    python -I tests/l10n/fr_m11g_sheet.py   # writes l10n/fr-review/Twinnin-frCA-m11g-approval.xlsx

English and a Claude DRAFT French. They stay `unreviewed` until the product owner returns this sheet; only then are
they recorded in the ledger as product-owner EDITORIAL approval (never linguistic certification). Reads the arb files
live; writes only this sheet.
"""

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fr_review_sheet as sheet  # noqa: E402

KEYS = [
    ("dateSampleVenue", "R-2. Label on every sample venue in the closed beta. Says it is an example, not a real listing."),
    ("invitationHeadline", "CR-059. Headline of the invitation-entry screen."),
    ("invitationBody", "CR-059. Why the screen exists. Neutral: never says why the place is invitation-only."),
    ("invitationLabel", "CR-059. Field label (also the accessibility label)."),
    ("invitationSubmit", "CR-059. Submit action; matches the approved 'Continuer'."),
    ("invitationInvalid", "CR-059. ONE neutral refusal for every unusable code. Must never say expired / used / revoked."),
]


def main():
    en = json.loads(sheet.fr.APP_EN.read_text(encoding="utf-8"))
    frr = json.loads(sheet.fr.APP_FR.read_text(encoding="utf-8"))
    sheet.OUT = sheet.fr.OUT / "Twinnin-frCA-m11g-approval.xlsx"
    data = [["app", "app:" + k, en[k], frr[k], "draft_unreviewed", note, "", ""] for k, note in KEYS]
    for k, _ in KEYS:
        assert sheet.fr.placeholders(en[k]) == sheet.fr.placeholders(frr[k]), k
    sheet.write(data)
    print("%s — %d rows" % (sheet.OUT, len(data)))


if __name__ == "__main__":
    main()
