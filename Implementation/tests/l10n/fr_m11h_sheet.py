"""fr_m11h_sheet.py — functional completion (2026-11-25). Approval sheet for the new strings: the You tab's account
surfaces, unmatch, escalation and Game Now.

    python -I tests/l10n/fr_m11h_sheet.py   # writes l10n/fr-review/Twinnin-frCA-m11h-approval.xlsx

English and a Claude DRAFT French. They stay `unreviewed` until the product owner returns this sheet; only then are
they recorded in the ledger as product-owner EDITORIAL approval (never linguistic certification). The intensity-level
names (comfortIcebreaker..comfortChemistry) are kept in English, like the Play tab's level names and the game titles:
whether level names are translated is the owner's decision. Reads the arb files live; writes only this sheet.
"""

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fr_review_sheet as sheet  # noqa: E402

KEYS = [
    ('accountLoadFailed', 'You tab / account surfaces (AC-02..AC-14, SF-05)'),
    ('languageTitle', 'AC-07 Language'),
    ('languageIntro', 'AC-07 Language'),
    ('languageFailed', 'AC-07 Language'),
    ('comfortTitle', 'AC-05 Comfort level'),
    ('comfortIntro', 'AC-05 Comfort level'),
    ('comfortIcebreaker', 'AC-05 Comfort level'),
    ('comfortRomantic', 'AC-05 Comfort level'),
    ('comfortFlirty', 'AC-05 Comfort level'),
    ('comfortChemistry', 'AC-05 Comfort level'),
    ('comfortIcebreakerDetail', 'AC-05 Comfort level'),
    ('comfortRomanticDetail', 'AC-05 Comfort level'),
    ('comfortFlirtyDetail', 'AC-05 Comfort level'),
    ('comfortChemistryDetail', 'AC-05 Comfort level'),
    ('comfortFailed', 'AC-05 Comfort level'),
    ('regionTitle', 'AC-10 Region status'),
    ('regionBody', 'AC-10 Region status'),
    ('regionChangeRow', 'AC-10 Region status'),
    ('regionChangeDetail', 'AC-10 Region status'),
    ('blockedTitle', 'SF-05 Blocked accounts'),
    ('blockedIntro', 'SF-05 Blocked accounts'),
    ('blockedEmpty', 'SF-05 Blocked accounts'),
    ('blockedUnknownName', 'SF-05 Blocked accounts'),
    ('blockedUnblockAction', 'SF-05 Blocked accounts'),
    ('unblockConfirmHeadline', 'SF-05 Unblock'),
    ('unblockConfirmBody', 'SF-05 Unblock'),
    ('unblockConfirmAction', 'SF-05 Unblock'),
    ('privacyTitle', 'AC-08/AC-14 data-rights REQUESTS'),
    ('privacyIntro', 'AC-08/AC-14 data-rights REQUESTS'),
    ('privacyExportRow', 'AC-08/AC-14 data-rights REQUESTS'),
    ('privacyExportDetail', 'AC-08/AC-14 data-rights REQUESTS'),
    ('privacyDeleteRow', 'AC-08/AC-14 data-rights REQUESTS'),
    ('privacyDeleteDetail', 'AC-08/AC-14 data-rights REQUESTS'),
    ('privacyExportDraft', 'AC-08/AC-14 data-rights REQUESTS'),
    ('privacyDeleteDraft', 'AC-08/AC-14 data-rights REQUESTS'),
    ('signOutHeadline', 'Sign out'),
    ('signOutBody', 'Sign out'),
    ('signOutAction', 'Sign out'),
    ('unmatchRow', 'CN-13 Unmatch'),
    ('unmatchRowDetail', 'CN-13 Unmatch'),
    ('unmatchConfirmHeadline', 'CN-13 Unmatch'),
    ('unmatchConfirmBody', 'CN-13 Unmatch'),
    ('unmatchConfirmAction', 'CN-13 Unmatch'),
    ('youProfileSection', 'You tab rows'),
    ('youEditProfileRow', 'You tab rows'),
    ('youEditProfileDetail', 'You tab rows'),
    ('youInterestsRow', 'You tab rows'),
    ('youInterestsDetail', 'You tab rows'),
    ('youPhotosRow', 'You tab rows'),
    ('youPhotosDetail', 'You tab rows'),
    ('youPreferencesRow', 'You tab rows'),
    ('youPreferencesDetail', 'You tab rows'),
    ('youComfortRow', 'You tab rows'),
    ('youComfortDetail', 'You tab rows'),
    ('youSettingsSection', 'You tab rows'),
    ('youLanguageRow', 'You tab rows'),
    ('youRegionRow', 'You tab rows'),
    ('youRegionDetail', 'You tab rows'),
    ('youSafetySection', 'You tab rows'),
    ('youBlockedRow', 'You tab rows'),
    ('youBlockedDetail', 'You tab rows'),
    ('youSafetyResourcesRow', 'You tab rows'),
    ('youSafetyResourcesDetail', 'You tab rows'),
    ('youPrivacyRow', 'You tab rows'),
    ('youPrivacyDetail', 'You tab rows'),
    ('youSignOutRow', 'You tab rows'),
    ('youSignOutDetail', 'You tab rows'),
    ('escalationQuestion', 'PL-23/24 escalation (private, bilateral)'),
    ('escalationExplainer', 'PL-23/24 escalation (private, bilateral)'),
    ('escalationYes', 'PL-23/24 escalation (private, bilateral)'),
    ('escalationStay', 'PL-23/24 escalation (private, bilateral)'),
    ('gameNowRow', 'FDD 5.5 Game Now'),
    ('gameNowRowDetail', 'FDD 5.5 Game Now'),
    ('gameNowTitle', 'FDD 5.5 Game Now'),
    ('gameNowIntro', 'FDD 5.5 Game Now'),
    ('gameNowChoose', 'FDD 5.5 Game Now'),
    ('gameNowSearching', 'FDD 5.5 Game Now'),
    ('gameNowSearchingBody', 'FDD 5.5 Game Now'),
    ('gameNowStop', 'FDD 5.5 Game Now'),
    ('gameNowFound', 'FDD 5.5 Game Now'),
    ('gameNowFoundBody', 'FDD 5.5 Game Now'),
    ('gameNowPlay', 'FDD 5.5 Game Now'),
    ('gameNowNotThisTime', 'FDD 5.5 Game Now'),
    ('gameNowDecided', 'FDD 5.5 Game Now'),
    ('gameNowDecidedBody', 'FDD 5.5 Game Now'),
    ('gameNowStarted', 'FDD 5.5 Game Now'),
    ('gameNowClosed', 'FDD 5.5 Game Now'),
    ('gameNowClosedBody', 'FDD 5.5 Game Now'),
    ('gameNowTryAgain', 'FDD 5.5 Game Now'),
    ('gameNowUnavailable', 'FDD 5.5 Game Now'),
    ('gameNowUnavailableBody', 'FDD 5.5 Game Now'),
    ('gameNowInviteMatch', 'FDD 5.5 Game Now'),
    ('gameNowInviteMatchDetail', 'FDD 5.5 Game Now'),
    ('gameNowCheckFailed', 'FDD 5.5 Game Now'),
]


def main():
    en = json.loads(sheet.fr.APP_EN.read_text(encoding="utf-8"))
    frr = json.loads(sheet.fr.APP_FR.read_text(encoding="utf-8"))
    sheet.OUT = sheet.fr.OUT / "Twinnin-frCA-m11h-approval.xlsx"
    data = [["app", "app:" + k, en[k], frr[k], "draft_unreviewed", note, "", ""] for k, note in KEYS]
    for k, _ in KEYS:
        assert sheet.fr.placeholders(en[k]) == sheet.fr.placeholders(frr[k]), k
    sheet.write(data)
    print("%s — %d rows" % (sheet.OUT, len(data)))


if __name__ == "__main__":
    main()
