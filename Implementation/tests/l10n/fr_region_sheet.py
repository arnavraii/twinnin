"""fr_region_sheet.py — CR-055 / SY-12. Approval sheet for the "not available where you are" screen.

    python -I tests/l10n/fr_region_sheet.py   # writes l10n/fr-review/Twinnin-frCA-region-unavailable-approval.xlsx

The six SY-12 strings were added with English and a Claude DRAFT French (M11-E verdict, 2026-11-20: "review the new
French strings through the existing editorial process without reopening M11-D"). They are `unreviewed` in the
inventory until the product owner returns this sheet; the import then records them in the ledger as product-owner
EDITORIAL approval (never linguistic certification). Reads the arb files live; writes only this sheet.
"""

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fr_review_sheet as sheet  # noqa: E402

KEYS = [
    ("regionUnavailableHeadline", "Headline. Neutral: never says why, never 'restricted' or 'suspended'."),
    ("regionUnavailableBody", "What is paused and what is kept. 'offert' (not 'disponible') to avoid repeating the headline."),
    ("regionUnavailableStillAvailable", "Mirrors the approved SF-09 'still available' sentence, plus 'faire appel d'une décision'."),
    ("regionUnavailableHelp", "Route label; matches the approved 'Aide et soutien'."),
    ("regionUnavailableSafety", "Route label; matches the approved 'Ressources de sécurité'."),
    ("regionUnavailableContinue", "Dismiss route; matches the approved 'Continuer'."),
]


def main():
    en = json.loads(sheet.fr.APP_EN.read_text(encoding="utf-8"))
    frr = json.loads(sheet.fr.APP_FR.read_text(encoding="utf-8"))
    sheet.OUT = sheet.fr.OUT / "Twinnin-frCA-region-unavailable-approval.xlsx"
    data = [["app", "app:" + k, en[k], frr[k], "draft_unreviewed", "SY-12 (CR-055). " + note, "", ""]
            for k, note in KEYS]
    for k, _ in KEYS:
        assert sheet.fr.placeholders(en[k]) == sheet.fr.placeholders(frr[k]), k
    sheet.write(data)
    print("%s — %d rows" % (sheet.OUT, len(data)))


if __name__ == "__main__":
    sys.exit(main())
