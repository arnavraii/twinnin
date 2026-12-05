"""fr_play_tab_sheet.py — M11-D. Approval sheet for the Play tab's hard-coded English.

    python -I tests/l10n/fr_play_tab_sheet.py   # writes l10n/fr-review/Twinnin-frCA-play-tab-approval.xlsx

Found by the French emulator pass (2026-11-19): `play_tab.dart` and `play_controller.dart` render 21
English sentences as LITERALS, outside the localization catalogue — so they were never in the review
sheet, never translated, and invisible to every catalogue-based check. They stay as they are until the
product owner approves French for them: moving them into the catalogue without approved French would
either ship unapproved text or break the zero-gap ratchet (`locale_completeness_test`).

The proposed key is the stable id; English is verbatim from the source; French is a Claude DRAFT,
UNREVIEWED. Writes only this sheet.
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fr_review_sheet as sheet  # noqa: E402

ROWS = [
    # (proposed key, English verbatim, draft, note)
    ("playTitle", "Games built for two", "Des jeux pensés pour deux", "Rule 34 phrasing: never a catalogue count."),
    ("playIntro", "A game needs both of you. Invite someone you have matched with, and play when they join.",
     "Un jeu se joue à deux. Invitez une personne avec qui vous avez un match, puis jouez quand elle vous rejoint.", ""),
    ("playLoadingMatches", "Loading your matches…", "Chargement de vos matchs…", ""),
    ("playNoMatches", "No one to play with yet. Matches appear here.",
     "Personne avec qui jouer pour l'instant. Vos matchs apparaîtront ici.", ""),
    ("playYourMatches", "YOUR MATCHES", "VOS MATCHS", "Section caption (uppercase)."),
    ("playInviting", "Inviting…", "Invitation en cours…", ""),
    ("playInvite", "Invite to play", "Inviter à jouer", ""),
    ("playStarting", "Starting…", "Démarrage…", ""),
    ("playInProgress", "IN PROGRESS", "EN COURS", "Section caption (uppercase)."),
    ("playSessionWith", "{game} with {name}", "{game} avec {name}", "{game} is the English game name (titles not translated)."),
    ("playBothReady", "Both ready — continue", "Tout le monde est prêt — continuer",
     "Epicene on purpose: 'Vous êtes prêts' would be gendered."),
    ("playTapWhenReady", "Tap when you are ready", "Touchez quand vous voulez commencer",
     "Reworded to stay epicene ('prêt/prête')."),
    ("playLoadFailed", "That did not load.", "Le chargement n'a pas fonctionné.", ""),
    ("playRetry", "Try again", "Réessayer", ""),
    ("playWaitingReady", "Waiting for {name} to be ready", "En attente de {name}",
     "Shorter than the English to stay epicene; 'to be ready' is implied by the screen."),
    ("playNoMoreCards", "No more cards for this pair right now", "Plus de cartes pour vous deux pour l'instant", ""),
    ("playOffline", "You are offline.", "Vous êtes hors ligne.", ""),
    ("playSignInAgain", "Sign in again to play.", "Reconnectez-vous pour jouer.", ""),
    ("playCannotStart", "You cannot start a game with them right now.",
     "Vous ne pouvez pas commencer une partie avec cette personne pour l'instant.", ""),
    ("playNotAvailable", "That is not available.", "Ce n'est pas disponible.", ""),
    ("playDidNotWork", "That did not work. Try again.", "Ça n'a pas fonctionné. Réessayez.", ""),
]


def main():
    sheet.OUT = sheet.fr.OUT / "Twinnin-frCA-play-tab-approval.xlsx"
    data = [["app", "app:" + key, en, draft, "draft_unreviewed",
             ("Hard-coded today in play_tab.dart / play_controller.dart. " + note).strip(), "", ""]
            for key, en, draft, note in ROWS]
    for key, en, draft, _ in ROWS:
        assert sheet.fr.placeholders(en) == sheet.fr.placeholders(draft), key
    sheet.write(data)
    print("%s — %d rows" % (sheet.OUT, len(data)))


if __name__ == "__main__":
    sys.exit(main())
