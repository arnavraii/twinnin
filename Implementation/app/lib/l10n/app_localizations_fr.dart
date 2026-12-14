// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class L10nFr extends L10n {
  L10nFr([String locale = 'fr']) : super(locale);

  @override
  String get appName => 'Twinnin';

  @override
  String get workingMark => 'marque de travail';

  @override
  String get welcomeSignIn => 'J\'ai déjà un compte';

  @override
  String get dobHeadline => 'Confirmons que vous avez 18 ans ou plus';

  @override
  String get dobBody =>
      'Twinnin s\'adresse aux adultes. Nous demandons votre date de naissance, et nous la vérifions — l\'inscrire n\'est pas une simple formalité.';

  @override
  String get dobLabel => 'Date de naissance';

  @override
  String get dobHintDay => 'JJ';

  @override
  String get dobHintMonth => 'MM';

  @override
  String get dobHintYear => 'AAAA';

  @override
  String get dobContinue => 'Continuer';

  @override
  String get dobIncomplete => 'Inscrivez une date complète pour continuer.';

  @override
  String get dobPrivacyClaim =>
      'Votre profil reste privé jusqu\'à votre admissibilité';

  @override
  String get dobPrivacyDetail =>
      'Personne ne peut voir votre profil, vous envoyer de mentions J\'aime ou vous écrire avant cette étape.';

  @override
  String get dobKeptClaim =>
      'Nous conservons votre date de naissance, pas de scan de votre visage';

  @override
  String get dobKeptDetail =>
      'Pour vous inscrire, nous demandons votre date de naissance et un moyen de vous joindre. Rien de plus.';

  @override
  String get dobCheckedClaim =>
      'Nous la comparons à ce que la boutique d\'applications de votre appareil sait déjà';

  @override
  String get dobCheckedDetail =>
      'Lorsque c\'est possible. Cette information ne sort pas de chez nous et n\'est jamais montrée à qui que ce soit.';

  @override
  String get accountHeadline => 'Où pouvons-nous vous joindre?';

  @override
  String get accountBody =>
      'Nous envoyons un code pour confirmer que nous pouvons vraiment vous joindre. C\'est distinct de votre âge — l\'un ne remplace pas l\'autre. Vos données de compte sont conservées au Canada.';

  @override
  String get accountEmailLabel => 'Courriel';

  @override
  String get accountPhoneLabel => 'Téléphone';

  @override
  String get accountSendCode => 'Envoyez-moi un code';

  @override
  String get accountOrDivider => 'ou';

  @override
  String get accountGoogle => 'Continuer avec Google';

  @override
  String get accountGoogleNote =>
      'La connexion avec Google confirme votre adresse courriel. Elle ne confirme pas votre âge.';

  @override
  String get accountCodeHeadline => 'Inscrivez le code';

  @override
  String accountCodeSentTo(String contact) {
    return 'Nous avons envoyé un code à $contact.';
  }

  @override
  String get accountCodeLabel => 'Votre code';

  @override
  String get accountCodeConfirm => 'Confirmer';

  @override
  String get accountCodeResend => 'Renvoyer le code';

  @override
  String get accountCodeInvalid =>
      'Ce code ne correspond pas. Vérifiez-le et réessayez.';

  @override
  String get checkingHeadline => 'Un instant';

  @override
  String get checkingBody => 'Préparation de votre compte.';

  @override
  String get under18Headline => 'Vous devez avoir 18 ans pour utiliser Twinnin';

  @override
  String get under18Body =>
      'Merci de votre intérêt. Nous supprimerons les renseignements que vous avez inscrits.';

  @override
  String get under18Footnote =>
      'Si vous croyez qu\'il y a erreur, vous pouvez écrire au soutien.';

  @override
  String get additionalHeadline => 'Il nous manque une étape';

  @override
  String get additionalBody =>
      'Avant de continuer, nous devons confirmer deux ou trois choses. Cela prend habituellement quelques minutes.';

  @override
  String get additionalContinue => 'Voir ce qu\'il faut';

  @override
  String get additionalLater => 'Pas maintenant';

  @override
  String get statusTitle => 'Votre compte';

  @override
  String get statusAgeEligible => 'Admissibilité selon l\'âge';

  @override
  String get statusAgeEligibleYes => 'Confirmée';

  @override
  String get statusAgeEligiblePending => 'Pas encore confirmée';

  @override
  String get statusAgeEligibleNote =>
      'C\'est ce qui vous permet de voir et d\'être vu. Cela ne dit pas qui vous êtes.';

  @override
  String get statusAccountVerified => 'Coordonnées';

  @override
  String get statusAccountVerifiedYes => 'Confirmées';

  @override
  String get statusAccountVerifiedNo => 'Non confirmées';

  @override
  String get statusAccountVerifiedNote =>
      'Vous seul avez accès à ces renseignements.';

  @override
  String get statusNotOffered => 'Pas encore offert';

  @override
  String get statusPhotoVerified => 'Vérification de la photo';

  @override
  String get statusIdentityVerified => 'Vérification de l\'identité';

  @override
  String get statusCapabilityNote =>
      'Nous n\'offrons pas encore cette option. Ce n\'est pas quelque chose qui vous manque.';

  @override
  String get tabDiscover => 'Explorer';

  @override
  String get tabPlay => 'Jouer';

  @override
  String get tabConnections => 'Liens';

  @override
  String get tabYou => 'Vous';

  @override
  String get gateHeadline => 'Pas tout à fait';

  @override
  String get gateBody =>
      'Terminez votre inscription et cette section s\'ouvrira.';

  @override
  String get gateContinueSetup => 'Terminer l\'inscription';

  @override
  String get errorOfflineHeadline => 'Vous êtes hors ligne';

  @override
  String get errorOfflineBody => 'Vérifiez votre connexion, puis réessayez.';

  @override
  String get errorUnavailableHeadline => 'Ça n\'a pas fonctionné';

  @override
  String get errorUnavailableBody =>
      'Un problème de notre côté. Réessayez dans un moment.';

  @override
  String get errorRejectedHeadline => 'Nous n\'avons pas pu faire cela';

  @override
  String get errorRejectedBody =>
      'Réessayez, ou écrivez au soutien si cela se répète.';

  @override
  String get errorRetry => 'Réessayer';

  @override
  String get reducedMotionReveal =>
      'Les deux réponses sont affichées en même temps.';

  @override
  String get back => 'Retour';

  @override
  String get discoverPass => 'Passer';

  @override
  String get discoverLike => 'J\'aime';

  @override
  String get discoverInvite => 'Inviter à jouer';

  @override
  String get discoverEmptyHeadline => 'Nous élargissons la recherche';

  @override
  String get discoverEmptyBody =>
      'Personne à votre distance habituelle pour l\'instant, alors nous cherchons plus loin. Nous continuons — revenez bientôt.';

  @override
  String get discoverAdjustPreferences => 'Modifier les préférences';

  @override
  String get distanceUnder5 => 'Tout près';

  @override
  String get distance5to10 => 'À quelques minutes';

  @override
  String get distance10to25 => 'À l\'autre bout de la ville';

  @override
  String get distance25to50 => 'Plus loin';

  @override
  String get distanceOver50 => 'Très loin';

  @override
  String get distanceUnknown => '';

  @override
  String get matchHeadline => 'C\'est un match';

  @override
  String matchBody(String name) {
    return '$name veut jouer aussi.';
  }

  @override
  String get matchPlayNow => 'Jouer maintenant';

  @override
  String get matchKeepLooking => 'Continuer à explorer';

  @override
  String get matchCeilingNote => 'Vous commencerez au niveau Brise-glace.';

  @override
  String get connectionsTitle => 'Liens';

  @override
  String get connectionsEmptyHeadline => 'Rien ici pour l\'instant';

  @override
  String get connectionsEmptyBody =>
      'Vos matchs apparaîtront ici. Jouez ensemble pour transformer un match en lien.';

  @override
  String get connectionsMatchedNotConnected => 'Jouer';

  @override
  String get connectionsPlayToUnlock => 'Jouez pour commencer à discuter';

  @override
  String get prefsTitle => 'Qui aimeriez-vous rencontrer';

  @override
  String get prefsAgeRange => 'Tranche d\'âge';

  @override
  String get prefsDistance => 'Distance maximale';

  @override
  String prefsDistanceValue(int km) {
    return '$km km';
  }

  @override
  String get prefsHideDistance => 'Masquer ma distance';

  @override
  String get prefsHideDistanceNote =>
      'Les autres ne verront pas à quelle distance vous êtes. Vous apparaîtrez quand même dans leurs résultats — cela ne réduit pas votre visibilité.';

  @override
  String get prefsSave => 'Enregistrer';

  @override
  String get gameLeave => 'Quitter';

  @override
  String get gameSafety => 'Sécurité';

  @override
  String gameRound(int n) {
    return 'Manche $n';
  }

  @override
  String get gameStillThinking => 'Réflexion en cours…';

  @override
  String gameWaitingFor(String name) {
    return 'En attente de $name';
  }

  @override
  String get gameAnswerNotSent => 'Ça n\'a pas fonctionné.';

  @override
  String get gameAnswerTryAgain => 'Réessayer';

  @override
  String get gameAnswerStillYours =>
      'Votre choix est toujours là où vous l\'avez mis.';

  @override
  String get profileFlowLoading => 'Un instant.';

  @override
  String get profileFlowReady => 'C\'est tout.';

  @override
  String get profileFlowFailed => 'Ça n\'a pas fonctionné. Réessayez.';

  @override
  String get photosTitle => 'Vos photos';

  @override
  String get photosWhy =>
      'Restez vous-même : aucune nudité et aucune photo d\'une autre personne. Les photos qui enfreignent les règles sont retirées.';

  @override
  String get photosEmpty => 'Aucune photo pour l\'instant.';

  @override
  String get photosAdd => 'Ajouter une photo';

  @override
  String get photosRemove => 'Retirer';

  @override
  String get photosDone => 'Terminé';

  @override
  String get photosStateWaiting => 'En attente de vérification';

  @override
  String get photosStateApproved => 'Visible pour les autres';

  @override
  String get photosStateRejected => 'Non acceptée';

  @override
  String get photosStateRemoved => 'Retirée';

  @override
  String photosWaitingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos sont en attente de vérification.',
      one: 'Une photo est en attente de vérification.',
    );
    return '$_temp0';
  }

  @override
  String get photosNoneApprovedYet =>
      'Tant qu\'aucune photo n\'est approuvée, votre profil ne sera montré à personne.';

  @override
  String photosA11yItem(int position, String status) {
    return 'Photo $position. $status.';
  }

  @override
  String get photosOnlyYou =>
      'Personne d\'autre que vous ne peut voir cette photo avant son approbation.';

  @override
  String get photosReplace => 'Remplacer la photo';

  @override
  String get photosAdded => 'Photo ajoutée';

  @override
  String get myPhotosTitle => 'Vos scènes';

  @override
  String myPhotosCount(int count, int max) {
    return '$count sur $max';
  }

  @override
  String get myPhotosMain => 'Scène d’ouverture';

  @override
  String get myPhotosChipPending => 'En attente';

  @override
  String get myPhotosChipRejected => 'Non approuvée';

  @override
  String get myPhotosHint =>
      'Maintenez et glissez pour réordonner. Votre scène d’ouverture est la première que les gens voient.';

  @override
  String get myPhotosMakeMain => 'Définir comme scène d’ouverture';

  @override
  String get myPhotosMoveEarlier => 'Déplacer avant';

  @override
  String get myPhotosMoveLater => 'Déplacer après';

  @override
  String get myPhotosMainPendingNote =>
      'Elle deviendra votre photo principale pour les autres une fois approuvée. D\'ici là, ils voient votre première photo approuvée.';

  @override
  String get myPhotosOrderFailed =>
      'Nous n\'avons pas pu enregistrer le nouvel ordre. Vos photos sont affichées telles qu\'elles sont.';

  @override
  String myPhotosOpen(int position) {
    return 'Ouvrir la photo $position';
  }

  @override
  String get youPromptsRow => 'Questions du profil';

  @override
  String get youPromptsDetail => 'Répondez à jusqu\'à trois questions';

  @override
  String get promptsTitle => 'Choisissez vos moments.';

  @override
  String get promptsIntro =>
      'Choisissez jusqu\'à trois questions. Vos réponses apparaissent sur votre profil.';

  @override
  String get promptsChoose => 'Choisir une question';

  @override
  String get promptsAnswerHint => 'Votre réponse';

  @override
  String get promptsChange => 'Changer de question';

  @override
  String get promptsRemove => 'Retirer';

  @override
  String get promptsSave => 'Ajouter à mon histoire';

  @override
  String get promptsSaved => 'Enregistré. Vos réponses sont sur votre profil.';

  @override
  String get promptsSaveFailed =>
      'Nous n\'avons pas pu enregistrer vos questions. Veuillez réessayer.';

  @override
  String get storyChapterFirst => 'Première impression';

  @override
  String get storyChapterBeyond => 'Au-delà de la photo';

  @override
  String get storyChapterConnect => 'Faisons connaissance';

  @override
  String get storyProgress => 'Progression du profil';

  @override
  String get sparkSend => 'Étincelle';

  @override
  String sparkSendTo(String name) {
    return 'Envoyer une étincelle à $name';
  }

  @override
  String get sparkPass => 'Passer';

  @override
  String sparkInviteTitle(String name) {
    return 'Commencez par un jeu, $name';
  }

  @override
  String get sparkInviteBody =>
      'Envoyez une étincelle avec une invitation à jouer. Si l\'étincelle est réciproque, vous jouez à un jeu pour deux — la conversation s\'ouvre seulement si vous choisissez tous les deux de continuer.';

  @override
  String get sparkInviteAction => 'Étinceler et inviter à jouer';

  @override
  String get secretTeaserTitle => 'Étincelle secrète';

  @override
  String secretTeaserBody(String name) {
    return '$name garde une photo privée. Cette personne peut choisir de vous la montrer une fois que vous discutez tous les deux.';
  }

  @override
  String get storyPreviewPending =>
      'En attente de vérification — vous seul·e la voyez';

  @override
  String get storyPreviewTitle => 'Aperçu';

  @override
  String get storyTitle => 'Votre histoire';

  @override
  String get storyIntro =>
      'Vos photos et vos réponses alternent sur votre profil. Nous suggérons 4 photos et 3 réponses — rien n\'est obligatoire.';

  @override
  String get storyOrderTitle => 'Ordre du profil';

  @override
  String storyPhotoSlot(int n) {
    return 'Photo $n';
  }

  @override
  String storyQuestionSlot(int n) {
    return 'Question $n';
  }

  @override
  String get storyEmptyPhotoSlot => 'Aucune photo ici pour l\'instant';

  @override
  String get storyEmptyQuestionSlot => 'Aucune réponse ici pour l\'instant';

  @override
  String get storyEditPhotos => 'Modifier les photos';

  @override
  String get storyEditAnswers => 'Modifier les réponses';

  @override
  String get storyPreview => 'Aperçu de mon histoire';

  @override
  String get storyEditRow => 'Modifier l\'histoire';

  @override
  String get storyEditRowDetail =>
      'Photos, réponses et votre étincelle secrète';

  @override
  String get storyContinue => 'Continuer';

  @override
  String get secretTitle => 'Étincelle secrète';

  @override
  String get secretIntro =>
      'Une photo privée facultative — séduisante, jamais explicite. Personne ne la voit à moins que vous la partagiez avec une connexion une fois que vous discutez. Vous pouvez arrêter de la partager à tout moment.';

  @override
  String get secretRules =>
      'Les règles habituelles s\'appliquent : aucune nudité ni contenu sexuel. Une photo qui les enfreint est retirée.';

  @override
  String get secretAdd => 'Ajouter une étincelle secrète';

  @override
  String get secretReplace => 'Remplacer';

  @override
  String get secretRemove => 'Retirer';

  @override
  String get secretStatePending => 'En attente de vérification';

  @override
  String get secretStateApproved => 'Approuvée — prête à partager';

  @override
  String get secretStateRejected =>
      'Non approuvée. Remplacez-la ou retirez-la.';

  @override
  String get secretSharedWith => 'Partagée avec';

  @override
  String get secretNotShared => 'Partagée avec personne.';

  @override
  String get secretStopSharing => 'Arrêter de partager';

  @override
  String get secretShareTitle => 'Partager avec une connexion';

  @override
  String get secretShare => 'Partager';

  @override
  String get secretShareNeedsApproval =>
      'Vous pourrez la partager une fois approuvée.';

  @override
  String get secretShareFailed =>
      'Cette connexion ne peut pas la recevoir pour le moment.';

  @override
  String get secretLimits =>
      'Une photo partagée peut quand même être photographiée ou capturée par l\'autre personne. Ne partagez que ce qui vous met à l\'aise.';

  @override
  String get secretViewRow => 'Voir son étincelle secrète';

  @override
  String get secretViewRowDetail => 'Partagée en privé avec vous';

  @override
  String get secretShareRow => 'Partager mon étincelle secrète';

  @override
  String get secretShareRowDetail =>
      'Seule cette connexion la verra. Vous pouvez arrêter à tout moment.';

  @override
  String get secretUnshareRow => 'Arrêter de partager mon étincelle secrète';

  @override
  String secretViewerNote(String name) {
    return '$name l\'a partagée avec vous en privé. Merci de respecter cette confiance.';
  }

  @override
  String get secretViewUnavailable => 'Cette photo n\'est pas disponible.';

  @override
  String get promptsStale =>
      'Vos réponses ont été modifiées sur un autre appareil. Fermez et rouvrez pour voir la version la plus récente.';

  @override
  String get promptsMoveUp => 'Monter';

  @override
  String get promptsMoveDown => 'Descendre';

  @override
  String get photosRejectedNote =>
      'Cette photo n\'a pas été approuvée : personne d\'autre ne peut la voir. Vous pouvez la remplacer par une autre.';

  @override
  String get photosApprovedNote =>
      'Approuvée. Les personnes à qui votre profil est présenté peuvent voir cette photo.';

  @override
  String get photosReplaceFailed =>
      'Nous n\'avons pas pu remplacer cette photo. Votre photo d\'origine est toujours là.';

  @override
  String get interestsTitle => 'Qu\'est-ce qui vous intéresse?';

  @override
  String interestsCount(int count, int min, int max) {
    return '$count choisis. Choisissez-en entre $min et $max.';
  }

  @override
  String get interestsSave => 'Enregistrer';

  @override
  String interestsChosen(String label) {
    return '$label, choisi';
  }

  @override
  String interestsAtMaximum(String label) {
    return '$label, non disponible — vous avez atteint le maximum';
  }

  @override
  String get interestsUntranslated => '(EN)';

  @override
  String get profileTitle => 'À propos de vous';

  @override
  String get profileWhy =>
      'C\'est ce que l\'on voit avant de décider de jouer à un jeu avec vous.';

  @override
  String get profileNameLabel => 'Votre nom';

  @override
  String get profileNameHint => 'Comment voulez-vous qu\'on vous appelle?';

  @override
  String get profileBioLabel => 'Une ligne sur vous';

  @override
  String get profileBioHint => 'Facultatif';

  @override
  String get profileIdentityLabel => 'Comment décrivez-vous votre genre?';

  @override
  String get profileSelfDescribeHint => 'Dans vos propres mots';

  @override
  String get profileVisibility =>
      'Votre nom, votre ligne et vos photos sont montrés aux personnes avec qui vous avez un match. Votre genre sert au jumelage et n\'est pas affiché comme étiquette.';

  @override
  String get profileSave => 'Enregistrer';

  @override
  String get identityWoman => 'Femme';

  @override
  String get identityMan => 'Homme';

  @override
  String get identityNonBinary => 'Non binaire';

  @override
  String get identityAgender => 'Agenre';

  @override
  String get identityGenderfluid => 'Genre fluide';

  @override
  String get identityTwoSpirit => 'Bispirituel';

  @override
  String get identitySelfDescribe => 'Je vais le décrire moi-même';

  @override
  String get identityPreferNotToSay => 'Je préfère ne pas le dire';

  @override
  String get jurisdictionCanada => 'Canada';

  @override
  String get jurisdictionUnitedStates => 'États-Unis';

  @override
  String jurisdictionNotOpen(String place) {
    return 'Nous ne sommes pas encore offerts dans la région suivante : $place. Nous vous écrirons quand ce sera le cas.';
  }

  @override
  String get gameNextQuestion => 'Question suivante';

  @override
  String get rgfRedFlag => 'Drapeau rouge';

  @override
  String get rgfGreenFlag => 'Drapeau vert';

  @override
  String get rgfRedFlagInline => 'drapeau rouge';

  @override
  String get rgfGreenFlagInline => 'drapeau vert';

  @override
  String get rgfThrowOne => 'Lancez un drapeau sur la situation.';

  @override
  String rgfPlanted(String flag) {
    return 'Votre $flag est planté.';
  }

  @override
  String rgfWaiting(String flag, String name) {
    return 'Votre $flag est planté. En attente de $name.';
  }

  @override
  String get rgfSameFlag => 'Vous avez planté le même drapeau.';

  @override
  String get rgfDifferentFlags => 'Vous avez planté des drapeaux différents.';

  @override
  String get rgfYourFlag => 'Votre drapeau';

  @override
  String rgfTheirFlag(String name) {
    return 'Le drapeau de $name';
  }

  @override
  String get rgfPlantIt => 'Le planter';

  @override
  String get rgfTakeItDown => 'Le retirer';

  @override
  String get rgfNextScenario => 'Situation suivante';

  @override
  String rgfA11yFlags(String red, String green) {
    return 'Deux drapeaux à la base. Le $red est à queue d\'aronde; le $green est une bannière carrée. Lancez-en un sur la situation.';
  }

  @override
  String rgfA11yFlagChoice(String flag, String shape) {
    return '$flag, $shape';
  }

  @override
  String get rgfA11yShapeRed => 'à queue d\'aronde';

  @override
  String get rgfA11yShapeGreen => 'bannière carrée';

  @override
  String rgfA11yPlanted(String flag) {
    return '$flag planté. Plantez-le ou retirez-le.';
  }

  @override
  String rgfA11ySame(String flag) {
    return 'Vous avez tous les deux planté le $flag.';
  }

  @override
  String rgfA11yDifferent(String own, String name, String other) {
    return 'Vous avez planté le $own. $name a planté le $other.';
  }

  @override
  String get gameChooseAgain => 'Choisir de nouveau';

  @override
  String get gameLockItIn => 'Confirmer';

  @override
  String get wyrTapOrSwipe => 'Touchez un côté ou balayez';

  @override
  String get wyrLockWhenSure => 'Confirmez votre choix';

  @override
  String get wyrBothAnswers => 'Les deux réponses';

  @override
  String get wyrSameSide => 'Vous avez choisi le même côté';

  @override
  String get gameChoseDifferently => 'Vous avez fait des choix différents';

  @override
  String get ccDealing => 'Distribution';

  @override
  String get ccTapToTurn => 'Touchez les cartes pour les retourner';

  @override
  String get ccTurning => 'Retournement';

  @override
  String get ccChooseACard => 'Choisissez une carte';

  @override
  String get ccDragToLight => 'Glissez-la vers la lumière';

  @override
  String get ccLetGo => 'Relâchez dans la lumière';

  @override
  String get ccTurningFaceUp => 'Les cartes se retournent';

  @override
  String get ccSameCard => 'Vous avez choisi la même carte';

  @override
  String get ccPassCard => 'Passer la carte';

  @override
  String get ccNextCard => 'Carte suivante';

  @override
  String a11yOptionOf(int index, int total, String label) {
    return 'Option $index sur $total, $label';
  }

  @override
  String a11yOptionChosen(int index, int total, String label) {
    return 'Option $index sur $total, $label, choisie';
  }

  @override
  String a11yRevealMatched(String own, String name, String other) {
    return 'Vous avez choisi $own. $name a choisi $other. Vous avez fait le même choix';
  }

  @override
  String a11yRevealDiffered(String own, String name, String other) {
    return 'Vous avez choisi $own. $name a choisi $other. Vous avez fait des choix différents';
  }

  @override
  String a11yStillWaiting(String name) {
    return 'Toujours en attente de $name.';
  }

  @override
  String a11yAnswerLocked(String name) {
    return 'Réponse confirmée. En attente de $name.';
  }

  @override
  String get ccA11yTurned => 'Cartes retournées face visible';

  @override
  String ccA11yYourCard(String label) {
    return '$label est votre carte. Glissez-la dans la lumière ou utilisez l\'action Passer la carte.';
  }

  @override
  String ccA11yCardPassed(String name) {
    return 'Carte passée. En attente de $name.';
  }

  @override
  String ccA11yFaceDown(int index, int total) {
    return 'Carte $index sur $total, face cachée. Touchez pour la retourner.';
  }

  @override
  String ccA11yYourCardPass(String label) {
    return 'Votre carte, $label. Passez-la dans la lumière.';
  }

  @override
  String ccA11yNotChosen(String label) {
    return 'Non choisie, $label';
  }

  @override
  String ccA11yOwnCard(String label) {
    return 'Votre carte, $label';
  }

  @override
  String ccA11yTheirCard(String name, String label) {
    return 'La carte de $name, $label';
  }

  @override
  String ccA11yTheirCardWaiting(String name) {
    return 'La carte de $name';
  }

  @override
  String wyrA11yChosen(String label) {
    return '$label choisi. Confirmez ou choisissez l\'autre côté.';
  }

  @override
  String get wimlSetItDown => 'Le déposer';

  @override
  String get wimlPickItUp => 'Le reprendre';

  @override
  String get wimlNextStatement => 'Énoncé suivant';

  @override
  String get wimlWeighItUp =>
      'Mettez votre poids du côté de la personne la plus susceptible';

  @override
  String get wimlYou => 'Vous';

  @override
  String get wimlBeamLevel =>
      'La balance est à l\'équilibre. Vous avez chacun nommé l\'autre.';

  @override
  String wimlBeamTipped(String name) {
    return 'La balance penche vers $name. Vous avez tous les deux dit que c\'est $name.';
  }

  @override
  String get wimlBeamTippedYou =>
      'La balance penche de votre côté. Vous avez tous les deux dit que c\'est vous.';

  @override
  String get wimlBeamHeld => 'La balance porte votre poids.';

  @override
  String wimlA11yPlaced(String name) {
    return 'Vous avez nommé $name. Déposez votre poids, ou reprenez-le pour choisir de nouveau.';
  }

  @override
  String wimlA11yChoose(String name) {
    return 'Plus susceptible : $name';
  }

  @override
  String wimlA11yPresent(Object name) {
    return '$name est là, son poids n\'est pas encore déposé.';
  }

  @override
  String guessMeCarryAcross(String name) {
    return 'Que dirait $name? Portez votre réponse de l\'autre côté du miroir.';
  }

  @override
  String get guessMeSetOnGlass =>
      'Celle-ci vous concerne. Déposez votre réponse sur la vitre.';

  @override
  String guessMeGuessPlaced(String name) {
    return 'Votre réponse est du côté de $name.';
  }

  @override
  String get guessMeAnswerPlaced => 'Votre réponse est sur la vitre.';

  @override
  String guessMeGuessWaiting(String name) {
    return 'Votre réponse est du côté de $name. En attente de $name.';
  }

  @override
  String guessMeAnswerWaiting(String name) {
    return 'Votre réponse est sur la vitre. En attente de $name.';
  }

  @override
  String get guessMeYourGuess => 'Votre prédiction';

  @override
  String guessMeTheirAnswer(String name) {
    return 'La réponse de $name';
  }

  @override
  String get guessMeYourAnswer => 'Votre réponse';

  @override
  String guessMeTheirGuess(String name) {
    return 'La prédiction de $name';
  }

  @override
  String guessMeSameAsPredictor(String name) {
    return 'Votre prédiction et la réponse de $name sont les mêmes.';
  }

  @override
  String guessMeDifferentAsPredictor(String name) {
    return 'Vous avez prédit une chose. $name en a choisi une autre.';
  }

  @override
  String guessMeSameAsSubject(String name) {
    return 'La prédiction de $name et votre réponse sont les mêmes.';
  }

  @override
  String guessMeDifferentAsSubject(String name) {
    return '$name a prédit une chose. Vous en avez choisi une autre.';
  }

  @override
  String get guessMeLeaveItThere => 'La laisser là';

  @override
  String get guessMeTakeItBack => 'La reprendre';

  @override
  String guessMeA11yRolePredictor(String name) {
    return 'Vous devinez ce que $name dirait. Choisissez une option, puis laissez-la là.';
  }

  @override
  String guessMeA11yRoleSubject(String name) {
    return 'Celle-ci vous concerne. $name devine votre réponse. Choisissez une option, puis laissez-la là.';
  }

  @override
  String guessMeA11yGuessPlaced(String label, String name) {
    return '$label. Votre prédiction est du côté de $name. Laissez-la là ou reprenez-la.';
  }

  @override
  String guessMeA11yAnswerPlaced(String label) {
    return '$label. Votre réponse est sur la vitre. Laissez-la là ou reprenez-la.';
  }

  @override
  String guessMeA11ySamePredictor(String label, String name) {
    return 'Vous avez prédit $label. $name a choisi la même chose.';
  }

  @override
  String guessMeA11yDifferentPredictor(
    String guess,
    String name,
    String answer,
  ) {
    return 'Vous avez prédit $guess. $name a choisi $answer.';
  }

  @override
  String guessMeA11ySameSubject(String label, String name) {
    return 'Vous avez choisi $label. $name a prédit la même chose.';
  }

  @override
  String guessMeA11yDifferentSubject(String answer, String name, String guess) {
    return 'Vous avez choisi $answer. $name a prédit $guess.';
  }

  @override
  String a11yStageEntry(String round, String level) {
    return '$round. $level.';
  }

  @override
  String get twinninMutualOutcome => 'C\'est Twinnin pour vous deux!';

  @override
  String get buzzedOffDisclosedOutcome => 'Vous avez été buzzé!';

  @override
  String get locationTitle =>
      'Votre prochaine étincelle est peut-être plus près que vous ne le pensez.';

  @override
  String get locationWhy =>
      'Les belles rencontres n\'ont pas à être à des kilomètres. Laissez Twinnin vous montrer des gens de votre coin que vous pourriez vraiment rencontrer, et découvrez au fil d\'une partie s\'il y a de la chimie.';

  @override
  String get locationPrecision =>
      'Nous ne gardons qu\'une zone approximative de quelques kilomètres, jamais votre position exacte ni vos déplacements. Les autres membres ne voient jamais où vous êtes, seulement une distance approximative.';

  @override
  String get locationPrivacyHeading => 'Votre vie privée passe en premier.';

  @override
  String get locationShare => 'Trouver mon étincelle';

  @override
  String get locationSkip => 'Plus tard';

  @override
  String get locationDone => 'C\'est noté — nous savons où chercher, en gros.';

  @override
  String get locationDeclined =>
      'Aucun problème. Tant que ce n\'est pas activé, nous ne pouvons pas vous montrer de gens selon la distance, et ils ne peuvent pas vous voir — vous pouvez changer d\'avis à tout moment dans vos réglages.';

  @override
  String get locationUnavailable =>
      'Votre appareil ne nous a pas encore donné de position. Vous pouvez continuer, nous réessaierons plus tard.';

  @override
  String get discoverBeyondPreference =>
      'Plus loin que votre distance habituelle';

  @override
  String get accountEmailFieldLabel => 'Adresse courriel';

  @override
  String get accountPhoneFieldLabel => 'Numéro de téléphone';

  @override
  String get dobFieldDay => 'Jour';

  @override
  String get dobFieldMonth => 'Mois';

  @override
  String get dobFieldYear => 'Année';

  @override
  String get connectionSafetyTitle => 'Sécurité';

  @override
  String connectionBlockTitle(String name) {
    return 'Bloquer $name';
  }

  @override
  String get connectionBlockDetail =>
      'Vous ne vous verrez plus. Votre conversation prend fin.';

  @override
  String connectionReportTitle(String name) {
    return 'Signaler $name';
  }

  @override
  String get connectionReportDetail =>
      'Dites-nous ce qui s\'est passé. Vous pouvez aussi bloquer cette personne.';

  @override
  String connectionContext(String game) {
    return 'Depuis $game';
  }

  @override
  String get connectionContextPlain => 'Vous êtes liés';

  @override
  String blockConfirmHeadline(String name) {
    return 'Bloquer $name?';
  }

  @override
  String get blockConfirmBody =>
      'Vous ne vous verrez plus et cette conversation prend fin. Cette personne n\'en est pas informée.';

  @override
  String get blockConfirmAction => 'Bloquer';

  @override
  String get blockConfirmCancel => 'Annuler';

  @override
  String get blockDone => 'Bloqué.';

  @override
  String reportTitle(String name) {
    return 'Signaler $name';
  }

  @override
  String get reportIntro =>
      'Choisissez ce qui s\'est passé. Une note aide, mais elle est facultative.';

  @override
  String get reportReasonHarassment => 'Harcèlement ou abus';

  @override
  String get reportReasonInappropriate => 'Photos ou messages inappropriés';

  @override
  String get reportReasonFake => 'Faux profil ou usurpation d\'identité';

  @override
  String get reportReasonUnderage =>
      'Cette personne a peut-être moins de 18 ans';

  @override
  String get reportReasonSpam => 'Pourriel ou arnaque';

  @override
  String get reportReasonOffPlatform => 'Pression pour aller ailleurs';

  @override
  String get reportReasonSafety => 'Quelque chose m\'a inquiété';

  @override
  String get reportReasonOther => 'Autre chose';

  @override
  String get reportNarrativeLabel => 'Ce qui s\'est passé';

  @override
  String get reportNarrativeHelp =>
      'Facultatif. Seule notre équipe de sécurité le lit.';

  @override
  String get reportAlsoBlock => 'Bloquer aussi cette personne';

  @override
  String get reportAlsoBlockDetail =>
      'Vous ne vous verrez plus dès maintenant.';

  @override
  String get reportSubmit => 'Envoyer le signalement';

  @override
  String get reportDone => 'Merci. Nous allons examiner la situation.';

  @override
  String get connectionsErrorHeadline => 'Impossible de charger cette liste';

  @override
  String get connectionsErrorBody =>
      'Un problème est survenu de notre côté. Vos liens sont intacts.';

  @override
  String get connectionsErrorRetry => 'Réessayer';

  @override
  String get chatTitle => 'Messages';

  @override
  String chatContextGame(String game, String level) {
    return '$game · $level';
  }

  @override
  String chatOpeningLine(String game) {
    return 'Vous vous êtes liés après $game';
  }

  @override
  String get chatOpeningLinePlain => 'Vous vous êtes liés';

  @override
  String get chatEmpty => 'Aucun message pour l\'instant.';

  @override
  String get chatComposerLabel => 'Écrire un message';

  @override
  String get chatSend => 'Envoyer';

  @override
  String get chatPlayAgain => 'Rejouer';

  @override
  String get chatEarlier => 'Messages précédents';

  @override
  String get chatLoadingEarlier => 'Chargement…';

  @override
  String chatMessageFromYou(String body) {
    return 'Vous avez dit : $body';
  }

  @override
  String chatMessageFrom(String name, String body) {
    return '$name a dit : $body';
  }

  @override
  String get chatSending => 'Envoi…';

  @override
  String get chatNotSent => 'Non envoyé';

  @override
  String get chatRetrySend => 'Réessayer';

  @override
  String get chatDiscardMessage => 'Supprimer';

  @override
  String get chatOfflineNotice =>
      'Vous êtes hors ligne. Ce message n\'est pas encore envoyé.';

  @override
  String get chatStaleNotice => 'Pas à jour. Nouvelle tentative…';

  @override
  String get chatClosedNotice => 'Cette conversation est fermée.';

  @override
  String get chatUnavailableNotice =>
      'Vous ne pouvez pas envoyer de messages ici pour le moment.';

  @override
  String get chatSenderIneligibleNotice =>
      'Terminez la configuration de votre compte pour envoyer des messages.';

  @override
  String get chatErrorHeadline => 'Impossible de charger cette conversation';

  @override
  String get chatErrorBody =>
      'Un problème est survenu de notre côté. Vos messages sont intacts.';

  @override
  String get chatErrorRetry => 'Réessayer';

  @override
  String keepTalkingHeadline(String name) {
    return 'Continuer à parler avec $name?';
  }

  @override
  String get keepTalkingPrivate =>
      'Votre réponse est privée. L\'autre personne n\'en est pas informée.';

  @override
  String get keepTalkingYes => 'Continuer à parler';

  @override
  String get keepTalkingNo => 'En rester là';

  @override
  String get keepTalkingDeciding => 'Un instant…';

  @override
  String get twinninMutualBody =>
      'Vous avez un lien. Votre conversation se trouve dans Liens.';

  @override
  String get twinninMutualAction => 'Ouvrir Liens';

  @override
  String get keepTalkingClosedHeadline => 'C\'est terminé';

  @override
  String get keepTalkingClosedBody =>
      'Pas de lien cette fois. Il y a d\'autres parties à jouer.';

  @override
  String get keepTalkingClosedAction => 'Retour à Jouer';

  @override
  String get connectionMessagesDetail =>
      'Votre conversation, et la partie qui l\'a créée.';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsIntro =>
      'Nous vous informerons des nouveaux messages et des nouveaux liens. Rien d\'autre.';

  @override
  String get notificationsPushTitle => 'Notifications poussées';

  @override
  String get notificationsPushOn => 'Activées';

  @override
  String get notificationsPushOff =>
      'Désactivées — rien ne sera envoyé à ce compte';

  @override
  String get notificationsQuietTitle => 'Heures de silence';

  @override
  String notificationsQuietWindow(String start, String end) {
    return 'De $start à $end';
  }

  @override
  String get notificationsQuietOvernight => 'Pendant la nuit';

  @override
  String get notificationsQuietSameDay => 'Même journée';

  @override
  String get notificationsQuietNone => 'Aucune heure de silence';

  @override
  String get notificationsQuietNoneDetail =>
      'Les notifications arrivent dès qu\'elles se produisent.';

  @override
  String notificationsZone(String zone) {
    return 'Lues selon $zone, signalé par cet appareil.';
  }

  @override
  String get notificationsZoneUnknown =>
      'Cet appareil n\'a pas encore signalé de fuseau horaire; les notifications arrivent immédiatement.';

  @override
  String get notificationsErrorHeadline => 'Impossible de charger vos réglages';

  @override
  String get notificationsErrorBody =>
      'Un problème est survenu de notre côté. Vos réglages n\'ont pas changé.';

  @override
  String get youNotificationsRow => 'Notifications';

  @override
  String get youNotificationsDetail => 'Messages, liens et heures de silence.';

  @override
  String get archiveTitle => 'Conversations terminées';

  @override
  String get archiveIntro =>
      'Vous pouvez encore les lire. Vous ne pouvez pas y envoyer de messages.';

  @override
  String get archiveEmpty => 'Rien ici.';

  @override
  String archiveRowDetail(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
    );
    return '$_temp0';
  }

  @override
  String get connectionVoiceCallRow => 'Appel vocal';

  @override
  String get connectionVoiceCallDetail => 'Parler, sans vidéo.';

  @override
  String get connectionVideoCallRow => 'Appel vidéo';

  @override
  String get connectionVideoCallDetail => 'Vous voir pendant que vous parlez.';

  @override
  String callIncomingVoice(String name) {
    return '$name vous appelle.';
  }

  @override
  String callIncomingVideo(String name) {
    return '$name vous appelle en vidéo.';
  }

  @override
  String get callAnswer => 'Répondre';

  @override
  String get callDecline => 'Refuser';

  @override
  String callCalling(String name) {
    return 'Appel à $name.';
  }

  @override
  String get callCallingUnknown => 'Appel en cours.';

  @override
  String get callConnecting => 'Connexion en cours.';

  @override
  String callWaitingForThem(String name) {
    return 'En attente de $name.';
  }

  @override
  String get callReconnecting => 'Reconnexion en cours.';

  @override
  String callCounterpartyAway(String name) {
    return '$name s\'est déconnecté. En attente.';
  }

  @override
  String get callEncrypted => 'Chiffré de bout en bout.';

  @override
  String get callMute => 'Couper le micro';

  @override
  String get callUnmute => 'Activer le micro';

  @override
  String get callCameraOn => 'Activer la caméra';

  @override
  String get callCameraOff => 'Désactiver la caméra';

  @override
  String get callSwitchCamera => 'Changer de caméra';

  @override
  String get callSpeaker => 'Haut-parleur';

  @override
  String get callEarpiece => 'Écouteur';

  @override
  String get callEnd => 'Terminer l\'appel';

  @override
  String get callEndedTitle => 'Appel terminé.';

  @override
  String get callEndedDeclined => 'Appel refusé.';

  @override
  String get callEndedMissed => 'Aucune réponse.';

  @override
  String get callEndedCancelled => 'Appel annulé.';

  @override
  String get callEndedUnavailable => 'Cet appel n\'est plus disponible.';

  @override
  String get callEndedDone => 'Terminé';

  @override
  String get callUnavailableTitle =>
      'Vous ne pouvez pas appeler pour l\'instant';

  @override
  String get callUnavailableBody => 'Cet appel n\'est pas disponible.';

  @override
  String get callNotConfiguredTitle => 'L\'appel n\'est pas encore configuré';

  @override
  String get callNotConfiguredBody =>
      'Aucun service d\'appel n\'est configuré dans cette version. Tout le reste fonctionne.';

  @override
  String get callUnreachableTitle => 'Connexion impossible';

  @override
  String get callUnreachableBody => 'Vérifiez votre connexion et réessayez.';

  @override
  String get callRetry => 'Réessayer';

  @override
  String get dateOptionsTitle => 'Planifier une sortie';

  @override
  String get dateEmptyTitle => 'Rien de proposé pour l\'instant';

  @override
  String get dateEmptyBody =>
      'Proposez un endroit et une heure. L\'autre peut ajouter ses idées, et vous votez tous les deux.';

  @override
  String get dateProposeFirst => 'Proposer un endroit';

  @override
  String get dateSuggestAnother => 'Proposer autre chose';

  @override
  String get dateCancelPlan => 'Annuler ce plan';

  @override
  String get dateCancelPlanDetail =>
      'L\'un ou l\'autre peut annuler. Aucune raison n\'est demandée.';

  @override
  String dateWhen(DateTime date, DateTime time) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMMEEEEd(
      localeName,
    );
    final String dateString = dateDateFormat.format(date);
    final intl.DateFormat timeDateFormat = intl.DateFormat.jm(localeName);
    final String timeString = timeDateFormat.format(time);

    return '$dateString, $timeString';
  }

  @override
  String get dateHoursUnknown => 'Heures non publiées';

  @override
  String get dateSampleVenue =>
      'Lieu de démonstration — vérifiez les détails avant de vous y rendre';

  @override
  String get dateVote => 'Voter pour celle-ci';

  @override
  String get dateUnvote => 'Retirer mon vote';

  @override
  String get dateVotedNeither => 'Aucun vote pour l\'instant';

  @override
  String get dateVotedMine => 'Vous avez voté';

  @override
  String get dateVotedTheirs => 'L\'autre personne a voté';

  @override
  String get dateVotedBoth => 'Vous avez voté tous les deux';

  @override
  String dateGateUnderAge(int age) {
    return 'Pour acheter ou consommer de l\'alcool ici, il faut avoir au moins $age ans. Cette option ne peut pas être confirmée.';
  }

  @override
  String get dateGateNoPolicy =>
      'Nous ne disposons pas des règles locales applicables à ce lieu. Cette option ne peut pas être confirmée.';

  @override
  String get dateGateUnavailable => 'Celle-ci ne peut pas être confirmée.';

  @override
  String get dateCrossBorderNotice =>
      'Ce lieu est dans un autre pays. Franchir la frontière exige des documents de voyage valides.';

  @override
  String get dateAcknowledgeTravel => 'J\'ai compris';

  @override
  String get dateAwaitingTheirNotice =>
      'L\'autre personne n\'a pas encore confirmé avoir lu l\'avis de voyage.';

  @override
  String get dateConfirmedTitle => 'C\'est confirmé';

  @override
  String get dateConfirmedBookingNotBooked =>
      'Aucune réservation — présentez-vous sur place';

  @override
  String get dateConfirmedBookingDetail => 'Twinnin n\'a rien réservé.';

  @override
  String get dateProposeTitle => 'Proposer une sortie';

  @override
  String get dateProposeVenue => 'Où';

  @override
  String get dateProposeType => 'Quel genre';

  @override
  String get dateProposeWhen => 'Quand';

  @override
  String get dateProposeNote => 'Ajouter une note (facultatif)';

  @override
  String get dateProposeSend => 'Proposer';

  @override
  String get dateTypeDinner => 'Souper';

  @override
  String get dateTypeCoffee => 'Café';

  @override
  String get dateTypeDrinks => 'Verres';

  @override
  String get dateTypeMovie => 'Cinéma';

  @override
  String get dateTypeActivity => 'Activité';

  @override
  String get dateTypeOutdoors => 'Plein air';

  @override
  String get dateTypeCustom => 'Autre chose';

  @override
  String get connectionPlanDateRow => 'Planifier une sortie';

  @override
  String get connectionPlanDateDetail =>
      'Proposez un endroit, votez, et confirmez ensemble.';

  @override
  String get dateAlcoholQuestion => 'Est-ce que cela implique de l\'alcool?';

  @override
  String get dateAlcoholDetail =>
      'Acheter ou consommer de l\'alcool sur place. La loi locale fixe un âge minimal pour cela, et il s\'applique à vous deux.';

  @override
  String get dateAlcoholYes => 'Oui, il y aura de l\'alcool';

  @override
  String get dateAlcoholNo => 'Pas d\'alcool';

  @override
  String get dateAlcoholRequired =>
      'Veuillez répondre à la question sur l\'alcool avant de proposer ceci.';

  @override
  String get dateAlcoholVenueOverride =>
      'Ce lieu sert de l\'alcool, donc l\'âge minimal local s\'applique.';

  @override
  String get dateVenueSearchTitle => 'Où aller?';

  @override
  String get dateVenueArea => 'Secteur';

  @override
  String get dateVenueAnyArea => 'N\'importe où';

  @override
  String get dateVenueEmpty => 'Rien ici pour l\'instant';

  @override
  String get dateVenueEmptyBody =>
      'Aucun lieu dans ce secteur pour ce type de sortie. Essayez un autre secteur ou un autre type.';

  @override
  String get dateVenueFailed => 'Impossible de charger les lieux';

  @override
  String get dateVenueFailedBody =>
      'La liste des lieux n\'est pas disponible pour le moment. Les options déjà proposées fonctionnent toujours.';

  @override
  String get dateVenueNoPhoto => 'Aucune photo';

  @override
  String dateVenuePrice(String band) {
    String _temp0 = intl.Intl.selectLogic(band, {
      '1': '\$',
      '2': '\$\$',
      '3': '\$\$\$',
      '4': '\$\$\$\$',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String dateVenuePriceIn(String band, String currency) {
    return '$band en $currency';
  }

  @override
  String get dateBookingNotBooked =>
      'Sans réservation — présentez-vous sur place';

  @override
  String get dateBookingNotBookedDetail =>
      'Twinnin n\'a rien réservé. Une sortie confirmée signifie que vous vous êtes entendus sur le plan.';

  @override
  String get dateBookingHandoffStarted =>
      'Vous avez ouvert la page de réservation du lieu';

  @override
  String get dateBookingHandoffDetail =>
      'Nous ne savons pas si une réservation a été faite. Vérifiez auprès du lieu.';

  @override
  String dateBookingReserved(String provider) {
    return 'Réservé avec $provider';
  }

  @override
  String get dateBookingUnavailable => 'Aucun partenaire de réservation ici';

  @override
  String get dateBookingUnavailableDetail =>
      'Le plan tient toujours. Vous pouvez contacter le lieu vous-même.';

  @override
  String get dateBookingFailed => 'La réservation n\'a pas abouti';

  @override
  String get dateBookingFailedDetail => 'Le plan tient toujours.';

  @override
  String get dateOpenVenueSite => 'Ouvrir le site du lieu';

  @override
  String get dateOpenBookingPage => 'Ouvrir la page de réservation';

  @override
  String get dateLinkUnavailable => 'Impossible d\'ouvrir ce lien';

  @override
  String dateLinkLeaving(String host) {
    return 'Ceci ouvre $host à l\'extérieur de Twinnin.';
  }

  @override
  String get dateVenueKind => 'Type d\'endroit';

  @override
  String dateVenueCategory(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'restaurant': 'Restaurants',
      'cafe': 'Cafés',
      'bar': 'Bars',
      'cinema': 'Cinémas',
      'activity': 'Activités',
      'outdoors': 'Plein air',
      'other': 'Endroits',
    });
    return '$_temp0';
  }

  @override
  String get dateVenueChooseFirst =>
      'Choisissez un secteur et un type d\'endroit';

  @override
  String get dateVenueChooseFirstBody =>
      'Twinnin cherche dans le secteur que vous choisissez. Il n\'utilise jamais l\'endroit où vous êtes.';

  @override
  String get dateVenueTimeout => 'La recherche de lieux prend trop de temps';

  @override
  String get dateVenueTimeoutBody =>
      'Réessayez dans un instant. Les options déjà proposées fonctionnent toujours.';

  @override
  String get dateVenueRetry => 'Réessayer';

  @override
  String get dateVenueDetailsLoading => 'Chargement des détails du lieu';

  @override
  String get dateVenueDetailsStale =>
      'Les détails de ce lieu ne sont plus disponibles';

  @override
  String get dateVenueDetailsStaleBody =>
      'L\'option tient toujours et vous pouvez encore voter pour elle.';

  @override
  String get dateVenueDetailsUnavailable =>
      'Impossible de charger les détails du lieu';

  @override
  String datePhotoBy(String author) {
    return 'Photo : $author';
  }

  @override
  String get datePhotoOnMaps => 'Voir cette photo dans Google Maps';

  @override
  String get dateOpenInMaps => 'Ouvrir dans Google Maps';

  @override
  String get dateVenueUnsupported =>
      'Ce lieu se trouve dans une région que Twinnin ne couvre pas encore';

  @override
  String get dateVenueResults => 'Endroits';

  @override
  String get dateVenueOutsideArea =>
      'Cet endroit est à l\'extérieur du secteur choisi. Choisissez-en un dans ce secteur.';

  @override
  String get dateAddToCalendar => 'Ajouter au calendrier';

  @override
  String get dateAddToCalendarDetail =>
      'Ouvre votre calendrier. Rien n\'est enregistré avant que vous l\'enregistriez.';

  @override
  String dateCalendarTitle(String venue) {
    return 'Rendez-vous à $venue';
  }

  @override
  String get dateCalendarTitlePlain => 'Rendez-vous';

  @override
  String get dateShareTrusted => 'Partager avec une personne de confiance';

  @override
  String get dateShareTrustedDetail =>
      'Vous choisissez quoi partager. Twinnin n\'envoie rien.';

  @override
  String get dateShareTitle => 'Quoi partager';

  @override
  String get dateShareWhen => 'Quand';

  @override
  String get dateShareVenue => 'Où';

  @override
  String get dateShareIntro => 'J\'ai un rendez-vous. Voici les détails :';

  @override
  String get dateShareNever => 'Jamais inclus : avec qui est le rendez-vous.';

  @override
  String get dateSharePreview => 'Cette personne verra';

  @override
  String get dateShareChooseOne => 'Choisissez au moins un détail.';

  @override
  String get dateShareSend => 'Partager';

  @override
  String get dateActionUnavailable =>
      'Impossible d\'ouvrir ceci sur cet appareil.';

  @override
  String get dateCheckinRow => 'Confirmation de sécurité';

  @override
  String get dateCheckinRowOff =>
      'Si vous ne confirmez pas avant l\'heure choisie, une personne de confiance est avertie.';

  @override
  String dateCheckinRowOn(String time) {
    return 'Confirmer avant $time';
  }

  @override
  String get dateCheckinExplain =>
      'Choisissez une heure. Twinnin vous le rappellera à ce moment. Si vous n\'avez pas confirmé à la fin du délai, la personne choisie reçoit un message indiquant que vous n\'avez pas encore confirmé. Twinnin ne communique jamais avec la police ni avec les services d\'urgence.';

  @override
  String get dateCheckinBy => 'Confirmer avant';

  @override
  String get dateCheckinEarlier => 'Plus tôt';

  @override
  String get dateCheckinLater => 'Plus tard';

  @override
  String get dateCheckinGrace => 'Délai avant de l\'avertir';

  @override
  String dateCheckinMinutes(int count) {
    return '$count min';
  }

  @override
  String get dateCheckinYourName =>
      'Votre nom, tel que cette personne vous connaît';

  @override
  String get dateCheckinTheirName => 'Son nom';

  @override
  String get dateCheckinHow => 'Comment la joindre';

  @override
  String get dateCheckinByText => 'Texto';

  @override
  String get dateCheckinByEmail => 'Courriel';

  @override
  String get dateCheckinPhone =>
      'Numéro de téléphone avec l\'indicatif, par exemple +15145550123';

  @override
  String get dateCheckinEmailAddress => 'Adresse courriel';

  @override
  String get dateCheckinLanguage => 'Sa langue';

  @override
  String get dateCheckinIncludeTime => 'Inclure l\'heure du rendez-vous';

  @override
  String get dateCheckinIncludeVenue => 'Inclure l\'endroit';

  @override
  String get dateCheckinNeverIncluded =>
      'On ne lui dit jamais avec qui est le rendez-vous.';

  @override
  String get dateCheckinStart => 'Activer la confirmation';

  @override
  String dateCheckinAlertAt(String time, String name) {
    return 'Si vous n\'avez pas confirmé avant $time, on avertit $name.';
  }

  @override
  String dateCheckinHeld(String time) {
    return 'Vos heures de silence retarderont le rappel jusqu\'à $time.';
  }

  @override
  String get dateCheckinPushOff =>
      'Les notifications sont désactivées : aucun rappel ne sera envoyé.';

  @override
  String get dateCheckinOk => 'Tout va bien';

  @override
  String get dateCheckinTurnOff => 'Désactiver la confirmation';

  @override
  String get dateCheckinAsk => 'Tout va bien?';

  @override
  String get dateCheckinAskBody =>
      'Vous avez demandé à Twinnin de confirmer après votre rendez-vous. Touchez Tout va bien pour nous le dire.';

  @override
  String dateCheckinNotified(String name) {
    return 'On a averti $name que vous n\'aviez pas confirmé.';
  }

  @override
  String get dateCheckinDone => 'Vous avez confirmé.';

  @override
  String get dateCheckinDoneTold => 'Nous lui dirons que vous avez confirmé.';

  @override
  String get dateCheckinOff => 'La confirmation est désactivée.';

  @override
  String get dateCheckinRefusedWindow =>
      'Choisissez une heure pendant ou après le rendez-vous, dans les 24 heures.';

  @override
  String get dateCheckinRefusedPast =>
      'Choisissez une heure qui n\'est pas passée.';

  @override
  String get dateCheckinRefusedLimit =>
      'Vous avez atteint le nombre maximal de confirmations aujourd\'hui.';

  @override
  String get dateCheckinRefusedContact =>
      'Vérifiez le numéro de téléphone ou l\'adresse courriel.';

  @override
  String get dateCheckinRefusedExists =>
      'Vous avez déjà une confirmation pour ce rendez-vous.';

  @override
  String get dateCheckinRefusedOther => 'Cela n\'a pas fonctionné. Réessayez.';

  @override
  String get dateFeedbackRow => 'Comment ça s\'est passé?';

  @override
  String get dateFeedbackDetail =>
      'Seulement pour vous. L\'autre personne ne voit jamais votre réponse.';

  @override
  String get dateFeedbackQuestion => 'Aimeriez-vous un autre rendez-vous?';

  @override
  String get dateFeedbackAgain => 'Oui';

  @override
  String get dateFeedbackNotAgain => 'Non';

  @override
  String get dateFeedbackUnsure => 'Je ne sais pas';

  @override
  String get dateFeedbackThanks =>
      'Merci. Personne d\'autre ne voit cette réponse.';

  @override
  String get dateFeedbackSafety =>
      'Quelque chose n\'allait pas? Vous pouvez signaler ou bloquer à partir de la connexion.';

  @override
  String get dateFeedbackToConnection => 'Aller à la connexion';

  @override
  String get dateCheckinNotNow => 'Pas maintenant';

  @override
  String get safetyResourcesTitle => 'Ressources de sécurité';

  @override
  String get safetyResourcesIntro =>
      'De l\'aide offerte là où vous êtes. Ces options ouvrent le composeur, les messages ou le navigateur de votre téléphone; Twinnin ne fait pas d\'appel à votre place.';

  @override
  String get safetyResourcesLoading => 'Chargement des ressources';

  @override
  String get safetyResourcesUnavailable =>
      'Impossible de charger les ressources. En cas d\'urgence, composez le numéro d\'urgence local.';

  @override
  String get safetyResourcesSaved =>
      'Enregistré sur ce téléphone. Les numéros peuvent changer; vérifiez une fois de retour en ligne.';

  @override
  String get safetyResourcesNone =>
      'Nous n\'avons pas encore de ressources pour cette région. En cas d\'urgence, composez le numéro d\'urgence local.';

  @override
  String safetyResourcesWhereDate(String region) {
    return 'Là où a lieu votre rendez-vous — $region';
  }

  @override
  String safetyResourcesWhereHome(String region) {
    return 'Là où vous habitez — $region';
  }

  @override
  String get safetyResourcesActionFailed =>
      'Rien sur ce téléphone n\'a pu ouvrir ce lien. Vous pouvez composer le numéro vous-même.';

  @override
  String get safetyResourcesNeverForYou =>
      'Twinnin ne communique jamais avec la police ni avec les services d\'urgence à votre place.';

  @override
  String safetyResourceType(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'emergency': 'Urgence',
      'crisis': 'Soutien en situation de crise',
      'sexualViolence': 'Soutien en cas de violence sexuelle',
      'support': 'Soutien',
      'policeNonEmergency': 'Police, non urgent',
      'other': 'Soutien',
    });
    return '$_temp0';
  }

  @override
  String safetyResourceCall(String number) {
    return 'Appeler le $number';
  }

  @override
  String safetyResourceText(String number) {
    return 'Texto au $number';
  }

  @override
  String safetyResourceWeb(String host) {
    return 'Site Web : $host';
  }

  @override
  String get connectionSafetyResources => 'Ressources de sécurité';

  @override
  String get connectionSafetyResourcesDetail =>
      'Lignes de crise et numéros d\'urgence là où vous êtes.';

  @override
  String get dateSafetyResources => 'Ressources de sécurité';

  @override
  String get dateSafetyResourcesDetail =>
      'De l\'aide là où vous habitez et là où a lieu le rendez-vous.';

  @override
  String get dateCheckinConsentNote =>
      'La première fois que vous nommez une personne, Twinnin lui demande son accord. Tant qu\'elle n\'a pas accepté, on ne lui dira rien.';

  @override
  String dateCheckinContactPending(String name) {
    return '$name n\'a pas encore accepté. D\'ici là, on ne lui dira rien.';
  }

  @override
  String get dateCheckinContactNo =>
      'Votre personne de confiance n\'a pas accepté, alors personne ne sera averti. Votre propre rappel arrivera quand même.';

  @override
  String get dateCheckinRefusedContactLimit =>
      'Vous avez demandé l\'accord du nombre maximal de nouvelles personnes pour aujourd\'hui.';

  @override
  String get youHelpRow => 'Aide et soutien';

  @override
  String get youHelpDetail =>
      'Posez-nous une question sur votre compte, vos données ou un problème';

  @override
  String get helpTitle => 'Aide et soutien';

  @override
  String get helpIntro =>
      'Une personne chez Twinnin lit chaque demande et vous répond ici.';

  @override
  String get helpNotEmergency =>
      'Le soutien n\'est pas un service d\'urgence. Si vous êtes en danger maintenant, communiquez avec les services d\'urgence.';

  @override
  String get helpResourcesRow => 'Ressources d\'urgence et de soutien';

  @override
  String get helpNewRequest => 'Nouvelle demande';

  @override
  String get helpYourRequests => 'Vos demandes';

  @override
  String get helpNone => 'Vous ne nous avez encore rien demandé.';

  @override
  String get helpLoading => 'Chargement de vos demandes';

  @override
  String get helpUnavailable =>
      'Impossible de charger vos demandes. Réessayez dans un instant.';

  @override
  String get helpCategoryAccountAccess => 'Me connecter ou utiliser mon compte';

  @override
  String get helpCategoryDataRights => 'Mes données et ma vie privée';

  @override
  String get helpCategoryTechnical => 'Quelque chose ne fonctionne pas';

  @override
  String get helpCategorySafety => 'Ma sécurité';

  @override
  String get helpCategoryOther => 'Autre chose';

  @override
  String get helpStatusInProgress => 'On s\'en occupe';

  @override
  String get helpStatusNeedsReply => 'En attente de votre réponse';

  @override
  String get helpStatusResolved => 'Résolue';

  @override
  String helpRowDetail(String status, DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$status · $dateString';
  }

  @override
  String get helpComposeTitle => 'Sur quoi avez-vous besoin d\'aide?';

  @override
  String get helpComposeBodyLabel => 'Dites-nous ce qui se passe';

  @override
  String get helpComposeBodyHelp =>
      'N\'indiquez jamais de mot de passe ni de numéro de carte. Nous vous répondrons ici.';

  @override
  String get helpComposeSafety =>
      'Si quelqu\'un vous menace ou si vous ne vous sentez pas en sécurité maintenant, communiquez d\'abord avec les services d\'urgence. Vous pouvez aussi signaler et bloquer cette personne à partir de son profil.';

  @override
  String get helpSend => 'Envoyer';

  @override
  String get helpSendFailed =>
      'L\'envoi n\'a pas fonctionné. Réessayez dans un instant.';

  @override
  String get helpTooManyOpen =>
      'Vous avez déjà plusieurs demandes ouvertes. Ajoutez plutôt à l\'une d\'elles.';

  @override
  String get helpTooManyToday =>
      'Vous avez envoyé plusieurs demandes aujourd\'hui. Ajoutez à une demande ouverte ou réessayez demain.';

  @override
  String get helpThreadYou => 'Vous';

  @override
  String get helpThreadSupport => 'Soutien Twinnin';

  @override
  String helpMessageAt(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString';
  }

  @override
  String get helpReplyLabel => 'Votre réponse';

  @override
  String get helpReplySend => 'Envoyer la réponse';

  @override
  String get helpResolvedNote =>
      'Cette demande est résolue. Répondre la rouvre.';

  @override
  String get restrictionHeadline => 'Votre compte est restreint';

  @override
  String restrictionScopeUntil(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Jusqu\'au $dateString, vous ne pouvez pas apparaître dans la découverte ni l\'utiliser, jouer, envoyer des messages, faire des appels, planifier des rendez-vous ou modifier votre profil.';
  }

  @override
  String get restrictionScopePermanent =>
      'Vous ne pouvez pas apparaître dans la découverte ni l\'utiliser, jouer, envoyer des messages, faire des appels, planifier des rendez-vous ou modifier votre profil. Cette restriction ne prend pas fin à une date fixe.';

  @override
  String restrictionReason(String category) {
    return 'Motif : $category.';
  }

  @override
  String get restrictionStillAvailable =>
      'Vous pouvez toujours consulter vos conversations, bloquer ou signaler une personne, utiliser les ressources de sécurité, communiquer avec l\'aide et le soutien et demander l\'accès à vos données, leur exportation ou leur suppression.';

  @override
  String get restrictionCategoryHarassment => 'harcèlement';

  @override
  String get restrictionCategoryInappropriate => 'contenu inapproprié';

  @override
  String get restrictionCategoryFake => 'faux profil ou usurpation d\'identité';

  @override
  String get restrictionCategorySpam => 'pourriel ou arnaque';

  @override
  String get restrictionCategorySafety => 'la sécurité d\'autrui';

  @override
  String get restrictionCategoryAge => 'notre exigence d\'âge';

  @override
  String get restrictionCategoryOther => 'un manquement à nos règles';

  @override
  String get restrictionAppeal => 'Faire appel';

  @override
  String get restrictionContinue => 'Continuer (lecture seule)';

  @override
  String get restrictionAppealOpen =>
      'Votre appel est examiné par une personne qui n\'a pas participé à cette décision. Nous vous répondrons dans Aide et soutien.';

  @override
  String get restrictionAppealDecided =>
      'Une décision a été rendue sur votre appel. Pour toute question, communiquez avec Aide et soutien.';

  @override
  String get restrictionAppealTitle => 'Faire appel de cette restriction';

  @override
  String get restrictionAppealHelp =>
      'Expliquez-nous pourquoi cette décision vous semble erronée. Un responsable de la sécurité qui n\'y a pas participé l\'examinera, et nous vous répondrons dans Aide et soutien.';

  @override
  String get restrictionAppealSend => 'Envoyer l\'appel';

  @override
  String get youRestrictedRow => 'Compte restreint';

  @override
  String get youRestrictedDetail =>
      'Ce que cela signifie, et comment faire appel';

  @override
  String get chatSenderRestrictedNotice =>
      'Votre compte est restreint : vous ne pouvez pas envoyer de messages pour l\'instant. Vous pouvez encore lire cette conversation.';

  @override
  String get reportReceivedBody =>
      'Nous avons reçu votre signalement. Pour protéger toutes les personnes concernées, nous ne communiquons pas la suite.';

  @override
  String get reportReceivedClose => 'Terminé';

  @override
  String get chatSendThrottled =>
      'Envoi trop rapide. Attendez un instant, puis réessayez.';

  @override
  String get pushOfferHeadline => 'Sachez quand on vous répond';

  @override
  String get pushOfferBody =>
      'Activez les notifications pour savoir quand un match vous écrit, vous invite à jouer ou vous appelle. Vous pouvez changer ce choix à tout moment dans Vous, sous Notifications.';

  @override
  String get pushOfferAllow => 'Activer les notifications';

  @override
  String get pushOfferNotNow => 'Pas maintenant';

  @override
  String get playInvitationCaption => 'INVITATION';

  @override
  String playInvitationReceived(String name) {
    return '$name vous invite à jouer';
  }

  @override
  String playInvitationAccept(String game) {
    return '$game — accepter';
  }

  @override
  String playInvitationSent(String name) {
    return 'Invitation envoyée à $name';
  }

  @override
  String playInvitationSentDetail(String game) {
    return '$game — en attente de l\'autre personne';
  }

  @override
  String get playTitle => 'Des jeux pensés pour deux';

  @override
  String get playIntro =>
      'Un jeu se joue à deux. Invitez une personne avec qui vous avez fait un match, puis jouez quand elle vous rejoint.';

  @override
  String get playLoadingMatches => 'Chargement de vos matchs…';

  @override
  String get playNoMatches =>
      'Personne avec qui jouer pour l\'instant. Vos matchs apparaîtront ici.';

  @override
  String get playYourMatches => 'VOS MATCHS';

  @override
  String get playInviting => 'Invitation en cours…';

  @override
  String get playInvite => 'Inviter à jouer';

  @override
  String get playStarting => 'Démarrage…';

  @override
  String get playInProgress => 'EN COURS';

  @override
  String playSessionWith(String game, String name) {
    return '$game avec $name';
  }

  @override
  String get playBothReady => 'Tout le monde est prêt — continuer';

  @override
  String get playTapWhenReady => 'Touchez quand vous voulez commencer';

  @override
  String get playLoadFailed => 'Le chargement n\'a pas fonctionné.';

  @override
  String get playRetry => 'Réessayer';

  @override
  String playWaitingReady(String name) {
    return 'En attente que $name soit disponible pour jouer';
  }

  @override
  String get playNoMoreCards => 'Plus de cartes pour vous deux pour l\'instant';

  @override
  String get playOffline => 'Vous êtes hors ligne.';

  @override
  String get playSignInAgain => 'Reconnectez-vous pour jouer.';

  @override
  String get playCannotStart =>
      'Vous ne pouvez pas commencer une partie avec cette personne pour l\'instant.';

  @override
  String get playNotAvailable => 'Ce n\'est pas disponible.';

  @override
  String get playDidNotWork => 'Ça n\'a pas fonctionné. Réessayez.';

  @override
  String get playAlreadyInProgress =>
      'Vous avez déjà une partie en cours avec cette personne.';

  @override
  String get playSessionNotPermitted => 'Cette partie ne peut pas continuer.';

  @override
  String get playAnswerLocked => 'Vous avez déjà déposé votre carte.';

  @override
  String get regionUnavailableHeadline =>
      'Non disponible dans votre région pour le moment';

  @override
  String get regionUnavailableBody =>
      'Twinnin n\'est pas offert dans votre région pour le moment : les nouveaux matchs, messages, jeux, appels et rendez-vous sont en pause. Vos conversations et votre historique sont conservés.';

  @override
  String get regionUnavailableStillAvailable =>
      'Vous pouvez toujours consulter vos conversations, bloquer ou signaler une personne, utiliser les ressources de sécurité, communiquer avec l\'aide et le soutien, faire appel d\'une décision et demander l\'accès à vos données, leur exportation ou leur suppression.';

  @override
  String get regionUnavailableHelp => 'Aide et soutien';

  @override
  String get regionUnavailableSafety => 'Ressources de sécurité';

  @override
  String get regionUnavailableContinue => 'Continuer';

  @override
  String get accountLoadFailed =>
      'Impossible de charger cette page. Vérifiez votre connexion et réessayez.';

  @override
  String get languageTitle => 'Langue';

  @override
  String get languageIntro =>
      'Cette langue est utilisée dans Twinnin, pour les questions des jeux et les notifications.';

  @override
  String get languageFailed => 'Impossible de changer la langue. Réessayez.';

  @override
  String get comfortTitle => 'Niveau de confort';

  @override
  String get comfortIntro =>
      'Choisissez le niveau le plus intense avec lequel vous êtes à l’aise. Chaque nouvelle partie commence au niveau Icebreaker, et vous ne passez à un niveau supérieur que si vous êtes tous les deux d’accord.';

  @override
  String get comfortIcebreaker => 'Icebreaker';

  @override
  String get comfortRomantic => 'Romantic';

  @override
  String get comfortFlirty => 'Flirty';

  @override
  String get comfortChemistry => 'Chemistry';

  @override
  String get comfortIcebreakerDetail =>
      'Seulement des questions légères et faciles';

  @override
  String get comfortRomanticDetail =>
      'Jusqu’aux questions sur les relations amoureuses et ce que vous recherchez';

  @override
  String get comfortFlirtyDetail =>
      'Jusqu’aux questions taquines et séductrices';

  @override
  String get comfortChemistryDetail =>
      'Jusqu’aux questions plus personnelles sur l’attirance';

  @override
  String get comfortFailed =>
      'Impossible de changer votre niveau de confort. Réessayez.';

  @override
  String get regionTitle => 'Votre région';

  @override
  String get regionBody =>
      'Votre région détermine les règles, les exigences d’âge et les ressources de sécurité qui s’appliquent à votre compte.';

  @override
  String get regionChangeRow => 'Vous avez déménagé?';

  @override
  String get regionChangeDetail =>
      'Demandez à l’équipe d’Aide et soutien de mettre à jour votre région';

  @override
  String get blockedTitle => 'Comptes bloqués';

  @override
  String get blockedIntro =>
      'Les personnes que vous avez bloquées ne peuvent pas vous voir, vous écrire, vous appeler ni jouer avec vous.';

  @override
  String get blockedEmpty => 'Vous n’avez bloqué personne.';

  @override
  String get blockedUnknownName => 'Une personne';

  @override
  String get blockedUnblockAction => 'Débloquer';

  @override
  String unblockConfirmHeadline(String name) {
    return 'Débloquer $name?';
  }

  @override
  String get unblockConfirmBody =>
      'Cette personne n’en sera pas informée. Votre match et vos conversations précédentes ne seront pas rétablis.';

  @override
  String get unblockConfirmAction => 'Débloquer';

  @override
  String get privacyTitle => 'Confidentialité et données personnelles';

  @override
  String get privacyIntro =>
      'Vous pouvez demander une copie de vos données ou la suppression de votre compte. Votre demande sera transmise à notre équipe par Aide et soutien, qui vous répondra dans cette section.';

  @override
  String get privacyExportRow => 'Demander une copie de vos données';

  @override
  String get privacyExportDetail =>
      'Nous confirmerons votre identité avant d’envoyer quoi que ce soit';

  @override
  String get privacyDeleteRow => 'Demander la suppression du compte';

  @override
  String get privacyDeleteDetail =>
      'Une fois la suppression effectuée, elle est irréversible';

  @override
  String get privacyExportDraft =>
      'J’aimerais recevoir une copie de mes données.';

  @override
  String get privacyDeleteDraft => 'J’aimerais que mon compte soit supprimé.';

  @override
  String get signOutHeadline => 'Se déconnecter?';

  @override
  String get signOutBody => 'Vous pouvez vous reconnecter en tout temps.';

  @override
  String get signOutAction => 'Se déconnecter';

  @override
  String unmatchRow(String name) {
    return 'Annuler le match avec $name';
  }

  @override
  String get unmatchRowDetail => 'Mettre fin à ce lien pour vous deux';

  @override
  String unmatchConfirmHeadline(String name) {
    return 'Annuler le match avec $name?';
  }

  @override
  String unmatchConfirmBody(String name) {
    return 'Votre conversation, vos projets de rendez-vous et vos appels avec $name prendront fin pour vous deux. Cette action est irréversible et $name ne saura pas pourquoi.';
  }

  @override
  String get unmatchConfirmAction => 'Annuler le match';

  @override
  String get youProfileSection => 'Votre profil';

  @override
  String get youEditProfileRow => 'Modifier le profil';

  @override
  String get youEditProfileDetail => 'Nom, genre et bio';

  @override
  String get youInterestsRow => 'Intérêts';

  @override
  String get youInterestsDetail => 'Ce qui vous passionne';

  @override
  String get youPhotosRow => 'Photos';

  @override
  String get youPhotosDetail => 'Ajouter ou retirer des photos';

  @override
  String get youPreferencesRow => 'Préférences de rencontre';

  @override
  String get youPreferencesDetail => 'Qui vous aimeriez rencontrer';

  @override
  String get youComfortRow => 'Niveau de confort';

  @override
  String get youComfortDetail => 'Jusqu’où les jeux peuvent aller';

  @override
  String get youSettingsSection => 'Paramètres';

  @override
  String get youLanguageRow => 'Langue';

  @override
  String get youRegionRow => 'Région';

  @override
  String get youRegionDetail => 'Où votre compte est établi';

  @override
  String get youSafetySection => 'Sécurité et confidentialité';

  @override
  String get youBlockedRow => 'Comptes bloqués';

  @override
  String get youBlockedDetail => 'Les personnes que vous avez bloquées';

  @override
  String get youSafetyResourcesRow => 'Ressources de sécurité';

  @override
  String get youSafetyResourcesDetail =>
      'Lignes de soutien disponibles dans votre région';

  @override
  String get youPrivacyRow => 'Confidentialité et données personnelles';

  @override
  String get youPrivacyDetail =>
      'Demander une copie des données ou la suppression du compte';

  @override
  String get youSignOutRow => 'Se déconnecter';

  @override
  String get youSignOutDetail => 'Mettre fin à la session sur cet appareil';

  @override
  String escalationQuestion(String level) {
    return 'Passer au niveau $level?';
  }

  @override
  String escalationExplainer(String level) {
    return 'Seulement si vous dites oui tous les deux. Sinon, vous continuerez à jouer au niveau $level, et personne ne saura qui a choisi quoi.';
  }

  @override
  String escalationYes(String level) {
    return 'Oui, passer au niveau $level';
  }

  @override
  String escalationStay(String level) {
    return 'Rester au niveau $level';
  }

  @override
  String get gameNowRow => 'Jouer maintenant';

  @override
  String get gameNowRowDetail =>
      'Jumelage avec une personne disponible pour jouer maintenant';

  @override
  String get gameNowTitle => 'Jouer maintenant';

  @override
  String get gameNowIntro =>
      'Choisissez un jeu. Nous vous jumellerons avec une personne disponible qui correspond à vos préférences. Vous pourrez tous les deux décider de jouer ou non.';

  @override
  String get gameNowChoose => 'Trouver quelqu’un avec qui jouer';

  @override
  String gameNowSearching(String game) {
    return 'Recherche d’une personne pour jouer à $game';
  }

  @override
  String get gameNowSearchingBody =>
      'Cela peut prendre quelques minutes, et parfois personne n’est libre. Vous pouvez arrêter en tout temps.';

  @override
  String get gameNowStop => 'Arrêter la recherche';

  @override
  String gameNowFound(String game, String name) {
    return 'Jouer à $game avec $name?';
  }

  @override
  String get gameNowFoundBody =>
      'Vous décidez tous les deux. Si l’un de vous choisit « Pas cette fois », personne ne saura qui a fait ce choix.';

  @override
  String get gameNowPlay => 'Jouer';

  @override
  String get gameNowNotThisTime => 'Pas cette fois';

  @override
  String get gameNowDecided => 'Merci, nous nous occupons du reste';

  @override
  String get gameNowDecidedBody =>
      'Si la partie a lieu, elle commence dans un instant. Sinon, vous pourrez réessayer.';

  @override
  String get gameNowStarted => 'Votre partie commence';

  @override
  String get gameNowClosed => 'Cette partie n’a pas commencé';

  @override
  String get gameNowClosedBody =>
      'Ça arrive. La raison ne sera communiquée à personne et cela ne vous pénalisera pas.';

  @override
  String get gameNowTryAgain => 'Réessayer';

  @override
  String get gameNowUnavailable =>
      'Personne n’est disponible pour jouer en ce moment';

  @override
  String get gameNowUnavailableBody =>
      'Les jeux à tour de rôle n’exigent pas que vous soyez en ligne en même temps. Invitez une personne avec qui vous avez un match et jouez à votre rythme.';

  @override
  String get gameNowInviteMatch =>
      'Inviter une personne avec qui vous avez un match';

  @override
  String get gameNowInviteMatchDetail =>
      'Jouer à tour de rôle, au rythme qui vous convient à tous les deux';

  @override
  String get gameNowCheckFailed =>
      'Vérification impossible pour le moment. Nous continuons d’essayer.';

  @override
  String get reactionSurprised => 'Je ne m’y attendais pas';

  @override
  String get reactionSeeYourPoint => 'Je vois ce que vous voulez dire';

  @override
  String get reactionKeepGoing => 'On continue';

  @override
  String get reactionWasFun => 'C’était amusant';

  @override
  String get reactionsCaption => 'Réagir';

  @override
  String reactionTheirs(String name, String reaction) {
    return '$name : $reaction';
  }

  @override
  String get reactionFailed => 'Votre réaction n’a pas été envoyée. Réessayez.';

  @override
  String get callGamePlay => 'Jouer à un jeu';

  @override
  String get callGameChoose => 'Choisissez un jeu pour jouer ensemble';

  @override
  String callGameInvited(String name, String game) {
    return '$name aimerait jouer à $game';
  }

  @override
  String get callGameAccept => 'Jouer';

  @override
  String get callGameDecline => 'Pas maintenant';

  @override
  String callGameSent(String game) {
    return 'Invitation envoyée : $game';
  }

  @override
  String callGameContinue(String game) {
    return 'Reprendre $game';
  }

  @override
  String get callGameBackToCall => 'Retour à l’appel';

  @override
  String callGameOnCall(String name) {
    return 'En appel avec $name';
  }

  @override
  String get callGameFailed => 'Ça n’a pas fonctionné. Réessayez.';

  @override
  String get callGameCancel => 'Annuler';

  @override
  String get youAccountSubtitle =>
      'L’état de vos vérifications et de votre compte.';

  @override
  String get youStatusLabel => 'État du compte';

  @override
  String get youStatusPartial => 'Partiellement vérifié';

  @override
  String get youStatusPartialNote =>
      'Vous pouvez utiliser Twinnin dès maintenant. D’autres options de vérification seront ajoutées plus tard.';

  @override
  String get youStatusSetup => 'Pas encore terminé';

  @override
  String get youStatusSetupNote =>
      'Terminez les étapes ci-dessous pour commencer à utiliser Twinnin.';

  @override
  String get youComingLater => 'À venir';

  @override
  String get youMoreInfo => 'En savoir plus';

  @override
  String get youAboutTitle => 'À propos de la vérification';

  @override
  String get youAboutBody =>
      'Pour l’instant, nous gardons les choses simples. Nous pourrions ajouter une vérification par photo ou de l’identité à l’avenir.';

  @override
  String get youProfileRowDetail =>
      'Nom, photos, intérêts, préférences et confort';

  @override
  String get youSettingsRowDetail => 'Notifications, langue et région';

  @override
  String get youSignInRow => 'Connexion';

  @override
  String get youSignInRowDetail =>
      'Comment vous vous connectez, et déconnexion';

  @override
  String get youSignInExplain =>
      'Vous vous connectez avec un code à usage unique envoyé par courriel ou par texto, ou avec Google. Twinnin n’a aucun mot de passe à modifier.';

  @override
  String get youPrivacyCardRow => 'Confidentialité';

  @override
  String get youPrivacyCardDetail => 'Comptes bloqués et vos données';

  @override
  String get youDataRow => 'Vos données';

  @override
  String get youHelpCardDetail =>
      'Obtenir de l’aide, des ressources de sécurité et nous joindre';

  @override
  String get welcomeAdultsBadge => '18+ seulement';

  @override
  String get welcomeTagline => 'Jouez. Connectez. Ressentez la chimie.';

  @override
  String get welcomeDescription =>
      'Rencontrez quelqu’un grâce aux jeux, aux conversations et à de vrais liens.';

  @override
  String get welcomeCreateAccount => 'Créer un compte';

  @override
  String welcomeLegal(String terms, String privacy) {
    return 'En continuant, vous acceptez nos $terms et reconnaissez notre $privacy.';
  }

  @override
  String get welcomeTerms => 'Conditions d’utilisation';

  @override
  String get welcomePrivacy => 'Politique de confidentialité';

  @override
  String get countryEyebrow => 'AVANT DE COMMENCER';

  @override
  String get countryTitle => 'Où habitez-vous?';

  @override
  String get countryWhy =>
      'Votre lieu de résidence nous permet d’appliquer les bonnes exigences d’âge, ressources de sécurité et règles locales.';

  @override
  String get countryContinue => 'Continuer';

  @override
  String get countryField => 'Pays';

  @override
  String get countrySelect => 'Choisir un pays';

  @override
  String get placeFieldCanada => 'Province ou territoire';

  @override
  String get placeFieldUs => 'État';

  @override
  String get placeFieldNone => 'Province / État';

  @override
  String get placeSelectCanada => 'Choisir une province ou un territoire';

  @override
  String get placeSelectUs => 'Choisir un État';

  @override
  String get placeNeedsCountry => 'Choisissez d’abord un pays';

  @override
  String get placeSearch => 'Rechercher';

  @override
  String get placeNoMatch => 'Aucun résultat';

  @override
  String get profileIdentityChoose => 'Choisissez une option';

  @override
  String get discoverViewProfile => 'Voir le profil';

  @override
  String discoverPhotoPosition(int position, int total) {
    return 'Photo $position sur $total';
  }

  @override
  String get discoverFilters => 'Filtres';

  @override
  String get discoverInterestsTitle => 'Centres d\'intérêt';

  @override
  String discoverInCommon(String label) {
    return '$label, en commun';
  }

  @override
  String discoverAboutTitle(String name) {
    return 'À propos de $name';
  }

  @override
  String discoverPlayTitle(String name) {
    return 'Apprenez à connaître $name par un jeu';
  }

  @override
  String get discoverPlayBody =>
      'Les jeux pour deux passent en premier. La conversation s\'ouvre seulement si vous choisissez tous les deux de continuer à parler.';

  @override
  String discoverPlayInvite(String name) {
    return 'Inviter $name à jouer';
  }

  @override
  String discoverLikeName(String name) {
    return 'Aimer $name';
  }

  @override
  String discoverStoryEnd(String name) {
    return 'C\'est tout pour le profil de $name.';
  }

  @override
  String get connectionsSectionConnected => 'LIENS';

  @override
  String get connectionsSectionMatches => 'MATCHS';

  @override
  String get safetyCentreTitle => 'Centre de sécurité';

  @override
  String get safetyCentreDetail =>
      'Lignes d’aide, blocage, signalement et aide';

  @override
  String get safetyCentreIntro =>
      'Tout ce qui se trouve ici est gratuit et reste accessible, quoi qu’il arrive avec votre compte.';

  @override
  String get safetyCentreGetHelp => 'Obtenir de l’aide maintenant';

  @override
  String get safetyCentrePeople => 'Personnes';

  @override
  String get safetyCentreAccount => 'Votre compte';

  @override
  String get safetyCentreReportTitle => 'Signaler ou bloquer quelqu’un';

  @override
  String get safetyCentreReportHow =>
      'Ouvrez la personne dans Liens et choisissez Sécurité, ou utilisez Sécurité pendant une partie.';

  @override
  String get accountApple => 'Continuer avec Apple';

  @override
  String get accountProviderNote =>
      'Se connecter avec Google ou Apple confirme votre adresse courriel. Cela ne confirme pas votre âge.';

  @override
  String get welcomeHeadlineLess => 'Moins de balayage.';

  @override
  String get welcomeHeadlineMore => 'Plus d’étincelles.';

  @override
  String get profileOnboardTitle => 'Faites bonne première impression';

  @override
  String get profileOnboardWhy =>
      'Quelques détails pour qu’on apprenne à vous connaître avant le match et le jeu à deux.';

  @override
  String get profileNamePrompt => 'Comment voulez-vous qu’on vous appelle?';

  @override
  String get profileNameEnter => 'Inscrivez votre nom';

  @override
  String get profileVibeLabel => 'Votre style en une ligne';

  @override
  String get profileVibePrompt =>
      'Une courte phrase qui montre votre personnalité. Facultatif.';

  @override
  String get profileVibeHint => 'Parlez-nous un peu de vous…';

  @override
  String get profileStarterWeekend => 'Ma fin de semaine parfaite ressemble à…';

  @override
  String get profileStarterInto => 'J’adore…';

  @override
  String get profileStarterFindMe => 'Vous me trouverez…';

  @override
  String get profileIdentityPrompt =>
      'Sert au jumelage et n’est pas affiché comme étiquette.';

  @override
  String get profileVisibilityShown =>
      'Votre nom, votre ligne et vos photos sont montrés aux personnes avec qui vous avez un match.';

  @override
  String get profilePreviewLabel => 'Votre aperçu';

  @override
  String get profileContinue => 'Continuer';

  @override
  String profileStepOf(int step, int total) {
    return 'Étape $step sur $total';
  }

  @override
  String interestsIntro(int min, int max) {
    return 'Choisissez-en quelques-uns ($min – $max) pour montrer ce qui vous plaît.';
  }

  @override
  String interestsSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intérêts choisis',
      one: '1 intérêt choisi',
      zero: 'Aucun intérêt choisi',
    );
    return '$_temp0';
  }

  @override
  String get youEditStoryCard => 'Modifier votre histoire';

  @override
  String get youEditStoryCardDetail =>
      'Photos, questions, à propos de vous et votre Secret Spark';

  @override
  String get youSafetyPrivacyCard => 'Sécurité et confidentialité';

  @override
  String get youSafetyPrivacyCardDetail =>
      'Vérification, comptes bloqués, sécurité et votre compte';

  @override
  String get youMembershipCard => 'Abonnement et minutes Connect';

  @override
  String get youMembershipCardDetail => 'Votre forfait et ce qu\'il comprend';

  @override
  String get editStoryTitle => 'Modifier votre histoire';

  @override
  String get editStoryDone => 'Terminé';

  @override
  String get editStoryTabEdit => 'Créer';

  @override
  String get editStoryTabPreview => 'Aperçu';

  @override
  String get editStoryPhotosTitle => 'Vos scènes';

  @override
  String get editStoryPhotosHint =>
      'Votre première photo est votre photo principale. Votre profil en a besoin de six.';

  @override
  String get editStoryQuestionsTitle => 'Vos moments';

  @override
  String get editStoryQuestionsHint =>
      'Répondez dans vos propres mots. Votre profil a besoin de trois réponses.';

  @override
  String get editStoryAddAnswer => 'Ajouter une réponse';

  @override
  String get editStoryEditAnswers =>
      'Modifier, réordonner ou retirer des réponses';

  @override
  String get editStoryAboutTitle => 'À propos de vous';

  @override
  String get editStoryGroupIdentity => 'Identité et préférences';

  @override
  String get editStoryGroupLifestyle => 'Mode de vie et parcours';

  @override
  String get editStoryGroupDetails => 'Renseignements personnels';

  @override
  String get editStoryRowName => 'Nom';

  @override
  String get editStoryRowAge => 'Âge';

  @override
  String get editStoryAgeValue => 'Selon votre date de naissance';

  @override
  String get editStoryRowBio => 'À propos de moi';

  @override
  String get editStoryRowGender => 'Genre';

  @override
  String get editStoryRowPreferences => 'Préférences de rencontre';

  @override
  String get editStoryRowComfort => 'Niveau de confort';

  @override
  String get editStoryRowInterests => 'Centres d\'intérêt';

  @override
  String get editStoryRowDistance => 'Distance approximative';

  @override
  String get editStoryNotSet => 'Non défini';

  @override
  String editStoryInterestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count choisis',
      one: '1 choisi',
      zero: 'Aucun choisi',
    );
    return '$_temp0';
  }

  @override
  String get editStoryShown => 'Visible dans votre histoire';

  @override
  String get editStoryPrivate => 'Privé — sert au jumelage';

  @override
  String get editStoryDistanceVisibility =>
      'Affichée sous forme d\'intervalle, jamais comme un lieu. Vous pouvez la masquer.';

  @override
  String editStoryPreviewWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count photos en attente de vérification ne sont pas affichées ici.',
      one: 'Une photo en attente de vérification n\'est pas affichée ici.',
    );
    return '$_temp0';
  }

  @override
  String get photoActionView => 'Voir la photo';

  @override
  String get photoUpdateTitle => 'Mettre à jour votre photo?';

  @override
  String get photoUpdateBody =>
      'Choisissez comment mettre à jour votre Chemistry Story.';

  @override
  String get photoUpdateCancel => 'Annuler';

  @override
  String get photoUpdateLastApproved =>
      'C\'est votre seule photo approuvée. Tant qu\'une autre ne l\'est pas, votre profil ne sera pas affiché dans Explorer.';

  @override
  String get safetyPrivacyTitle => 'Sécurité et confidentialité';

  @override
  String get safetyPrivacyVerification => 'Vérification';

  @override
  String get safetyPrivacySafety => 'Sécurité';

  @override
  String get safetyPrivacyAccount => 'Compte';

  @override
  String get membershipTitle => 'Abonnement et minutes Connect';

  @override
  String get membershipPlanLabel => 'Votre forfait';

  @override
  String get membershipFree => 'Gratuit';

  @override
  String get membershipActive => 'Abonnement actif';

  @override
  String get membershipLoadFailed =>
      'Nous n\'avons pas pu charger votre forfait. Réessayez plus tard.';

  @override
  String get membershipIncluded => 'Inclus pour tout le monde';

  @override
  String get membershipGames => 'Jeux de compatibilité';

  @override
  String get membershipChat =>
      'Clavardage après que vous ayez tous deux choisi de continuer';

  @override
  String get membershipCalls => 'Appels vocaux et vidéo avec vos connexions';

  @override
  String get membershipPremium => 'Premium';

  @override
  String get membershipPremiumNote =>
      'Un abonnement facultatif. Il n\'est pas encore offert.';

  @override
  String get membershipMinutes => 'Minutes Connect';

  @override
  String get membershipMinutesNote =>
      'Votre solde s\'affichera ici lorsqu\'elles seront offertes.';

  @override
  String get membershipNotYet => 'Pas encore offert';

  @override
  String requirementsPhotos(int count, int total) {
    return 'Photos : $count/$total';
  }

  @override
  String requirementsQuestions(int count, int total) {
    return 'Questions : $count/$total';
  }

  @override
  String get requirementsChecking => 'Vérification de votre profil…';

  @override
  String get requirementsComplete => 'Votre profil est complet.';

  @override
  String requirementsNeeded(int photos, int questions) {
    return 'Ajoutez $photos photos et répondez à $questions questions pour terminer votre profil.';
  }

  @override
  String requirementsWaiting(int photos) {
    return 'Vos photos comptent déjà. Vous apparaîtrez dans Explorer quand les $photos seront approuvées.';
  }

  @override
  String requirementsHidden(int photos, int questions) {
    return 'Votre profil est masqué dans Explorer tant qu\'il n\'a pas $photos photos approuvées et $questions réponses.';
  }

  @override
  String requirementsPhotosStep(int count) {
    return 'Ajoutez $count photos pour continuer. Vous pourrez les changer en tout temps.';
  }

  @override
  String photoUpdateRequired(int count) {
    return 'Votre profil a besoin de $count photos. Ajoutez-en une autre pour rester dans Explorer.';
  }

  @override
  String promptsRequired(int count) {
    return 'Votre profil a besoin de $count réponses. Choisissez-en une autre pour rester dans Explorer.';
  }

  @override
  String get finishProfileTitle => 'Terminez votre profil';

  @override
  String get finishProfileAction => 'Terminer votre histoire';

  @override
  String get welcomeSupporting =>
      'Rencontrez-vous par le jeu, découvrez votre complicité et connectez-vous quand le moment est venu.';

  @override
  String get authStartTitle => 'Commencez votre histoire.';

  @override
  String get authStartSubtitle =>
      'Choisissez une façon sécuritaire de continuer.';

  @override
  String get authPhonePrivate =>
      'Nous envoyons un code par texto pour la vérifier. Votre numéro n’est jamais montré aux autres membres.';

  @override
  String get authCodeTitle => 'Vérifiez votre téléphone.';

  @override
  String get authCodePrivate =>
      'Le code confirme seulement que ce numéro est le vôtre. Il n’est jamais partagé.';

  @override
  String get authDobTitle => 'Quelle est votre date de naissance?';

  @override
  String get storyOverviewTitle => 'Créez votre histoire.';

  @override
  String get storyOverviewBody =>
      'Les gens vous découvrent comme une histoire : vos photos, avec vos réponses entre elles. Trois parties, quelques minutes.';

  @override
  String get storyOverviewScenes => 'Vos scènes';

  @override
  String get storyOverviewScenesBody =>
      'Six photos. La première est votre scène d’ouverture.';

  @override
  String get storyOverviewMoments => 'Vos moments';

  @override
  String get storyOverviewMomentsBody =>
      'Trois réponses qui donnent envie de vous poser des questions.';

  @override
  String get storyOverviewPreview => 'Votre aperçu';

  @override
  String get storyOverviewPreviewBody =>
      'Voyez votre histoire exactement comme les autres la verront.';

  @override
  String get storyOverviewStart => 'Commencer';

  @override
  String get scenesTitle => 'Vos scènes';

  @override
  String get scenesIntro =>
      'Disposez les moments que les gens découvriront. Votre première photo est votre scène d’ouverture.';

  @override
  String get scenesAdd => 'Ajouter une scène';

  @override
  String get scenesContinue => 'Continuer';

  @override
  String get editStoryLookingTitle => 'Ce que vous recherchez';

  @override
  String get editStoryLookingSummary =>
      'Qui, à quelle distance et votre niveau de confort — privé';

  @override
  String get editStoryOrderTitle => 'Ordre de l’histoire';

  @override
  String get editStoryOrderSummary =>
      'Comment les gens vous découvrent, scène par scène';

  @override
  String get editStoryOrderBody =>
      'Votre scène d’ouverture vient en premier, puis votre première réponse, votre deuxième scène, vos deux autres réponses et le reste de vos scènes. Réordonnez vos scènes et vos réponses ci-dessus pour la changer.';

  @override
  String get coverOpenStory => 'Ouvrir l’histoire';

  @override
  String coverMoreInterests(int count) {
    return '+$count de plus';
  }

  @override
  String get sparkSheetTitle => 'Envoyer une étincelle?';

  @override
  String sparkSheetBody(String name) {
    return 'Une étincelle dit à $name que ceci a retenu votre attention. Elle n’ouvre pas de conversation — si vous vous envoyez tous les deux une étincelle, vous jouerez d’abord ensemble.';
  }

  @override
  String get sparkSheetSend => 'Envoyer l’étincelle';

  @override
  String get sparkSheetCancel => 'Annuler';

  @override
  String get matchSparkedTitle =>
      'Vous avez tous les deux envoyé une étincelle.';

  @override
  String get matchSparkedBody => 'Découvrez maintenant votre complicité.';

  @override
  String get matchFirstGame => 'Choisissez votre premier jeu';

  @override
  String get matchNotNow => 'Pas maintenant';

  @override
  String get matchYourPhoto => 'Votre photo';

  @override
  String matchTheirPhoto(String name) {
    return 'Photo de $name';
  }

  @override
  String get playSectionChoose => 'Choisir un jeu';

  @override
  String get duoYou => 'Vous';

  @override
  String get secretTeaserHeadline => 'Un peu plus, partagé par choix.';

  @override
  String get youPreviewStory => 'Aperçu de l’histoire';

  @override
  String get discoverPassProfile => 'Passer ce profil';

  @override
  String get storyInTheirWords => 'Dans ses mots';

  @override
  String get storyFlowBothSpark =>
      'Vous vous envoyez tous les deux une étincelle';

  @override
  String get storyFlowPlay => 'Vous jouez ensemble';

  @override
  String get storyFlowKeepTalking =>
      'Vous choisissez tous les deux de continuer';

  @override
  String get storyFlowChat => 'La conversation s’ouvre';

  @override
  String storySharedInterest(String interest) {
    return 'Vous aimez tous les deux : $interest';
  }

  @override
  String get detailsRelationship => 'Relation';

  @override
  String get detailsLifestyle => 'Mode de vie';

  @override
  String get detailsBackground => 'Parcours';

  @override
  String get detailGender => 'Identité de genre';

  @override
  String get detailPronouns => 'Pronoms';

  @override
  String get detailOrientation => 'Orientation';

  @override
  String get detailInterestedIn => 'Intéressé·e par';

  @override
  String get detailIntent => 'Je cherche';

  @override
  String get detailRelationshipStyle => 'Type de relation';

  @override
  String get detailChildren => 'Enfants';

  @override
  String get detailFamilyPlans => 'Désir d’enfants';

  @override
  String get detailSmoking => 'Tabac';

  @override
  String get detailDrinking => 'Alcool';

  @override
  String get detailCannabis => 'Cannabis';

  @override
  String get detailHeight => 'Taille';

  @override
  String get detailOccupation => 'Emploi / profession';

  @override
  String get detailEducation => 'Études';

  @override
  String get detailReligion => 'Religion / croyances';

  @override
  String get detailEthnicity => 'Origine ethnique / héritage';

  @override
  String get detailHometown => 'Ville d’origine';

  @override
  String get detailLanguages => 'Langues';

  @override
  String get detailAge => 'Âge';

  @override
  String get detailAgeHelper => 'Selon votre date de naissance';

  @override
  String get detailSelfDescribeHint => 'Décrivez avec vos propres mots';

  @override
  String get detailGenderTooSoon =>
      'Vous pouvez changer votre identité de genre une fois tous les 90 jours.';

  @override
  String get detailSaveFailed =>
      'L’enregistrement a échoué. Veuillez réessayer.';

  @override
  String get detailOccupationHint => 'Par exemple, enseignant·e';

  @override
  String get detailHometownHint =>
      'Une ville ou une région — jamais une adresse';

  @override
  String get detailSensitiveNote =>
      'Privé, sauf si vous choisissez de l’afficher.';

  @override
  String get glanceTitle => 'En bref';

  @override
  String get glanceTrans => 'Trans';

  @override
  String get requirementsIntent =>
      'Indiquez ce que vous cherchez pour apparaître dans Découvrir.';

  @override
  String detailHeightCm(int cm) {
    return '$cm cm';
  }

  @override
  String detailHeightFtIn(int feet, int inches) {
    return '$feet pi $inches po';
  }

  @override
  String glanceFieldValue(String field, String value) {
    return '$field : $value';
  }

  @override
  String optPronouns(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'he_him': 'Il/lui',
      'she_her': 'Elle',
      'they_them': 'Iel',
      'he_they': 'Il/iel',
      'she_they': 'Elle/iel',
      'self_describe': 'Me décrire',
      'prefer_not_to_show': 'Je préfère ne pas l’afficher',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optOrientation(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'straight': 'Hétérosexuel·le',
      'gay': 'Gai',
      'lesbian': 'Lesbienne',
      'bisexual': 'Bisexuel·le',
      'pansexual': 'Pansexuel·le',
      'asexual': 'Asexuel·le',
      'queer': 'Queer',
      'self_describe': 'Me décrire',
      'prefer_not_to_say': 'Je préfère ne pas le dire',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optIntent(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'long_term': 'Relation à long terme',
      'short_term': 'Fréquentations à court terme',
      'open_to_either': 'Ouvert·e aux deux',
      'friends_first': 'Amitié / connexion',
      'not_sure': 'Je me pose encore la question',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optRelationshipStyle(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'monogamous': 'Monogame',
      'non_monogamous': 'Non monogame',
      'open_relationship': 'Relation ouverte',
      'polyamorous': 'Polyamoureux·se',
      'exploring': 'En exploration',
      'prefer_not_to_say': 'Je préfère ne pas le dire',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optChildren(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'have': 'J’ai des enfants',
      'dont_have': 'Je n’ai pas d’enfants',
      'prefer_not_to_say': 'Je préfère ne pas le dire',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optFamilyPlans(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'want': 'Je veux des enfants',
      'dont_want': 'Je ne veux pas d’enfants',
      'open': 'Ouvert·e à l’idée',
      'unsure': 'Incertain·e',
      'prefer_not_to_say': 'Je préfère ne pas le dire',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optSmoking(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'never': 'Jamais',
      'occasionally': 'De temps en temps',
      'socially': 'En société',
      'regularly': 'Régulièrement',
      'trying_to_quit': 'J’essaie d’arrêter',
      'prefer_not_to_say': 'Je préfère ne pas le dire',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optDrinking(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'never': 'Jamais',
      'occasionally': 'De temps en temps',
      'socially': 'En société',
      'regularly': 'Régulièrement',
      'sober': 'Sobre',
      'prefer_not_to_say': 'Je préfère ne pas le dire',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optCannabis(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'never': 'Jamais',
      'occasionally': 'De temps en temps',
      'socially': 'En société',
      'regularly': 'Régulièrement',
      'prefer_not_to_say': 'Je préfère ne pas le dire',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optEducation(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'high_school': 'Secondaire',
      'college': 'Cégep / collège',
      'university': 'Université',
      'graduate': 'Études supérieures',
      'trade': 'Formation professionnelle',
      'other_education': 'Autre',
      'prefer_not_to_say': 'Je préfère ne pas le dire',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optReligion(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'agnostic': 'Agnostique',
      'atheist': 'Athée',
      'buddhist': 'Bouddhiste',
      'christian': 'Chrétien·ne',
      'hindu': 'Hindou·e',
      'jewish': 'Juif·ve',
      'muslim': 'Musulman·e',
      'sikh': 'Sikh',
      'spiritual': 'Spirituel·le',
      'self_describe': 'Me décrire',
      'prefer_not_to_say': 'Je préfère ne pas le dire',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optEthnicity(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'black': 'Noir·e',
      'east_asian': 'Asiatique de l’Est',
      'south_asian': 'Sud-asiatique',
      'southeast_asian': 'Asiatique du Sud-Est',
      'hispanic_latino': 'Hispanique / latino',
      'middle_eastern_north_african': 'Moyen-oriental·e / nord-africain·e',
      'indigenous': 'Autochtone',
      'pacific_islander': 'Insulaire du Pacifique',
      'white': 'Blanc·he',
      'self_describe': 'Me décrire',
      'prefer_not_to_say': 'Je préfère ne pas le dire',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optLanguage(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'en': 'Anglais',
      'fr': 'Français',
      'es': 'Espagnol',
      'hi': 'Hindi',
      'pa': 'Pendjabi',
      'zh': 'Mandarin',
      'yue': 'Cantonais',
      'ar': 'Arabe',
      'tl': 'Tagalog',
      'pt': 'Portugais',
      'it': 'Italien',
      'de': 'Allemand',
      'ur': 'Ourdou',
      'vi': 'Vietnamien',
      'ko': 'Coréen',
      'ja': 'Japonais',
      'ru': 'Russe',
      'fa': 'Persan',
      'ta': 'Tamoul',
      'gu': 'Goudjarati',
      'bn': 'Bengali',
      'pl': 'Polonais',
      'uk': 'Ukrainien',
      'el': 'Grec',
      'tr': 'Turc',
      'he': 'Hébreu',
      'asl': 'ASL',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optInterestedIn(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'women': 'Des femmes',
      'men': 'Des hommes',
      'unspecified': 'Des personnes non binaires',
      'everyone': 'Tout le monde',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get identityGenderqueer => 'Genderqueer';

  @override
  String get identityBigender => 'Bigenre';

  @override
  String get detailGenderMatchingNote =>
      'Toujours utilisé pour déterminer qui vous voyez, affiché ou non.';

  @override
  String get profileDetailsTitle => 'Détails du profil';

  @override
  String get profileDetailsOpen => 'Ouvrir les détails du profil';

  @override
  String get detailsEssentials => 'L’essentiel';

  @override
  String get privacyPrivate => 'Privé';

  @override
  String get detailVisibility => 'Visibilité';

  @override
  String get detailShowOnStory => 'Afficher dans mon histoire';

  @override
  String get detailKeepPrivate => 'Garder privé';

  @override
  String get completeProfileTitle => 'Complétez vos essentiels';

  @override
  String get completeProfileIntent => 'Indiquez ce que vous cherchez';

  @override
  String get detailSelfNeeded =>
      'Ajoutez quelques mots pour utiliser « Me décrire ». Rien n’a été modifié.';

  @override
  String get detailAgePublicNote =>
      'Affiché avec votre nom dans votre histoire.';

  @override
  String get detailPrivateAlways =>
      'Privé — jamais affiché dans votre histoire.';

  @override
  String profileEssentialsCount(int done, int total) {
    return 'Essentiels du profil $done/$total';
  }

  @override
  String get profileEssentialsComplete => 'Essentiels du profil complétés';

  @override
  String profileEssentialsMissing(String fields) {
    return 'À ajouter : $fields';
  }

  @override
  String get detailsAddMoreTitle => 'Ajoutez-en plus sur vous';

  @override
  String get detailsAddMoreBody =>
      'Ces détails facultatifs aident les gens à mieux vous connaître.';

  @override
  String get detailsIdentity => 'Identité (facultatif)';

  @override
  String get statusVisible => 'Visible';

  @override
  String get statusMatchingOnly => 'Jumelage seulement';

  @override
  String get statusRecommended => 'Recommandé';

  @override
  String get detailLocation => 'Emplacement approximatif';

  @override
  String get detailIntentPublicNote =>
      'Affiché dans votre histoire dès qu’il est indiqué, pour que les gens sachent ce que vous recherchez.';

  @override
  String get detailMoreAboutGender => 'Plus sur mon genre';

  @override
  String get detailShowTrans => 'Indiquer que je suis trans';

  @override
  String get detailShowTransHint =>
      'Facultatif et désactivé à moins que vous l’activiez. Jamais utilisé pour le jumelage, et jamais déduit d’autre chose.';

  @override
  String get detailSensitiveFirst =>
      'Facultatif, et privé à moins que vous choisissiez de l’afficher. Vous pouvez changer cela en tout temps.';

  @override
  String glanceSmoking(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'never': 'Non-fumeur',
      'occasionally': 'Fume à l’occasion',
      'socially': 'Fume en société',
      'regularly': 'Fumeur',
      'trying_to_quit': 'Essaie d’arrêter de fumer',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String glanceDrinking(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'never': 'Ne boit pas',
      'occasionally': 'Boit à l’occasion',
      'socially': 'Boit en société',
      'regularly': 'Boit régulièrement',
      'sober': 'Sobre',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String glanceCannabis(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'never': 'Pas de cannabis',
      'occasionally': 'Cannabis à l’occasion',
      'socially': 'Cannabis en société',
      'regularly': 'Cannabis régulièrement',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String glanceChildren(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'have': 'A des enfants',
      'dont_have': 'Pas d’enfants',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String glanceFamilyPlans(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'want': 'Veut des enfants',
      'dont_want': 'Ne veut pas d’enfants',
      'open': 'Ouvert à avoir des enfants',
      'unsure': 'Incertain pour les enfants',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get essentialsGateTitle =>
      'Complétez d’abord les essentiels de votre profil';

  @override
  String get essentialsGateBody =>
      'Vous pourrez envoyer une étincelle ou utiliser Jouer maintenant une fois les essentiels de votre profil complétés.';

  @override
  String get essentialsGateAction => 'Compléter mon profil';

  @override
  String get essentialsGateLater => 'Pas maintenant';

  @override
  String profileSparkHeading(String spark) {
    return 'Créez votre profil $spark';
  }

  @override
  String get profileSparkWord => 'Étincelle';

  @override
  String get profileSparkIntro =>
      'Quelques détails rapides pour aider les bonnes personnes à vous trouver.';

  @override
  String get profileGenderLabel => 'Votre genre';

  @override
  String get profileGenderSelect => 'Choisissez votre genre';

  @override
  String get profileSparkLineTitle => 'Votre phrase Étincelle';

  @override
  String get profileSparkLineSub => 'Une phrase qui montre votre style.';

  @override
  String get profileSparkAnswerHint => 'Complétez la phrase…';

  @override
  String get profileSparkOwnWords => 'Dans vos propres mots';

  @override
  String get profileSparkChipWeekend => 'Week-end parfait';

  @override
  String get profileSparkChipOwn => 'Vos mots';

  @override
  String get profileSparkPrevious => 'Amorce précédente';

  @override
  String get profileSparkNext => 'Amorce suivante';

  @override
  String get profileSparkPreview => 'Aperçu';

  @override
  String get profileSparkPreviewEmpty =>
      'Votre phrase Étincelle apparaîtra ici.';

  @override
  String get profileHubDatingPrefs => 'Préférences de rencontre';

  @override
  String get profileHubAccountSettings => 'Paramètres du compte';

  @override
  String get profileHubEditStory => 'Modifier l\'histoire';

  @override
  String get profileHubManage => 'Gérer votre profil';

  @override
  String get profileHubEditStoryDetail =>
      'Photos, ligne Étincelle et questions';

  @override
  String get profileHubDatingPrefsDetail => 'Qui vous voulez rencontrer';

  @override
  String get profileHubSafetyDetail =>
      'Gérez votre confidentialité et votre sécurité';

  @override
  String get profileHubAccountDetail =>
      'Renseignements personnels, notifications et compte';

  @override
  String get profileHubSparkInvite => 'Ajoutez votre ligne Étincelle';

  @override
  String get profileHubPhotoMissing => 'Ajouter une photo';

  @override
  String get datingPrefsIntroTitle => 'Trouvez votre genre de connexion';

  @override
  String get datingPrefsIntroBody => 'Choisissez qui vous aimeriez rencontrer.';

  @override
  String get datingPrefsWho => 'Qui vous recherchez';

  @override
  String get datingPrefsWhere => 'Lieu et distance';

  @override
  String get datingPrefsGames => 'Jeux';

  @override
  String get datingPrefsAgeRange => 'Tranche d\'âge';

  @override
  String datingPrefsAgeValue(int min, int max) {
    return '$min à $max';
  }

  @override
  String get datingPrefsDistance => 'Distance maximale';

  @override
  String get datingPrefsDistanceShown => 'Votre distance est affichée';

  @override
  String get datingPrefsDistanceHidden => 'Votre distance est masquée';

  @override
  String get datingPrefsUnread => 'Chargement impossible';

  @override
  String get accountSettingsProfile => 'Profil';

  @override
  String get accountSettingsApp => 'Application';

  @override
  String get accountSettingsPersonal => 'Renseignements personnels';

  @override
  String get accountSettingsPersonalDetail =>
      'Genre, taille, mode de vie et plus';

  @override
  String get verifyTitle => 'Vérification des photos';

  @override
  String get verifyRowDetail => 'Vérifiez vos photos avec une courte vidéo';

  @override
  String get verifyIntroTitle => 'Montrez que c\'est bien vous';

  @override
  String get verifyIntroBody =>
      'Enregistrez une courte vidéo guidée. Une personne de l\'équipe Twinnin la compare à vos photos approuvées. Si elle correspond, votre profil affiche Photos vérifiées.';

  @override
  String get verifyWhatTitle => 'Ce qu\'il advient de votre vidéo';

  @override
  String get verifyWhatBody =>
      'Elle sert à vérifier que vous êtes la personne sur vos photos, et un membre de l\'équipe Twinnin l\'examine. Votre photo et votre vidéo sont conservées avec votre compte jusqu\'à ce que vous retiriez votre consentement : le retrait les supprime.';

  @override
  String get verifyBiometricNote =>
      'Votre visage en vidéo est un renseignement personnel sensible. Nous ne l\'utilisons jamais à d\'autres fins, sauf si vous le choisissez ci-dessous.';

  @override
  String get verifyWithdrawNote =>
      'Vous pouvez retirer votre consentement en tout temps dans Sécurité et confidentialité. Le retrait enlève Photos vérifiées et supprime tout ce que nous conservons encore.';

  @override
  String get verifyConsentVideo => 'Utiliser ma vidéo pour vérifier ce compte';

  @override
  String get verifyConsentVideoNeeded => 'Nécessaire pour la vérification';

  @override
  String get verifyTrainingTitle =>
      'Aidez à améliorer la vérification (facultatif)';

  @override
  String get verifyConsentTraining =>
      'Permettre à Twinnin d\'utiliser ma capture approuvée pour améliorer ses modèles de vérification';

  @override
  String get verifyTrainingBody =>
      'Si vous acceptez, votre photo et votre vidéo sont marquées comme permises pour entraîner et tester les modèles de vérification de Twinnin, et conservées séparément et en sécurité à cette fin. Refuser ne change rien à votre vérification.';

  @override
  String get verifyTrainingRetention =>
      'Elle n\'est conservée que pendant la période fixée par notre politique de conservation approuvée, puis supprimée. Vous pouvez retirer votre consentement en tout temps : nous supprimons vos captures et cessons de les utiliser, mais un modèle déjà entraîné ne peut pas oublier ce qu\'il a appris.';

  @override
  String get verifyRewardNote =>
      'En guise de remerciement, contribuer une capture approuvée vous donne un mois de Premium gratuit. Il ne se renouvelle pas.';

  @override
  String get verifyIntroShort =>
      'Enregistrez une courte vidéo guidée pour confirmer que vous correspondez à vos photos de profil.';

  @override
  String get verifyRequired => 'Obligatoire';

  @override
  String get verifyHowItWorks => 'Comment fonctionne la vérification';

  @override
  String get verifyTrainingSection => 'Aidez à bâtir un Twinnin plus sûr';

  @override
  String get verifyConsentTrainingShort =>
      'Permettre que ma capture approuvée aide à améliorer la vérification de Twinnin';

  @override
  String get verifyTrainingOptional =>
      'Facultatif · Obtenez 1 mois de Premium après une contribution approuvée';

  @override
  String get verifyHowDataUsed => 'Comment mes données seront-elles utilisées?';

  @override
  String get verifyContinue => 'Continuer';

  @override
  String get verifyPendingTitle => 'Nous examinons votre vidéo';

  @override
  String get verifyPendingBody =>
      'Une personne la comparera bientôt à vos photos. Vous n\'avez pas besoin de rester sur cet écran.';

  @override
  String get verifyVerifiedTitle => 'Photos vérifiées';

  @override
  String get verifyVerifiedBody =>
      'Votre profil indique que vos photos sont bien de vous. Cela ne dit rien de votre âge ni de votre identité.';

  @override
  String get verifyRejectedTitle =>
      'Nous n\'avons pas pu vous vérifier cette fois';

  @override
  String get verifyReasonFaceNotVisible =>
      'Votre visage n\'était pas bien visible.';

  @override
  String get verifyReasonNotMatching =>
      'La vidéo ne correspondait pas à vos photos.';

  @override
  String get verifyReasonPromptsNotFollowed =>
      'Les consignes n\'ont pas été suivies.';

  @override
  String get verifyReasonPoorQuality => 'La vidéo était trop sombre ou floue.';

  @override
  String get verifyReasonOther => 'Autre chose n\'a pas fonctionné.';

  @override
  String get verifyTryAgain => 'Réessayer';

  @override
  String get verifyNotAvailableTitle => 'Pas encore offert';

  @override
  String get verifyNotAvailableBody =>
      'La vérification des photos n\'est pas encore offerte. Il ne manque rien à votre compte.';

  @override
  String get verifyWithdrawVideo => 'Retirer le consentement à la vérification';

  @override
  String get verifyWithdrawTraining =>
      'Cesser de contribuer à l\'entraînement des modèles';

  @override
  String get verifyWithdrawHeadline => 'Retirer votre consentement?';

  @override
  String get verifyWithdrawBody =>
      'Nous supprimerons immédiatement ce que nous conservons. Vous pourrez refaire la vérification plus tard.';

  @override
  String get verifyWithdrawAction => 'Retirer';

  @override
  String get verifyWithdrawn => 'Votre consentement est retiré.';

  @override
  String get verifyRewardRedeem => 'Réclamez votre mois de Premium gratuit';

  @override
  String verifyRewardRedeemed(String date) {
    return 'Premium est à vous jusqu\'au $date.';
  }

  @override
  String get verifyFailed => 'Un problème est survenu. Réessayez.';

  @override
  String get verifyNoPhoto =>
      'Ajoutez d\'abord une photo approuvée pour qu\'il y ait quelque chose à comparer.';

  @override
  String get verifyTooMany =>
      'Vous avez essayé plusieurs fois aujourd\'hui. Réessayez demain.';

  @override
  String get capIntroTitle => 'Une photo, puis une courte vidéo';

  @override
  String get capIntroBody =>
      'D\'abord, la caméra prend elle-même une photo claire de vous, puis une courte vidéo pendant que vous tournez la tête. Placez-vous face à une lumière bonne et uniforme et tenez votre téléphone à la hauteur des yeux.';

  @override
  String get capOpenCamera => 'Ouvrir la caméra';

  @override
  String get capFlip => 'Changer de caméra';

  @override
  String get capCameraFront => 'Caméra avant';

  @override
  String get capCameraBack => 'Caméra arrière';

  @override
  String get capChooseCamera => 'Caméra';

  @override
  String get capErrNoCamera =>
      'Aucune caméra n\'a été trouvée sur cet appareil.';

  @override
  String get capErrDenied =>
      'Twinnin a besoin de votre permission pour utiliser la caméra. Accordez-la, puis réessayez.';

  @override
  String get capErrBlocked =>
      'L\'accès à la caméra est désactivé pour Twinnin. Activez-le dans les réglages de votre appareil, puis réessayez.';

  @override
  String get capErrInUse =>
      'Une autre application utilise la caméra. Fermez-la, puis réessayez.';

  @override
  String get capErrFailed => 'La caméra n\'a pas pu démarrer. Réessayez.';

  @override
  String get capErrTooLarge =>
      'La vidéo était trop volumineuse. Réessayez plus rapidement.';

  @override
  String get capRetry => 'Réessayer';

  @override
  String get capSelfieTitle => 'Étape 1 de 2 : votre photo';

  @override
  String get capVideoTitle => 'Étape 2 de 2 : votre vidéo';

  @override
  String get capTooDark =>
      'Trop sombre : placez-vous face à une lumière plus vive et uniforme';

  @override
  String get capTooBright => 'Trop lumineux : évitez la lumière directe';

  @override
  String get capNoFace => 'Placez votre visage dans l\'ovale';

  @override
  String get capMultipleFaces => 'Vous seul devez être dans le cadre';

  @override
  String get capMoveCloser => 'Rapprochez-vous';

  @override
  String get capMoveBack => 'Reculez';

  @override
  String get capCentre => 'Centrez votre visage';

  @override
  String get capLookStraight => 'Regardez droit vers la caméra';

  @override
  String get capOpenEyes => 'Gardez les yeux ouverts';

  @override
  String get capHold => 'Ne bougez plus…';

  @override
  String get capSelfieTaken => 'Photo prise';

  @override
  String get capSelfieNext =>
      'Ensuite, une courte vidéo. Tournez la tête quand on vous le demande, puis revenez au centre.';

  @override
  String get capStartVideo => 'Commencer la vidéo';

  @override
  String get capTakePhoto => 'Prendre la photo';

  @override
  String get capCalibrating => 'Regardez droit devant et ne bougez plus';

  @override
  String get capTurnLeft => 'Tournez la tête vers la gauche';

  @override
  String get capTurnRight => 'Tournez la tête vers la droite';

  @override
  String get capTiltUp => 'Levez la tête';

  @override
  String get capTiltDown => 'Baissez la tête';

  @override
  String get capBackToCentre => 'Revenez au centre';

  @override
  String get capLost => 'Nous avons perdu votre visage : revenez dans l\'ovale';

  @override
  String capStepOf(int n, int total) {
    return '$n sur $total';
  }

  @override
  String get capManualHint =>
      'Le guidage automatique n\'est pas offert sur cet appareil. Faites chaque mouvement, puis touchez Terminé.';

  @override
  String get capManualDone => 'Terminé';

  @override
  String get capComplete => 'Capture terminée — vérification de votre vidéo';

  @override
  String get capCompleteBody =>
      'Une personne compare votre photo et votre vidéo à vos photos de profil. Terminer les mouvements ne vérifie pas votre compte à lui seul.';

  @override
  String get verifyKeptAllowed =>
      'Votre photo et votre vidéo sont conservées avec votre compte, et vous les permettez pour l\'entraînement de l\'IA.';

  @override
  String get verifyKeptNotAllowed =>
      'Votre photo et votre vidéo sont conservées avec votre compte. Elles ne servent pas à l\'entraînement de l\'IA.';

  @override
  String get verifyDevErase => 'Effacer ma photo et ma vidéo (test)';

  @override
  String get verifyDevEraseHeadline => 'Effacer votre vérification?';

  @override
  String get verifyDevEraseBody =>
      'Cela supprime votre photo et votre vidéo de vérification et réinitialise vos consentements pour que vous puissiez recommencer. Versions de test seulement.';

  @override
  String get verifyDevEraseAction => 'Effacer';

  @override
  String get verifyDevErased => 'Effacé. Vous pouvez refaire la vérification.';
}

/// The translations for French, as used in Canada (`fr_CA`).
class L10nFrCa extends L10nFr {
  L10nFrCa() : super('fr_CA');

  @override
  String get accountBody =>
      'Nous envoyons un code pour confirmer que nous pouvons vraiment vous joindre. C\'est distinct de votre âge — l\'un ne remplace pas l\'autre. Vos données de compte sont conservées au Canada.';
}
