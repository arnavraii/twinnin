// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Twinnin';

  @override
  String get workingMark => 'working mark';

  @override
  String get welcomeSignIn => 'I already have an account';

  @override
  String get dobHeadline => 'Let\'s confirm you\'re over 18';

  @override
  String get dobBody =>
      'Twinnin is for adults. We ask for your date of birth, and we check it — entering a date is not a formality.';

  @override
  String get dobLabel => 'Date of birth';

  @override
  String get dobHintDay => 'DD';

  @override
  String get dobHintMonth => 'MM';

  @override
  String get dobHintYear => 'YYYY';

  @override
  String get dobContinue => 'Continue';

  @override
  String get dobIncomplete => 'Enter a complete date to continue.';

  @override
  String get dobPrivacyClaim =>
      'Your profile stays private until you\'re eligible';

  @override
  String get dobPrivacyDetail =>
      'No one can see you, like you or message you before then.';

  @override
  String get dobKeptClaim =>
      'We keep your date of birth, not a scan of your face';

  @override
  String get dobKeptDetail =>
      'Standard sign-up asks for a date and a way to reach you. Nothing else.';

  @override
  String get dobCheckedClaim =>
      'We check it against what your device\'s app store already knows';

  @override
  String get dobCheckedDetail =>
      'Where that\'s available. It never leaves us, and it\'s never shown to anyone else.';

  @override
  String get accountHeadline => 'Where can we reach you?';

  @override
  String get accountBody =>
      'We send a code to confirm it\'s a real way to reach you. This is separate from your age — neither one stands in for the other.';

  @override
  String get accountEmailLabel => 'Email';

  @override
  String get accountPhoneLabel => 'Phone';

  @override
  String get accountSendCode => 'Send me a code';

  @override
  String get accountOrDivider => 'or';

  @override
  String get accountGoogle => 'Continue with Google';

  @override
  String get accountGoogleNote =>
      'Signing in with Google confirms your email address. It does not confirm your age.';

  @override
  String get accountCodeHeadline => 'Enter the code';

  @override
  String accountCodeSentTo(String contact) {
    return 'We sent a code to $contact.';
  }

  @override
  String get accountCodeLabel => 'Your code';

  @override
  String get accountCodeConfirm => 'Confirm';

  @override
  String get accountCodeResend => 'Send it again';

  @override
  String get accountCodeInvalid =>
      'That code didn\'t match. Check it and try again.';

  @override
  String get checkingHeadline => 'One moment';

  @override
  String get checkingBody => 'Setting up your account.';

  @override
  String get under18Headline => 'You need to be 18 to use Twinnin';

  @override
  String get under18Body =>
      'Thanks for your interest. We\'ll remove the details you entered.';

  @override
  String get under18Footnote =>
      'If you believe this is wrong, you can contact support.';

  @override
  String get additionalHeadline => 'We need one more step';

  @override
  String get additionalBody =>
      'Before you can carry on, we need to confirm a couple of things. It usually takes a few minutes.';

  @override
  String get additionalContinue => 'Show me what\'s needed';

  @override
  String get additionalLater => 'Not now';

  @override
  String get statusTitle => 'Your account';

  @override
  String get statusAgeEligible => 'Age eligibility';

  @override
  String get statusAgeEligibleYes => 'Confirmed';

  @override
  String get statusAgeEligiblePending => 'Not yet confirmed';

  @override
  String get statusAgeEligibleNote =>
      'This is what lets you see and be seen. It doesn\'t say who you are.';

  @override
  String get statusAccountVerified => 'Contact details';

  @override
  String get statusAccountVerifiedYes => 'Confirmed';

  @override
  String get statusAccountVerifiedNo => 'Not confirmed';

  @override
  String get statusAccountVerifiedNote => 'Only you can see this.';

  @override
  String get statusNotOffered => 'Not offered yet';

  @override
  String get statusPhotoVerified => 'Photo verification';

  @override
  String get statusIdentityVerified => 'Identity verification';

  @override
  String get statusCapabilityNote =>
      'We don\'t offer this yet. It isn\'t something you\'re missing.';

  @override
  String get tabDiscover => 'Discover';

  @override
  String get tabPlay => 'Play';

  @override
  String get tabConnections => 'Connections';

  @override
  String get tabYou => 'You';

  @override
  String get gateHeadline => 'Not quite yet';

  @override
  String get gateBody => 'Finish setting up and this opens up.';

  @override
  String get gateContinueSetup => 'Finish setting up';

  @override
  String get errorOfflineHeadline => 'You\'re offline';

  @override
  String get errorOfflineBody => 'Check your connection and try again.';

  @override
  String get errorUnavailableHeadline => 'That didn\'t go through';

  @override
  String get errorUnavailableBody =>
      'Something on our side. Try again in a moment.';

  @override
  String get errorRejectedHeadline => 'We couldn\'t do that';

  @override
  String get errorRejectedBody =>
      'Try again, or contact support if it keeps happening.';

  @override
  String get errorRetry => 'Try again';

  @override
  String get reducedMotionReveal => 'Both answers are shown at once.';

  @override
  String get back => 'Back';

  @override
  String get discoverPass => 'Pass';

  @override
  String get discoverLike => 'Like';

  @override
  String get discoverInvite => 'Invite to play';

  @override
  String get discoverEmptyHeadline => 'We are widening the search';

  @override
  String get discoverEmptyBody =>
      'Nobody within your usual distance just yet, so we are looking further out. We will keep going — check back soon.';

  @override
  String get discoverAdjustPreferences => 'Adjust preferences';

  @override
  String get distanceUnder5 => 'Nearby';

  @override
  String get distance5to10 => 'A short trip away';

  @override
  String get distance10to25 => 'Across town';

  @override
  String get distance25to50 => 'Further out';

  @override
  String get distanceOver50 => 'A long way away';

  @override
  String get distanceUnknown => '';

  @override
  String get matchHeadline => 'You matched';

  @override
  String matchBody(String name) {
    return '$name wants to play too.';
  }

  @override
  String get matchPlayNow => 'Play now';

  @override
  String get matchKeepLooking => 'Keep looking';

  @override
  String get matchCeilingNote => 'You\'ll start at Icebreaker.';

  @override
  String get connectionsTitle => 'Connections';

  @override
  String get connectionsEmptyHeadline => 'Nothing here yet';

  @override
  String get connectionsEmptyBody =>
      'Matches show up here. Play a game to turn one into a connection.';

  @override
  String get connectionsMatchedNotConnected => 'Play';

  @override
  String get connectionsPlayToUnlock => 'Play a game to start talking';

  @override
  String get prefsTitle => 'Who you\'d like to meet';

  @override
  String get prefsAgeRange => 'Age range';

  @override
  String get prefsDistance => 'Maximum distance';

  @override
  String prefsDistanceValue(int km) {
    return '$km km';
  }

  @override
  String get prefsHideDistance => 'Hide my distance';

  @override
  String get prefsHideDistanceNote =>
      'Others won\'t see how far away you are. You\'ll still appear in their results — this doesn\'t reduce who can find you.';

  @override
  String get prefsSave => 'Save';

  @override
  String get gameLeave => 'Leave';

  @override
  String get gameSafety => 'Safety';

  @override
  String gameRound(int n) {
    return 'Round $n';
  }

  @override
  String get gameStillThinking => 'Still thinking…';

  @override
  String gameWaitingFor(String name) {
    return 'Waiting for $name';
  }

  @override
  String get gameAnswerNotSent => 'That didn\'t go through.';

  @override
  String get gameAnswerTryAgain => 'Try again';

  @override
  String get gameAnswerStillYours => 'Your choice is still where you put it.';

  @override
  String get profileFlowLoading => 'One moment.';

  @override
  String get profileFlowReady => 'That is everything.';

  @override
  String get profileFlowFailed => 'That did not go through. Try again.';

  @override
  String get photosTitle => 'Your photos';

  @override
  String get photosWhy =>
      'Keep it you: no nudity and no one else\'s photos. Photos that break the rules are taken down.';

  @override
  String get photosEmpty => 'No photos yet.';

  @override
  String get photosAdd => 'Add a photo';

  @override
  String get photosRemove => 'Remove';

  @override
  String get photosDone => 'Done';

  @override
  String get photosStateWaiting => 'Waiting for review';

  @override
  String get photosStateApproved => 'Visible to others';

  @override
  String get photosStateRejected => 'Not accepted';

  @override
  String get photosStateRemoved => 'Removed';

  @override
  String photosWaitingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos are waiting for review.',
      one: 'One photo is waiting for review.',
    );
    return '$_temp0';
  }

  @override
  String get photosNoneApprovedYet =>
      'Until one is approved, your profile will not be shown to anyone.';

  @override
  String photosA11yItem(int position, String status) {
    return 'Photo $position. $status.';
  }

  @override
  String get photosOnlyYou =>
      'Only you can see this photo until it\'s approved.';

  @override
  String get photosReplace => 'Replace Photo';

  @override
  String get photosAdded => 'Photo added';

  @override
  String get myPhotosTitle => 'Your Scenes';

  @override
  String myPhotosCount(int count, int max) {
    return '$count of $max';
  }

  @override
  String get myPhotosMain => 'Opening scene';

  @override
  String get myPhotosChipPending => 'Pending review';

  @override
  String get myPhotosChipRejected => 'Not approved';

  @override
  String get myPhotosHint =>
      'Hold and drag to reorder. Your opening scene is the first one people see.';

  @override
  String get myPhotosMakeMain => 'Set as opening scene';

  @override
  String get myPhotosMoveEarlier => 'Move earlier';

  @override
  String get myPhotosMoveLater => 'Move later';

  @override
  String get myPhotosMainPendingNote =>
      'It becomes your main photo for others once it\'s approved. Until then, they see your first approved photo.';

  @override
  String get myPhotosOrderFailed =>
      'We couldn\'t save the new order. Your photos are shown as they are.';

  @override
  String myPhotosOpen(int position) {
    return 'Open photo $position';
  }

  @override
  String get youPromptsRow => 'Profile prompts';

  @override
  String get youPromptsDetail => 'Answer up to three questions';

  @override
  String get promptsTitle => 'Choose your moments.';

  @override
  String get promptsIntro =>
      'Pick up to three questions. Your answers appear on your profile.';

  @override
  String get promptsChoose => 'Choose a question';

  @override
  String get promptsAnswerHint => 'Your answer';

  @override
  String get promptsChange => 'Change question';

  @override
  String get promptsRemove => 'Remove';

  @override
  String get promptsSave => 'Add to my story';

  @override
  String get promptsSaved => 'Saved. Your answers are on your profile.';

  @override
  String get promptsSaveFailed =>
      'We couldn\'t save your prompts. Please try again.';

  @override
  String get storyChapterFirst => 'First Impression';

  @override
  String get storyChapterBeyond => 'Beyond the Photo';

  @override
  String get storyChapterConnect => 'Let\'s Connect';

  @override
  String get storyProgress => 'Story progress';

  @override
  String get sparkSend => 'Spark';

  @override
  String sparkSendTo(String name) {
    return 'Send $name a Spark';
  }

  @override
  String get sparkPass => 'Pass';

  @override
  String sparkInviteTitle(String name) {
    return 'Start with a game, $name';
  }

  @override
  String get sparkInviteBody =>
      'Send a Spark with an invitation to play. If you both spark, you play a game built for two — chat opens only if you both choose to keep talking.';

  @override
  String get sparkInviteAction => 'Spark and invite to play';

  @override
  String get secretTeaserTitle => 'Secret Spark';

  @override
  String secretTeaserBody(String name) {
    return '$name keeps one photo private. They can choose to share it with you after you\'re both talking.';
  }

  @override
  String get storyPreviewPending => 'Pending review — only you can see this';

  @override
  String get storyPreviewTitle => 'Preview';

  @override
  String get storyTitle => 'Your story';

  @override
  String get storyIntro =>
      'Your photos and answers alternate on your profile. We suggest 4 photos and 3 answers — nothing here is required.';

  @override
  String get storyOrderTitle => 'Story order';

  @override
  String storyPhotoSlot(int n) {
    return 'Photo $n';
  }

  @override
  String storyQuestionSlot(int n) {
    return 'Question $n';
  }

  @override
  String get storyEmptyPhotoSlot => 'No photo here yet';

  @override
  String get storyEmptyQuestionSlot => 'No answer here yet';

  @override
  String get storyEditPhotos => 'Edit photos';

  @override
  String get storyEditAnswers => 'Edit answers';

  @override
  String get storyPreview => 'Preview my story';

  @override
  String get storyEditRow => 'Edit story';

  @override
  String get storyEditRowDetail => 'Photos, answers and your Secret Spark';

  @override
  String get storyContinue => 'Continue';

  @override
  String get secretTitle => 'Secret Spark';

  @override
  String get secretIntro =>
      'One optional private photo — flirty, never explicit. Nobody sees it unless you share it with a connection after you\'re both talking. You can stop sharing any time.';

  @override
  String get secretRules =>
      'The usual photo rules apply: no nudity or sexual content. A photo that breaks them is taken down.';

  @override
  String get secretAdd => 'Add a Secret Spark';

  @override
  String get secretReplace => 'Replace';

  @override
  String get secretRemove => 'Remove';

  @override
  String get secretStatePending => 'Waiting for review';

  @override
  String get secretStateApproved => 'Approved — ready to share';

  @override
  String get secretStateRejected => 'Not approved. Replace or remove it.';

  @override
  String get secretSharedWith => 'Shared with';

  @override
  String get secretNotShared => 'Not shared with anyone.';

  @override
  String get secretStopSharing => 'Stop sharing';

  @override
  String get secretShareTitle => 'Share with a connection';

  @override
  String get secretShare => 'Share';

  @override
  String get secretShareNeedsApproval =>
      'You can share it once it\'s approved.';

  @override
  String get secretShareFailed =>
      'That connection can\'t receive it right now.';

  @override
  String get secretLimits =>
      'Shared photos can still be photographed or screenshotted by the other person. Share only what you\'re comfortable with.';

  @override
  String get secretViewRow => 'View their Secret Spark';

  @override
  String get secretViewRowDetail => 'Shared privately with you';

  @override
  String get secretShareRow => 'Share my Secret Spark';

  @override
  String get secretShareRowDetail =>
      'Only this connection will see it. You can stop any time.';

  @override
  String get secretUnshareRow => 'Stop sharing my Secret Spark';

  @override
  String secretViewerNote(String name) {
    return '$name shared this with you privately. Please respect that trust.';
  }

  @override
  String get secretViewUnavailable => 'This photo isn\'t available.';

  @override
  String get promptsStale =>
      'Your answers were changed on another device. Close and reopen to see the latest.';

  @override
  String get promptsMoveUp => 'Move up';

  @override
  String get promptsMoveDown => 'Move down';

  @override
  String get photosRejectedNote =>
      'This photo wasn\'t approved, so nobody else can see it. You can replace it with another.';

  @override
  String get photosApprovedNote =>
      'Approved. People who are shown your profile can see this photo.';

  @override
  String get photosReplaceFailed =>
      'We couldn\'t replace that photo. Your original photo is still there.';

  @override
  String get interestsTitle => 'What are you into?';

  @override
  String interestsCount(int count, int min, int max) {
    return '$count chosen. Pick between $min and $max.';
  }

  @override
  String get interestsSave => 'Save';

  @override
  String interestsChosen(String label) {
    return '$label, chosen';
  }

  @override
  String interestsAtMaximum(String label) {
    return '$label, unavailable — you have picked the maximum';
  }

  @override
  String get interestsUntranslated => '(EN)';

  @override
  String get profileTitle => 'About you';

  @override
  String get profileWhy =>
      'This is what someone sees before they decide to play a game with you.';

  @override
  String get profileNameLabel => 'Your name';

  @override
  String get profileNameHint => 'What you want to be called';

  @override
  String get profileBioLabel => 'A line about you';

  @override
  String get profileBioHint => 'Optional';

  @override
  String get profileIdentityLabel => 'How you describe your gender';

  @override
  String get profileSelfDescribeHint => 'In your own words';

  @override
  String get profileVisibility =>
      'Your name, your line and your photos are shown to people you match with. Your gender is used for matching and is not shown as a label.';

  @override
  String get profileSave => 'Save';

  @override
  String get identityWoman => 'Woman';

  @override
  String get identityMan => 'Man';

  @override
  String get identityNonBinary => 'Non-binary';

  @override
  String get identityAgender => 'Agender';

  @override
  String get identityGenderfluid => 'Genderfluid';

  @override
  String get identityTwoSpirit => 'Two-Spirit';

  @override
  String get identitySelfDescribe => 'I\'ll describe it myself';

  @override
  String get identityPreferNotToSay => 'Prefer not to say';

  @override
  String get jurisdictionCanada => 'Canada';

  @override
  String get jurisdictionUnitedStates => 'United States';

  @override
  String jurisdictionNotOpen(String place) {
    return 'We are not open in $place yet. We will be in touch when we are.';
  }

  @override
  String get gameNextQuestion => 'Next question';

  @override
  String get rgfRedFlag => 'Red flag';

  @override
  String get rgfGreenFlag => 'Green flag';

  @override
  String get rgfRedFlagInline => 'red flag';

  @override
  String get rgfGreenFlagInline => 'green flag';

  @override
  String get rgfThrowOne => 'Throw a flag up onto it.';

  @override
  String rgfPlanted(String flag) {
    return 'Your $flag is planted.';
  }

  @override
  String rgfWaiting(String flag, String name) {
    return 'Your $flag is planted. Waiting for $name.';
  }

  @override
  String get rgfSameFlag => 'You both planted the same flag.';

  @override
  String get rgfDifferentFlags => 'You planted different flags.';

  @override
  String get rgfYourFlag => 'Your flag';

  @override
  String rgfTheirFlag(String name) {
    return '$name\'s flag';
  }

  @override
  String get rgfPlantIt => 'Plant it';

  @override
  String get rgfTakeItDown => 'Take it down';

  @override
  String get rgfNextScenario => 'Next scenario';

  @override
  String rgfA11yFlags(String red, String green) {
    return 'Two flags at the base. $red is a swallowtail; $green is a square banner. Throw one up onto the scenario.';
  }

  @override
  String rgfA11yFlagChoice(String flag, String shape) {
    return '$flag, a $shape';
  }

  @override
  String get rgfA11yShapeRed => 'swallowtail';

  @override
  String get rgfA11yShapeGreen => 'square banner';

  @override
  String rgfA11yPlanted(String flag) {
    return '$flag planted. Plant it, or take it down.';
  }

  @override
  String rgfA11ySame(String flag) {
    return 'You both planted the $flag.';
  }

  @override
  String rgfA11yDifferent(String own, String name, String other) {
    return 'You planted the $own. $name planted the $other.';
  }

  @override
  String get gameChooseAgain => 'Choose again';

  @override
  String get gameLockItIn => 'Lock it in';

  @override
  String get wyrTapOrSwipe => 'Tap a side, or swipe across';

  @override
  String get wyrLockWhenSure => 'Lock it in when you are sure';

  @override
  String get wyrBothAnswers => 'Both answers';

  @override
  String get wyrSameSide => 'You both chose the same side';

  @override
  String get gameChoseDifferently => 'You chose differently';

  @override
  String get ccDealing => 'Dealing';

  @override
  String get ccTapToTurn => 'Tap the cards to turn them';

  @override
  String get ccTurning => 'Turning';

  @override
  String get ccChooseACard => 'Choose a card';

  @override
  String get ccDragToLight => 'Drag it up into the light';

  @override
  String get ccLetGo => 'Let go in the light';

  @override
  String get ccTurningFaceUp => 'Turning face up';

  @override
  String get ccSameCard => 'You both chose the same card';

  @override
  String get ccPassCard => 'Pass card';

  @override
  String get ccNextCard => 'Next card';

  @override
  String a11yOptionOf(int index, int total, String label) {
    return 'Option $index of $total, $label';
  }

  @override
  String a11yOptionChosen(int index, int total, String label) {
    return 'Option $index of $total, $label, chosen';
  }

  @override
  String a11yRevealMatched(String own, String name, String other) {
    return 'You chose $own. $name chose $other. You matched';
  }

  @override
  String a11yRevealDiffered(String own, String name, String other) {
    return 'You chose $own. $name chose $other. You chose differently';
  }

  @override
  String a11yStillWaiting(String name) {
    return 'Still waiting for $name.';
  }

  @override
  String a11yAnswerLocked(String name) {
    return 'Answer locked. Waiting for $name.';
  }

  @override
  String get ccA11yTurned => 'Cards turned face up';

  @override
  String ccA11yYourCard(String label) {
    return '$label is your card. Drag it into the light, or use the Pass card action.';
  }

  @override
  String ccA11yCardPassed(String name) {
    return 'Card passed. Waiting for $name.';
  }

  @override
  String ccA11yFaceDown(int index, int total) {
    return 'Card $index of $total, face down. Tap to turn.';
  }

  @override
  String ccA11yYourCardPass(String label) {
    return 'Your card, $label. Pass it into the light.';
  }

  @override
  String ccA11yNotChosen(String label) {
    return 'Not chosen, $label';
  }

  @override
  String ccA11yOwnCard(String label) {
    return 'Your card, $label';
  }

  @override
  String ccA11yTheirCard(String name, String label) {
    return '$name\'s card, $label';
  }

  @override
  String ccA11yTheirCardWaiting(String name) {
    return '$name\'s card';
  }

  @override
  String wyrA11yChosen(String label) {
    return '$label chosen. Lock it in, or choose the other side.';
  }

  @override
  String get wimlSetItDown => 'Set it down';

  @override
  String get wimlPickItUp => 'Pick it up';

  @override
  String get wimlNextStatement => 'Next statement';

  @override
  String get wimlWeighItUp => 'Put your weight on whoever is more likely';

  @override
  String get wimlYou => 'You';

  @override
  String get wimlBeamLevel => 'The beam is level. You each named the other.';

  @override
  String wimlBeamTipped(String name) {
    return 'The beam tips toward $name. You both said it\'s $name.';
  }

  @override
  String get wimlBeamTippedYou =>
      'The beam tips your way. You both said it\'s you.';

  @override
  String get wimlBeamHeld => 'The beam holds your weight.';

  @override
  String wimlA11yPlaced(String name) {
    return '$name named. Set it down, or pick it up and choose again.';
  }

  @override
  String wimlA11yChoose(String name) {
    return 'More likely: $name';
  }

  @override
  String wimlA11yPresent(Object name) {
    return '$name is here, weight not yet set down.';
  }

  @override
  String guessMeCarryAcross(String name) {
    return 'What would $name say? Carry your guess across the mirror.';
  }

  @override
  String get guessMeSetOnGlass =>
      'This one is about you. Set your answer on the glass.';

  @override
  String guessMeGuessPlaced(String name) {
    return 'Your guess is on $name\'s side.';
  }

  @override
  String get guessMeAnswerPlaced => 'Your answer is on the glass.';

  @override
  String guessMeGuessWaiting(String name) {
    return 'Your guess is on $name\'s side. Waiting for $name.';
  }

  @override
  String guessMeAnswerWaiting(String name) {
    return 'Your answer is on the glass. Waiting for $name.';
  }

  @override
  String get guessMeYourGuess => 'Your guess';

  @override
  String guessMeTheirAnswer(String name) {
    return '$name\'s answer';
  }

  @override
  String get guessMeYourAnswer => 'Your answer';

  @override
  String guessMeTheirGuess(String name) {
    return '$name\'s guess';
  }

  @override
  String guessMeSameAsPredictor(String name) {
    return 'Your guess and $name\'s answer are the same.';
  }

  @override
  String guessMeDifferentAsPredictor(String name) {
    return 'You guessed one thing. $name chose another.';
  }

  @override
  String guessMeSameAsSubject(String name) {
    return '$name\'s guess and your answer are the same.';
  }

  @override
  String guessMeDifferentAsSubject(String name) {
    return '$name guessed one thing. You chose another.';
  }

  @override
  String get guessMeLeaveItThere => 'Leave it there';

  @override
  String get guessMeTakeItBack => 'Take it back';

  @override
  String guessMeA11yRolePredictor(String name) {
    return 'You are guessing what $name would say. Choose an option, then leave it there.';
  }

  @override
  String guessMeA11yRoleSubject(String name) {
    return 'This one is about you. $name is guessing your answer. Choose an option, then leave it there.';
  }

  @override
  String guessMeA11yGuessPlaced(String label, String name) {
    return '$label. Your guess is on $name\'s side. Leave it there, or take it back.';
  }

  @override
  String guessMeA11yAnswerPlaced(String label) {
    return '$label. Your answer is on the glass. Leave it there, or take it back.';
  }

  @override
  String guessMeA11ySamePredictor(String label, String name) {
    return 'You guessed $label. $name chose the same.';
  }

  @override
  String guessMeA11yDifferentPredictor(
    String guess,
    String name,
    String answer,
  ) {
    return 'You guessed $guess. $name chose $answer.';
  }

  @override
  String guessMeA11ySameSubject(String label, String name) {
    return 'You chose $label. $name guessed the same.';
  }

  @override
  String guessMeA11yDifferentSubject(String answer, String name, String guess) {
    return 'You chose $answer. $name guessed $guess.';
  }

  @override
  String a11yStageEntry(String round, String level) {
    return '$round. $level.';
  }

  @override
  String get twinninMutualOutcome => 'You\'re both Twinnin!';

  @override
  String get buzzedOffDisclosedOutcome => 'You\'ve been buzzed off.';

  @override
  String get locationTitle => 'Your next spark could be closer than you think.';

  @override
  String get locationWhy =>
      'Great connections don\'t have to be miles away. Let Twinnin show you people in your area you could actually meet, and find out over a game whether there\'s chemistry.';

  @override
  String get locationPrecision =>
      'We only keep an approximate area a few kilometres across, never your exact location or where you\'ve been. Other members never see where you are, only a rough distance.';

  @override
  String get locationPrivacyHeading => 'Your privacy comes first.';

  @override
  String get locationShare => 'Find My Spark';

  @override
  String get locationSkip => 'Maybe Later';

  @override
  String get locationDone => 'Got it — we know roughly where to look.';

  @override
  String get locationDeclined =>
      'That is fine. Until you turn it on we cannot show you people by distance, and they cannot see you — you can change it any time in your settings.';

  @override
  String get locationUnavailable =>
      'Your device has not given us a position yet. You can carry on and we will try again later.';

  @override
  String get discoverBeyondPreference => 'Further than your usual distance';

  @override
  String get accountEmailFieldLabel => 'Email address';

  @override
  String get accountPhoneFieldLabel => 'Phone number';

  @override
  String get dobFieldDay => 'Day';

  @override
  String get dobFieldMonth => 'Month';

  @override
  String get dobFieldYear => 'Year';

  @override
  String get connectionSafetyTitle => 'Safety';

  @override
  String connectionBlockTitle(String name) {
    return 'Block $name';
  }

  @override
  String get connectionBlockDetail =>
      'You stop seeing each other. Your conversation ends.';

  @override
  String connectionReportTitle(String name) {
    return 'Report $name';
  }

  @override
  String get connectionReportDetail =>
      'Tell us what happened. You can block them too.';

  @override
  String connectionContext(String game) {
    return 'From $game';
  }

  @override
  String get connectionContextPlain => 'You\'re connected';

  @override
  String blockConfirmHeadline(String name) {
    return 'Block $name?';
  }

  @override
  String get blockConfirmBody =>
      'You\'ll stop seeing each other, and this conversation ends. They aren\'t told.';

  @override
  String get blockConfirmAction => 'Block';

  @override
  String get blockConfirmCancel => 'Cancel';

  @override
  String get blockDone => 'Blocked.';

  @override
  String reportTitle(String name) {
    return 'Report $name';
  }

  @override
  String get reportIntro =>
      'Pick what happened. A note helps, but it\'s optional.';

  @override
  String get reportReasonHarassment => 'Harassment or abuse';

  @override
  String get reportReasonInappropriate => 'Inappropriate photos or messages';

  @override
  String get reportReasonFake => 'Fake profile or impersonation';

  @override
  String get reportReasonUnderage => 'They may be under 18';

  @override
  String get reportReasonSpam => 'Spam or a scam';

  @override
  String get reportReasonOffPlatform => 'Pressure to move somewhere else';

  @override
  String get reportReasonSafety => 'Something that worried me';

  @override
  String get reportReasonOther => 'Something else';

  @override
  String get reportNarrativeLabel => 'What happened';

  @override
  String get reportNarrativeHelp =>
      'Optional. Only our safety team reads this.';

  @override
  String get reportAlsoBlock => 'Block them as well';

  @override
  String get reportAlsoBlockDetail =>
      'You\'ll stop seeing each other right away.';

  @override
  String get reportSubmit => 'Send report';

  @override
  String get reportDone => 'Thanks. We\'ll take a look.';

  @override
  String get connectionsErrorHeadline => 'We could not load this';

  @override
  String get connectionsErrorBody =>
      'Something went wrong on our side. Your connections are safe.';

  @override
  String get connectionsErrorRetry => 'Try again';

  @override
  String get chatTitle => 'Messages';

  @override
  String chatContextGame(String game, String level) {
    return '$game · $level';
  }

  @override
  String chatOpeningLine(String game) {
    return 'You connected after $game';
  }

  @override
  String get chatOpeningLinePlain => 'You connected';

  @override
  String get chatEmpty => 'No messages yet.';

  @override
  String get chatComposerLabel => 'Write a message';

  @override
  String get chatSend => 'Send';

  @override
  String get chatPlayAgain => 'Play again';

  @override
  String get chatEarlier => 'Earlier messages';

  @override
  String get chatLoadingEarlier => 'Loading…';

  @override
  String chatMessageFromYou(String body) {
    return 'You said: $body';
  }

  @override
  String chatMessageFrom(String name, String body) {
    return '$name said: $body';
  }

  @override
  String get chatSending => 'Sending…';

  @override
  String get chatNotSent => 'Not sent';

  @override
  String get chatRetrySend => 'Try again';

  @override
  String get chatDiscardMessage => 'Discard';

  @override
  String get chatOfflineNotice => 'You are offline. This has not sent yet.';

  @override
  String get chatStaleNotice => 'Not up to date. Still trying…';

  @override
  String get chatClosedNotice => 'This conversation is closed.';

  @override
  String get chatUnavailableNotice =>
      'You cannot send messages here right now.';

  @override
  String get chatSenderIneligibleNotice =>
      'Finish setting up your account to send messages.';

  @override
  String get chatErrorHeadline => 'We could not load this conversation';

  @override
  String get chatErrorBody =>
      'Something went wrong on our side. Your messages are safe.';

  @override
  String get chatErrorRetry => 'Try again';

  @override
  String keepTalkingHeadline(String name) {
    return 'Keep talking with $name?';
  }

  @override
  String get keepTalkingPrivate =>
      'Your answer is private. They are not told either way.';

  @override
  String get keepTalkingYes => 'Keep talking';

  @override
  String get keepTalkingNo => 'Leave it here';

  @override
  String get keepTalkingDeciding => 'One moment…';

  @override
  String get twinninMutualBody =>
      'You have a connection. Your conversation is in Connections.';

  @override
  String get twinninMutualAction => 'Open Connections';

  @override
  String get keepTalkingClosedHeadline => 'That is a wrap';

  @override
  String get keepTalkingClosedBody =>
      'No connection from this one. There are more games to play.';

  @override
  String get keepTalkingClosedAction => 'Back to Play';

  @override
  String get connectionMessagesDetail =>
      'Your conversation, and the game it came from.';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsIntro =>
      'We will tell you about new messages and new connections. Nothing else.';

  @override
  String get notificationsPushTitle => 'Push notifications';

  @override
  String get notificationsPushOn => 'On';

  @override
  String get notificationsPushOff =>
      'Off — nothing will be sent to this account';

  @override
  String get notificationsQuietTitle => 'Quiet hours';

  @override
  String notificationsQuietWindow(String start, String end) {
    return '$start to $end';
  }

  @override
  String get notificationsQuietOvernight => 'Overnight';

  @override
  String get notificationsQuietSameDay => 'Same day';

  @override
  String get notificationsQuietNone => 'No quiet hours';

  @override
  String get notificationsQuietNoneDetail =>
      'Notifications arrive whenever they happen.';

  @override
  String notificationsZone(String zone) {
    return 'Read in $zone, reported by this device.';
  }

  @override
  String get notificationsZoneUnknown =>
      'This device has not reported a timezone yet, so notifications arrive straight away.';

  @override
  String get notificationsErrorHeadline => 'We could not load your settings';

  @override
  String get notificationsErrorBody =>
      'Something went wrong on our side. Your settings have not changed.';

  @override
  String get youNotificationsRow => 'Notifications';

  @override
  String get youNotificationsDetail => 'Messages, connections and quiet hours.';

  @override
  String get archiveTitle => 'Ended conversations';

  @override
  String get archiveIntro =>
      'You can still read these. You cannot send messages in them.';

  @override
  String get archiveEmpty => 'Nothing here.';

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
  String get connectionVoiceCallRow => 'Voice call';

  @override
  String get connectionVoiceCallDetail => 'Talk, with no video.';

  @override
  String get connectionVideoCallRow => 'Video call';

  @override
  String get connectionVideoCallDetail => 'See each other while you talk.';

  @override
  String callIncomingVoice(String name) {
    return '$name is calling you.';
  }

  @override
  String callIncomingVideo(String name) {
    return '$name is calling you on video.';
  }

  @override
  String get callAnswer => 'Answer';

  @override
  String get callDecline => 'Decline';

  @override
  String callCalling(String name) {
    return 'Calling $name.';
  }

  @override
  String get callCallingUnknown => 'Calling.';

  @override
  String get callConnecting => 'Connecting.';

  @override
  String callWaitingForThem(String name) {
    return 'Waiting for $name to join.';
  }

  @override
  String get callReconnecting => 'Reconnecting.';

  @override
  String callCounterpartyAway(String name) {
    return '$name dropped out. Waiting for them.';
  }

  @override
  String get callEncrypted => 'End-to-end encrypted.';

  @override
  String get callMute => 'Mute';

  @override
  String get callUnmute => 'Unmute';

  @override
  String get callCameraOn => 'Turn camera on';

  @override
  String get callCameraOff => 'Turn camera off';

  @override
  String get callSwitchCamera => 'Switch camera';

  @override
  String get callSpeaker => 'Speaker';

  @override
  String get callEarpiece => 'Earpiece';

  @override
  String get callEnd => 'End call';

  @override
  String get callEndedTitle => 'Call ended.';

  @override
  String get callEndedDeclined => 'Call declined.';

  @override
  String get callEndedMissed => 'No answer.';

  @override
  String get callEndedCancelled => 'Call cancelled.';

  @override
  String get callEndedUnavailable => 'This call is no longer available.';

  @override
  String get callEndedDone => 'Done';

  @override
  String get callUnavailableTitle => 'You cannot call right now';

  @override
  String get callUnavailableBody => 'This call is not available.';

  @override
  String get callNotConfiguredTitle => 'Calling is not set up yet';

  @override
  String get callNotConfiguredBody =>
      'This build has no calling service configured. Everything else works.';

  @override
  String get callUnreachableTitle => 'We could not connect';

  @override
  String get callUnreachableBody => 'Check your connection and try again.';

  @override
  String get callRetry => 'Try again';

  @override
  String get dateOptionsTitle => 'Plan a date';

  @override
  String get dateEmptyTitle => 'Nothing proposed yet';

  @override
  String get dateEmptyBody =>
      'Suggest somewhere and a time. They can add their own ideas, and you both vote.';

  @override
  String get dateProposeFirst => 'Suggest somewhere';

  @override
  String get dateSuggestAnother => 'Suggest another';

  @override
  String get dateCancelPlan => 'Cancel this plan';

  @override
  String get dateCancelPlanDetail =>
      'Either of you can cancel. No reason is asked for.';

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
  String get dateHoursUnknown => 'Hours not published';

  @override
  String get dateSampleVenue =>
      'Sample venue — check the details before you go';

  @override
  String get dateVote => 'Vote for this';

  @override
  String get dateUnvote => 'Remove my vote';

  @override
  String get dateVotedNeither => 'No votes yet';

  @override
  String get dateVotedMine => 'You voted';

  @override
  String get dateVotedTheirs => 'They voted';

  @override
  String get dateVotedBoth => 'You both voted';

  @override
  String dateGateUnderAge(int age) {
    return 'Drinks here need everyone to be $age. This one cannot be confirmed.';
  }

  @override
  String get dateGateNoPolicy =>
      'We do not have the local rules for this venue, so this one cannot be confirmed.';

  @override
  String get dateGateUnavailable => 'This one cannot be confirmed.';

  @override
  String get dateCrossBorderNotice =>
      'This venue is in another country. Crossing the border requires valid travel documents.';

  @override
  String get dateAcknowledgeTravel => 'I understand';

  @override
  String get dateAwaitingTheirNotice =>
      'They have not acknowledged the travel notice yet.';

  @override
  String get dateConfirmedTitle => 'You are on';

  @override
  String get dateConfirmedBookingNotBooked => 'Not booked — walk in';

  @override
  String get dateConfirmedBookingDetail => 'Twinnin has not reserved anything.';

  @override
  String get dateProposeTitle => 'Suggest a date';

  @override
  String get dateProposeVenue => 'Where';

  @override
  String get dateProposeType => 'What kind';

  @override
  String get dateProposeWhen => 'When';

  @override
  String get dateProposeNote => 'Add a note (optional)';

  @override
  String get dateProposeSend => 'Suggest it';

  @override
  String get dateTypeDinner => 'Dinner';

  @override
  String get dateTypeCoffee => 'Coffee';

  @override
  String get dateTypeDrinks => 'Drinks';

  @override
  String get dateTypeMovie => 'Movie';

  @override
  String get dateTypeActivity => 'Activity';

  @override
  String get dateTypeOutdoors => 'Outdoors';

  @override
  String get dateTypeCustom => 'Something else';

  @override
  String get connectionPlanDateRow => 'Plan a date';

  @override
  String get connectionPlanDateDetail =>
      'Suggest somewhere, vote, and confirm together.';

  @override
  String get dateAlcoholQuestion => 'Will this involve alcohol?';

  @override
  String get dateAlcoholDetail =>
      'Buying or drinking alcohol at the venue. Local law sets a minimum age for that, and it applies to both of you.';

  @override
  String get dateAlcoholYes => 'Yes, alcohol is involved';

  @override
  String get dateAlcoholNo => 'No alcohol';

  @override
  String get dateAlcoholRequired =>
      'Please answer the alcohol question before suggesting this.';

  @override
  String get dateAlcoholVenueOverride =>
      'This venue serves alcohol, so the local minimum age applies.';

  @override
  String get dateVenueSearchTitle => 'Where to?';

  @override
  String get dateVenueArea => 'Area';

  @override
  String get dateVenueAnyArea => 'Anywhere';

  @override
  String get dateVenueEmpty => 'Nothing here yet';

  @override
  String get dateVenueEmptyBody =>
      'No venues in this area for that kind of date. Try another area, or a different kind.';

  @override
  String get dateVenueFailed => 'We could not load venues';

  @override
  String get dateVenueFailedBody =>
      'The venue list is unavailable right now. Options already suggested still work.';

  @override
  String get dateVenueNoPhoto => 'No photo';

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
    return '$band in $currency';
  }

  @override
  String get dateBookingNotBooked => 'Not booked — walk in';

  @override
  String get dateBookingNotBookedDetail =>
      'Twinnin has not reserved anything. A confirmed date means you both agreed on the plan.';

  @override
  String get dateBookingHandoffStarted =>
      'You opened the venue\'s booking page';

  @override
  String get dateBookingHandoffDetail =>
      'We do not know whether a booking was made. Check with the venue.';

  @override
  String dateBookingReserved(String provider) {
    return 'Reserved with $provider';
  }

  @override
  String get dateBookingUnavailable => 'No booking partner here';

  @override
  String get dateBookingUnavailableDetail =>
      'The plan still stands. You can contact the venue yourself.';

  @override
  String get dateBookingFailed => 'The booking did not go through';

  @override
  String get dateBookingFailedDetail => 'The plan still stands.';

  @override
  String get dateOpenVenueSite => 'Open the venue\'s site';

  @override
  String get dateOpenBookingPage => 'Open the booking page';

  @override
  String get dateLinkUnavailable => 'That link could not be opened';

  @override
  String dateLinkLeaving(String host) {
    return 'This opens $host outside Twinnin.';
  }

  @override
  String get dateVenueKind => 'Kind of place';

  @override
  String dateVenueCategory(String category) {
    String _temp0 = intl.Intl.selectLogic(category, {
      'restaurant': 'Restaurants',
      'cafe': 'Cafés',
      'bar': 'Bars',
      'cinema': 'Cinemas',
      'activity': 'Activities',
      'outdoors': 'Outdoors',
      'other': 'Places',
    });
    return '$_temp0';
  }

  @override
  String get dateVenueChooseFirst => 'Choose an area and a kind of place';

  @override
  String get dateVenueChooseFirstBody =>
      'Twinnin searches the area you choose. It never uses where you are.';

  @override
  String get dateVenueTimeout => 'Venue search is taking too long';

  @override
  String get dateVenueTimeoutBody =>
      'Try again in a moment. Options already suggested still work.';

  @override
  String get dateVenueRetry => 'Try again';

  @override
  String get dateVenueDetailsLoading => 'Loading venue details';

  @override
  String get dateVenueDetailsStale =>
      'This venue\'s details are no longer available';

  @override
  String get dateVenueDetailsStaleBody =>
      'The option still stands and can still be voted on.';

  @override
  String get dateVenueDetailsUnavailable => 'Venue details could not be loaded';

  @override
  String datePhotoBy(String author) {
    return 'Photo: $author';
  }

  @override
  String get datePhotoOnMaps => 'View this photo on Google Maps';

  @override
  String get dateOpenInMaps => 'Open in Google Maps';

  @override
  String get dateVenueUnsupported =>
      'This venue is somewhere Twinnin does not cover yet';

  @override
  String get dateVenueResults => 'Places';

  @override
  String get dateVenueOutsideArea =>
      'This place is outside the area you chose. Choose one in that area.';

  @override
  String get dateAddToCalendar => 'Add to calendar';

  @override
  String get dateAddToCalendarDetail =>
      'Opens your calendar. Nothing is saved until you save it.';

  @override
  String dateCalendarTitle(String venue) {
    return 'Date at $venue';
  }

  @override
  String get dateCalendarTitlePlain => 'Date';

  @override
  String get dateShareTrusted => 'Share with someone you trust';

  @override
  String get dateShareTrustedDetail =>
      'You choose what to share. Twinnin sends nothing.';

  @override
  String get dateShareTitle => 'What to share';

  @override
  String get dateShareWhen => 'When';

  @override
  String get dateShareVenue => 'Where';

  @override
  String get dateShareIntro => 'I have a date. Here are the details:';

  @override
  String get dateShareNever => 'Never included: who the date is with.';

  @override
  String get dateSharePreview => 'They will see';

  @override
  String get dateShareChooseOne => 'Choose at least one detail.';

  @override
  String get dateShareSend => 'Share';

  @override
  String get dateActionUnavailable =>
      'That couldn\'t be opened on this device.';

  @override
  String get dateCheckinRow => 'Safety check-in';

  @override
  String get dateCheckinRowOff =>
      'If you don\'t check in by a time you choose, someone you trust is told.';

  @override
  String dateCheckinRowOn(String time) {
    return 'Check in by $time';
  }

  @override
  String get dateCheckinExplain =>
      'Choose a time. Twinnin reminds you then. If you haven\'t checked in when the extra time runs out, the person you choose gets a message saying you haven\'t checked in yet. Twinnin never contacts police or emergency services.';

  @override
  String get dateCheckinBy => 'Check in by';

  @override
  String get dateCheckinEarlier => 'Earlier';

  @override
  String get dateCheckinLater => 'Later';

  @override
  String get dateCheckinGrace => 'Extra time before they\'re told';

  @override
  String dateCheckinMinutes(int count) {
    return '$count min';
  }

  @override
  String get dateCheckinYourName => 'Your name, as they know you';

  @override
  String get dateCheckinTheirName => 'Their name';

  @override
  String get dateCheckinHow => 'How to reach them';

  @override
  String get dateCheckinByText => 'Text message';

  @override
  String get dateCheckinByEmail => 'Email';

  @override
  String get dateCheckinPhone =>
      'Phone number with country code, like +14165550123';

  @override
  String get dateCheckinEmailAddress => 'Email address';

  @override
  String get dateCheckinLanguage => 'Their language';

  @override
  String get dateCheckinIncludeTime => 'Include the date\'s time';

  @override
  String get dateCheckinIncludeVenue => 'Include the place';

  @override
  String get dateCheckinNeverIncluded =>
      'They are never told who the date is with.';

  @override
  String get dateCheckinStart => 'Turn on check-in';

  @override
  String dateCheckinAlertAt(String time, String name) {
    return 'If you haven\'t checked in by $time, $name is told.';
  }

  @override
  String dateCheckinHeld(String time) {
    return 'Your quiet hours will delay the reminder until $time';
  }

  @override
  String get dateCheckinPushOff =>
      'Notifications are off, so there will be no reminder.';

  @override
  String get dateCheckinOk => 'I\'m OK';

  @override
  String get dateCheckinTurnOff => 'Turn off check-in';

  @override
  String get dateCheckinAsk => 'Are you OK?';

  @override
  String get dateCheckinAskBody =>
      'You asked Twinnin to check in after your date. Tap I\'m OK to let us know.';

  @override
  String dateCheckinNotified(String name) {
    return '$name was told you haven\'t checked in.';
  }

  @override
  String get dateCheckinDone => 'You checked in.';

  @override
  String get dateCheckinDoneTold => 'We\'ll let them know you\'ve checked in.';

  @override
  String get dateCheckinOff => 'Check-in is off.';

  @override
  String get dateCheckinRefusedWindow =>
      'Choose a time during or after the date, within a day.';

  @override
  String get dateCheckinRefusedPast => 'Choose a time that hasn\'t passed.';

  @override
  String get dateCheckinRefusedLimit =>
      'You\'ve set the most check-ins allowed today.';

  @override
  String get dateCheckinRefusedContact =>
      'Check the phone number or email address.';

  @override
  String get dateCheckinRefusedExists =>
      'You already have a check-in for this date.';

  @override
  String get dateCheckinRefusedOther => 'That didn\'t go through. Try again.';

  @override
  String get dateFeedbackRow => 'How did it go?';

  @override
  String get dateFeedbackDetail => 'Just for you. They never see your answer.';

  @override
  String get dateFeedbackQuestion => 'Would you like another date?';

  @override
  String get dateFeedbackAgain => 'Yes';

  @override
  String get dateFeedbackNotAgain => 'No';

  @override
  String get dateFeedbackUnsure => 'Not sure';

  @override
  String get dateFeedbackThanks => 'Thanks. Nobody else sees this answer.';

  @override
  String get dateFeedbackSafety =>
      'Something felt wrong? You can report or block from the connection.';

  @override
  String get dateFeedbackToConnection => 'Go to the connection';

  @override
  String get dateCheckinNotNow => 'Not now';

  @override
  String get safetyResourcesTitle => 'Safety resources';

  @override
  String get safetyResourcesIntro =>
      'Help that is available where you are. These open your phone\'s dialler, messages or browser; Twinnin doesn\'t place calls for you.';

  @override
  String get safetyResourcesLoading => 'Loading resources';

  @override
  String get safetyResourcesUnavailable =>
      'Resources couldn\'t load. In an emergency, call your local emergency number.';

  @override
  String get safetyResourcesSaved =>
      'Saved on this phone. Numbers can change; check when you\'re back online.';

  @override
  String get safetyResourcesNone =>
      'We don\'t have resources listed for this area yet. In an emergency, call your local emergency number.';

  @override
  String safetyResourcesWhereDate(String region) {
    return 'Where your date is — $region';
  }

  @override
  String safetyResourcesWhereHome(String region) {
    return 'Where you live — $region';
  }

  @override
  String get safetyResourcesActionFailed =>
      'Nothing on this phone could open that. You can dial the number yourself.';

  @override
  String get safetyResourcesNeverForYou =>
      'Twinnin never contacts police or emergency services for you.';

  @override
  String safetyResourceType(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'emergency': 'Emergency',
      'crisis': 'Crisis support',
      'sexualViolence': 'Sexual violence support',
      'support': 'Support',
      'policeNonEmergency': 'Police, non-emergency',
      'other': 'Support',
    });
    return '$_temp0';
  }

  @override
  String safetyResourceCall(String number) {
    return 'Call $number';
  }

  @override
  String safetyResourceText(String number) {
    return 'Text $number';
  }

  @override
  String safetyResourceWeb(String host) {
    return 'Website: $host';
  }

  @override
  String get connectionSafetyResources => 'Safety resources';

  @override
  String get connectionSafetyResourcesDetail =>
      'Crisis lines and emergency numbers where you are.';

  @override
  String get dateSafetyResources => 'Safety resources';

  @override
  String get dateSafetyResourcesDetail =>
      'Help where you live, and where the date is.';

  @override
  String get dateCheckinConsentNote =>
      'The first time you name someone, Twinnin asks them to agree. Until they do, they won\'t be told anything.';

  @override
  String dateCheckinContactPending(String name) {
    return '$name hasn\'t agreed yet. Until they do, they won\'t be told anything.';
  }

  @override
  String get dateCheckinContactNo =>
      'Your contact didn\'t agree, so nobody will be told. Your own reminder still comes.';

  @override
  String get dateCheckinRefusedContactLimit =>
      'You\'ve asked the most new contacts allowed today.';

  @override
  String get youHelpRow => 'Help & support';

  @override
  String get youHelpDetail =>
      'Ask us about your account, your data or something that isn\'t working';

  @override
  String get helpTitle => 'Help & support';

  @override
  String get helpIntro =>
      'A person at Twinnin reads every request and replies here.';

  @override
  String get helpNotEmergency =>
      'Support isn\'t an emergency service. If you\'re in danger now, contact emergency services.';

  @override
  String get helpResourcesRow => 'Emergency and support resources';

  @override
  String get helpNewRequest => 'New request';

  @override
  String get helpYourRequests => 'Your requests';

  @override
  String get helpNone => 'You haven\'t asked us anything yet.';

  @override
  String get helpLoading => 'Loading your requests';

  @override
  String get helpUnavailable =>
      'We couldn\'t load your requests. Try again in a moment.';

  @override
  String get helpCategoryAccountAccess => 'Signing in or using my account';

  @override
  String get helpCategoryDataRights => 'My data and privacy';

  @override
  String get helpCategoryTechnical => 'Something isn\'t working';

  @override
  String get helpCategorySafety => 'My safety';

  @override
  String get helpCategoryOther => 'Something else';

  @override
  String get helpStatusInProgress => 'We\'re on it';

  @override
  String get helpStatusNeedsReply => 'Waiting for your reply';

  @override
  String get helpStatusResolved => 'Resolved';

  @override
  String helpRowDetail(String status, DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$status · $dateString';
  }

  @override
  String get helpComposeTitle => 'What do you need help with?';

  @override
  String get helpComposeBodyLabel => 'Tell us what\'s happening';

  @override
  String get helpComposeBodyHelp =>
      'Never include a password or a card number. We\'ll reply here.';

  @override
  String get helpComposeSafety =>
      'If someone is threatening you or you feel unsafe now, contact emergency services first. You can also report and block them from their profile.';

  @override
  String get helpSend => 'Send';

  @override
  String get helpSendFailed => 'That didn\'t send. Try again in a moment.';

  @override
  String get helpTooManyOpen =>
      'You already have several open requests. Add to one of those instead.';

  @override
  String get helpTooManyToday =>
      'You\'ve sent several requests today. Add to an open one, or try again tomorrow.';

  @override
  String get helpThreadYou => 'You';

  @override
  String get helpThreadSupport => 'Twinnin support';

  @override
  String helpMessageAt(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString';
  }

  @override
  String get helpReplyLabel => 'Your reply';

  @override
  String get helpReplySend => 'Send reply';

  @override
  String get helpResolvedNote =>
      'This request is resolved. Replying opens it again.';

  @override
  String get restrictionHeadline => 'Your account is restricted';

  @override
  String restrictionScopeUntil(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Until $dateString, you can\'t appear in or use discovery, play, send messages, make calls, plan dates or edit your profile.';
  }

  @override
  String get restrictionScopePermanent =>
      'You can\'t appear in or use discovery, play, send messages, make calls, plan dates or edit your profile. This restriction doesn\'t end on a set date.';

  @override
  String restrictionReason(String category) {
    return 'Reason: $category.';
  }

  @override
  String get restrictionStillAvailable =>
      'You can still read your conversations, block and report, use safety resources, contact Help & support, and request access to, export or deletion of your data.';

  @override
  String get restrictionCategoryHarassment => 'harassment';

  @override
  String get restrictionCategoryInappropriate => 'inappropriate content';

  @override
  String get restrictionCategoryFake => 'a fake profile or impersonation';

  @override
  String get restrictionCategorySpam => 'spam or a scam';

  @override
  String get restrictionCategorySafety => 'the safety of others';

  @override
  String get restrictionCategoryAge => 'our age requirement';

  @override
  String get restrictionCategoryOther => 'a breach of our rules';

  @override
  String get restrictionAppeal => 'Appeal';

  @override
  String get restrictionContinue => 'Continue (read only)';

  @override
  String get restrictionAppealOpen =>
      'Your appeal is being reviewed by someone who wasn\'t involved in this decision. We\'ll reply in Help & support.';

  @override
  String get restrictionAppealDecided =>
      'Your appeal has been decided. If you have questions, contact Help & support.';

  @override
  String get restrictionAppealTitle => 'Appeal this restriction';

  @override
  String get restrictionAppealHelp =>
      'Tell us why you think this decision is wrong. A safety lead who wasn\'t involved will review it, and we\'ll reply in Help & support.';

  @override
  String get restrictionAppealSend => 'Send appeal';

  @override
  String get youRestrictedRow => 'Account restricted';

  @override
  String get youRestrictedDetail => 'What this means, and how to appeal';

  @override
  String get chatSenderRestrictedNotice =>
      'Your account is restricted, so you can\'t send messages right now. You can still read this conversation.';

  @override
  String get reportReceivedBody =>
      'We received your report. To protect everyone involved, we don\'t share what happens next.';

  @override
  String get reportReceivedClose => 'Done';

  @override
  String get chatSendThrottled =>
      'Sending too quickly. Wait a moment, then retry.';

  @override
  String get pushOfferHeadline => 'Know when they reply';

  @override
  String get pushOfferBody =>
      'Turn on notifications to hear when a match messages you, invites you to play or calls you. You can change this any time in You, under Notifications.';

  @override
  String get pushOfferAllow => 'Turn on notifications';

  @override
  String get pushOfferNotNow => 'Not now';

  @override
  String get playInvitationCaption => 'INVITATION';

  @override
  String playInvitationReceived(String name) {
    return '$name invited you to play';
  }

  @override
  String playInvitationAccept(String game) {
    return '$game — accept';
  }

  @override
  String playInvitationSent(String name) {
    return 'Invited $name';
  }

  @override
  String playInvitationSentDetail(String game) {
    return '$game — waiting for them to join';
  }

  @override
  String get playTitle => 'Games built for two';

  @override
  String get playIntro =>
      'A game needs both of you. Invite someone you have matched with, and play when they join.';

  @override
  String get playLoadingMatches => 'Loading your matches…';

  @override
  String get playNoMatches => 'No one to play with yet. Matches appear here.';

  @override
  String get playYourMatches => 'YOUR MATCHES';

  @override
  String get playInviting => 'Inviting…';

  @override
  String get playInvite => 'Invite to play';

  @override
  String get playStarting => 'Starting…';

  @override
  String get playInProgress => 'IN PROGRESS';

  @override
  String playSessionWith(String game, String name) {
    return '$game with $name';
  }

  @override
  String get playBothReady => 'Both ready — continue';

  @override
  String get playTapWhenReady => 'Tap when you are ready';

  @override
  String get playLoadFailed => 'That did not load.';

  @override
  String get playRetry => 'Try again';

  @override
  String playWaitingReady(String name) {
    return 'Waiting for $name to be ready';
  }

  @override
  String get playNoMoreCards => 'No more cards for this pair right now';

  @override
  String get playOffline => 'You are offline.';

  @override
  String get playSignInAgain => 'Sign in again to play.';

  @override
  String get playCannotStart => 'You cannot start a game with them right now.';

  @override
  String get playNotAvailable => 'That is not available.';

  @override
  String get playDidNotWork => 'That did not work. Try again.';

  @override
  String get playAlreadyInProgress =>
      'You already have a game going with them.';

  @override
  String get playSessionNotPermitted => 'This game cannot continue.';

  @override
  String get playAnswerLocked => 'Your card is already down.';

  @override
  String get regionUnavailableHeadline =>
      'Not available where you are right now';

  @override
  String get regionUnavailableBody =>
      'Twinnin isn\'t available in your region at the moment, so new matches, messages, games, calls and date plans are on hold. Your conversations and history are kept.';

  @override
  String get regionUnavailableStillAvailable =>
      'You can still read your conversations, block and report, use safety resources, contact Help & support, appeal a decision, and request access to, export or deletion of your data.';

  @override
  String get regionUnavailableHelp => 'Help & support';

  @override
  String get regionUnavailableSafety => 'Safety resources';

  @override
  String get regionUnavailableContinue => 'Continue';

  @override
  String get accountLoadFailed =>
      'This couldn\'t be loaded. Check your connection and try again.';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageIntro =>
      'Twinnin, your game prompts and your notifications use this language.';

  @override
  String get languageFailed => 'Your language couldn\'t be changed. Try again.';

  @override
  String get comfortTitle => 'Comfort level';

  @override
  String get comfortIntro =>
      'The most intense level you\'re open to. Every new game still starts at Icebreaker, and nothing goes further unless you both agree.';

  @override
  String get comfortIcebreaker => 'Icebreaker';

  @override
  String get comfortRomantic => 'Romantic';

  @override
  String get comfortFlirty => 'Flirty';

  @override
  String get comfortChemistry => 'Chemistry';

  @override
  String get comfortIcebreakerDetail => 'Light, easy questions only';

  @override
  String get comfortRomanticDetail =>
      'Up to questions about romance and what you\'re looking for';

  @override
  String get comfortFlirtyDetail => 'Up to playful, flirtatious questions';

  @override
  String get comfortChemistryDetail =>
      'Up to more personal questions about attraction';

  @override
  String get comfortFailed =>
      'Your comfort level couldn\'t be changed. Try again.';

  @override
  String get regionTitle => 'Your region';

  @override
  String get regionBody =>
      'Your region decides which rules, age requirements and safety resources apply to your account.';

  @override
  String get regionChangeRow => 'Moved somewhere new?';

  @override
  String get regionChangeDetail => 'Ask Help & support to update your region';

  @override
  String get blockedTitle => 'Blocked accounts';

  @override
  String get blockedIntro =>
      'People you\'ve blocked can\'t see you, message you, call you or play with you.';

  @override
  String get blockedEmpty => 'You haven\'t blocked anyone.';

  @override
  String get blockedUnknownName => 'Someone';

  @override
  String get blockedUnblockAction => 'Unblock';

  @override
  String unblockConfirmHeadline(String name) {
    return 'Unblock $name?';
  }

  @override
  String get unblockConfirmBody =>
      'They won\'t be told. Your match and any conversation you had stay ended.';

  @override
  String get unblockConfirmAction => 'Unblock';

  @override
  String get privacyTitle => 'Privacy and your data';

  @override
  String get privacyIntro =>
      'You can ask for a copy of your data or ask us to delete your account. Your request goes to our team through Help & support, and we\'ll reply there.';

  @override
  String get privacyExportRow => 'Request a copy of your data';

  @override
  String get privacyExportDetail =>
      'We\'ll confirm it\'s you before sending anything';

  @override
  String get privacyDeleteRow => 'Request account deletion';

  @override
  String get privacyDeleteDetail =>
      'Once it\'s carried out, it can\'t be undone';

  @override
  String get privacyExportDraft => 'I\'d like a copy of my data.';

  @override
  String get privacyDeleteDraft => 'I\'d like my account deleted.';

  @override
  String get signOutHeadline => 'Sign out?';

  @override
  String get signOutBody => 'You can sign back in any time.';

  @override
  String get signOutAction => 'Sign out';

  @override
  String unmatchRow(String name) {
    return 'Unmatch $name';
  }

  @override
  String get unmatchRowDetail => 'End this connection for both of you';

  @override
  String unmatchConfirmHeadline(String name) {
    return 'Unmatch $name?';
  }

  @override
  String unmatchConfirmBody(String name) {
    return 'Your chat, date plans and calls with $name end for both of you. This can\'t be undone, and $name won\'t be told why.';
  }

  @override
  String get unmatchConfirmAction => 'Unmatch';

  @override
  String get youProfileSection => 'Your profile';

  @override
  String get youEditProfileRow => 'Edit profile';

  @override
  String get youEditProfileDetail => 'Name, gender and bio';

  @override
  String get youInterestsRow => 'Interests';

  @override
  String get youInterestsDetail => 'What you\'re into';

  @override
  String get youPhotosRow => 'Photos';

  @override
  String get youPhotosDetail => 'Add or remove photos';

  @override
  String get youPreferencesRow => 'Dating preferences';

  @override
  String get youPreferencesDetail => 'Who you\'d like to meet';

  @override
  String get youComfortRow => 'Comfort level';

  @override
  String get youComfortDetail => 'How far games can go';

  @override
  String get youSettingsSection => 'Settings';

  @override
  String get youLanguageRow => 'Language';

  @override
  String get youRegionRow => 'Region';

  @override
  String get youRegionDetail => 'Where your account is set';

  @override
  String get youSafetySection => 'Safety and privacy';

  @override
  String get youBlockedRow => 'Blocked accounts';

  @override
  String get youBlockedDetail => 'People you\'ve blocked';

  @override
  String get youSafetyResourcesRow => 'Safety resources';

  @override
  String get youSafetyResourcesDetail => 'Support lines where you are';

  @override
  String get youPrivacyRow => 'Privacy and your data';

  @override
  String get youPrivacyDetail => 'Request a copy or deletion';

  @override
  String get youSignOutRow => 'Sign out';

  @override
  String get youSignOutDetail => 'End this session on this device';

  @override
  String escalationQuestion(String level) {
    return 'Take it up to $level?';
  }

  @override
  String escalationExplainer(String level) {
    return 'Only if you both say yes. Otherwise you\'ll keep playing at $level, and nobody is told who chose what.';
  }

  @override
  String escalationYes(String level) {
    return 'Yes, go to $level';
  }

  @override
  String escalationStay(String level) {
    return 'Stay at $level';
  }

  @override
  String get gameNowRow => 'Play now';

  @override
  String get gameNowRowDetail =>
      'Get paired with someone free to play right now';

  @override
  String get gameNowTitle => 'Play now';

  @override
  String get gameNowIntro =>
      'Pick a game. We\'ll pair you with someone who\'s free right now and fits your preferences. You\'ll both choose whether to play.';

  @override
  String get gameNowChoose => 'Find someone to play with';

  @override
  String gameNowSearching(String game) {
    return 'Looking for someone to play $game';
  }

  @override
  String get gameNowSearchingBody =>
      'This can take a few minutes, and sometimes no one is free. You can stop any time.';

  @override
  String get gameNowStop => 'Stop looking';

  @override
  String gameNowFound(String game, String name) {
    return 'Play $game with $name?';
  }

  @override
  String get gameNowFoundBody =>
      'You both decide. If either of you says not this time, nobody is told who.';

  @override
  String get gameNowPlay => 'Play';

  @override
  String get gameNowNotThisTime => 'Not this time';

  @override
  String get gameNowDecided => 'Thanks, we\'ll take it from here';

  @override
  String get gameNowDecidedBody =>
      'If the game is on, it starts in a moment. If not, you can try again.';

  @override
  String get gameNowStarted => 'Your game is starting';

  @override
  String get gameNowClosed => 'This game didn\'t start';

  @override
  String get gameNowClosedBody =>
      'That happens. Nobody is told why, and nothing about it counts against you.';

  @override
  String get gameNowTryAgain => 'Try again';

  @override
  String get gameNowUnavailable => 'No one\'s free to play right now';

  @override
  String get gameNowUnavailableBody =>
      'Turn-based games don\'t need you both online at once. Invite one of your matches and play at your own pace.';

  @override
  String get gameNowInviteMatch => 'Invite a match';

  @override
  String get gameNowInviteMatchDetail =>
      'Play turn by turn, whenever suits you both';

  @override
  String get gameNowCheckFailed =>
      'We couldn\'t check just now. We\'ll keep trying.';

  @override
  String get reactionSurprised => 'That surprised me';

  @override
  String get reactionSeeYourPoint => 'I see your point';

  @override
  String get reactionKeepGoing => 'Let\'s keep going';

  @override
  String get reactionWasFun => 'That was fun';

  @override
  String get reactionsCaption => 'React';

  @override
  String reactionTheirs(String name, String reaction) {
    return '$name: $reaction';
  }

  @override
  String get reactionFailed => 'Your reaction didn\'t send. Try again.';

  @override
  String get callGamePlay => 'Play a game';

  @override
  String get callGameChoose => 'Choose a game to play together';

  @override
  String callGameInvited(String name, String game) {
    return '$name wants to play $game';
  }

  @override
  String get callGameAccept => 'Play';

  @override
  String get callGameDecline => 'Not now';

  @override
  String callGameSent(String game) {
    return 'Invitation sent: $game';
  }

  @override
  String callGameContinue(String game) {
    return 'Continue $game';
  }

  @override
  String get callGameBackToCall => 'Back to call';

  @override
  String callGameOnCall(String name) {
    return 'On a call with $name';
  }

  @override
  String get callGameFailed => 'That didn\'t work. Try again.';

  @override
  String get callGameCancel => 'Cancel';

  @override
  String get youAccountSubtitle => 'Your verification and account status.';

  @override
  String get youStatusLabel => 'Account status';

  @override
  String get youStatusPartial => 'Partially verified';

  @override
  String get youStatusPartialNote =>
      'You can use Twinnin now. More verification options will be added later.';

  @override
  String get youStatusSetup => 'Not finished yet';

  @override
  String get youStatusSetupNote =>
      'Finish the steps below to start using Twinnin.';

  @override
  String get youComingLater => 'Coming later';

  @override
  String get youMoreInfo => 'More about this';

  @override
  String get youAboutTitle => 'About verification';

  @override
  String get youAboutBody =>
      'We keep things simple for now. We may add photo or identity verification in the future.';

  @override
  String get youProfileRowDetail =>
      'Name, photos, interests, preferences and comfort';

  @override
  String get youSettingsRowDetail => 'Notifications, language and region';

  @override
  String get youSignInRow => 'Sign-in';

  @override
  String get youSignInRowDetail => 'How you sign in, and sign out';

  @override
  String get youSignInExplain =>
      'You sign in with a one-time code sent to your email or phone, or with Google. Twinnin has no password to change.';

  @override
  String get youPrivacyCardRow => 'Privacy';

  @override
  String get youPrivacyCardDetail => 'Blocked accounts and your data';

  @override
  String get youDataRow => 'Your data';

  @override
  String get youHelpCardDetail => 'Get help, safety resources and contact us';

  @override
  String get welcomeAdultsBadge => '18+ Only';

  @override
  String get welcomeTagline => 'Play. Connect. Feel the Chemistry.';

  @override
  String get welcomeDescription =>
      'Meet someone through games, conversations and real connections.';

  @override
  String get welcomeCreateAccount => 'Create an account';

  @override
  String welcomeLegal(String terms, String privacy) {
    return 'By continuing, you agree to our $terms and acknowledge our $privacy.';
  }

  @override
  String get welcomeTerms => 'Terms of Service';

  @override
  String get welcomePrivacy => 'Privacy Policy';

  @override
  String get countryEyebrow => 'BEFORE WE BEGIN';

  @override
  String get countryTitle => 'Where do you live?';

  @override
  String get countryWhy =>
      'Your location helps us apply the right age requirements, safety resources and local rules.';

  @override
  String get countryContinue => 'Continue';

  @override
  String get countryField => 'Country';

  @override
  String get countrySelect => 'Select country';

  @override
  String get placeFieldCanada => 'Province or territory';

  @override
  String get placeFieldUs => 'State';

  @override
  String get placeFieldNone => 'Province / State';

  @override
  String get placeSelectCanada => 'Select province or territory';

  @override
  String get placeSelectUs => 'Select state';

  @override
  String get placeNeedsCountry => 'Choose a country first';

  @override
  String get placeSearch => 'Search';

  @override
  String get placeNoMatch => 'No matches';

  @override
  String get profileIdentityChoose => 'Choose one';

  @override
  String get discoverViewProfile => 'View profile';

  @override
  String discoverPhotoPosition(int position, int total) {
    return 'Photo $position of $total';
  }

  @override
  String get discoverFilters => 'Filters';

  @override
  String get discoverInterestsTitle => 'Interests';

  @override
  String discoverInCommon(String label) {
    return '$label, in common';
  }

  @override
  String discoverAboutTitle(String name) {
    return 'About $name';
  }

  @override
  String discoverPlayTitle(String name) {
    return 'Get to know $name through a game';
  }

  @override
  String get discoverPlayBody =>
      'Games built for two come first. Chat opens only if you both choose to keep talking.';

  @override
  String discoverPlayInvite(String name) {
    return 'Invite $name to play';
  }

  @override
  String discoverLikeName(String name) {
    return 'Like $name';
  }

  @override
  String discoverStoryEnd(String name) {
    return 'That\'s $name\'s profile.';
  }

  @override
  String get connectionsSectionConnected => 'CONNECTED';

  @override
  String get connectionsSectionMatches => 'MATCHES';

  @override
  String get safetyCentreTitle => 'Safety centre';

  @override
  String get safetyCentreDetail =>
      'Support lines, blocking, reporting and help';

  @override
  String get safetyCentreIntro =>
      'Everything here is free, and stays open to you whatever else is happening with your account.';

  @override
  String get safetyCentreGetHelp => 'Get help now';

  @override
  String get safetyCentrePeople => 'People';

  @override
  String get safetyCentreAccount => 'Your account';

  @override
  String get safetyCentreReportTitle => 'Report or block someone';

  @override
  String get safetyCentreReportHow =>
      'Open them in Connections and choose Safety, or use Safety inside a game.';

  @override
  String get accountApple => 'Continue with Apple';

  @override
  String get accountProviderNote =>
      'Signing in with Google or Apple confirms your email address. It does not confirm your age.';

  @override
  String get welcomeHeadlineLess => 'Less Swiping.';

  @override
  String get welcomeHeadlineMore => 'More Sparking.';

  @override
  String get profileOnboardTitle => 'Let’s make your first impression';

  @override
  String get profileOnboardWhy =>
      'Share a few details so people get to know you before you match and play together.';

  @override
  String get profileNamePrompt => 'What should we call you?';

  @override
  String get profileNameEnter => 'Enter your name';

  @override
  String get profileVibeLabel => 'Your vibe in one line';

  @override
  String get profileVibePrompt =>
      'A short line that shows your personality. Optional.';

  @override
  String get profileVibeHint => 'Tell us a bit about yourself…';

  @override
  String get profileStarterWeekend => 'My perfect weekend looks like…';

  @override
  String get profileStarterInto => 'I’m into…';

  @override
  String get profileStarterFindMe => 'You’ll find me…';

  @override
  String get profileIdentityPrompt =>
      'Used for matching and is not shown as a label.';

  @override
  String get profileVisibilityShown =>
      'Your name, your line and your photos are shown to people you match with.';

  @override
  String get profilePreviewLabel => 'How you’ll appear';

  @override
  String get profileContinue => 'Continue';

  @override
  String profileStepOf(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String interestsIntro(int min, int max) {
    return 'Pick a few ($min – $max) to show what you’re into.';
  }

  @override
  String interestsSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count interests selected',
      one: '1 interest selected',
      zero: 'No interests selected',
    );
    return '$_temp0';
  }

  @override
  String get youEditStoryCard => 'Edit your story';

  @override
  String get youEditStoryCardDetail =>
      'Photos, questions, about you and your Secret Spark';

  @override
  String get youSafetyPrivacyCard => 'Safety & privacy';

  @override
  String get youSafetyPrivacyCardDetail =>
      'Verification, blocked accounts, safety and your account';

  @override
  String get youMembershipCard => 'Membership & Connect Minutes';

  @override
  String get youMembershipCardDetail => 'Your plan and what\'s included';

  @override
  String get editStoryTitle => 'Edit your story';

  @override
  String get editStoryDone => 'Done';

  @override
  String get editStoryTabEdit => 'Build';

  @override
  String get editStoryTabPreview => 'Preview';

  @override
  String get editStoryPhotosTitle => 'Your Scenes';

  @override
  String get editStoryPhotosHint =>
      'Your first photo is your main photo. Your profile needs six.';

  @override
  String get editStoryQuestionsTitle => 'Your Moments';

  @override
  String get editStoryQuestionsHint =>
      'Answer in your own words. Your profile needs three answers.';

  @override
  String get editStoryAddAnswer => 'Add an answer';

  @override
  String get editStoryEditAnswers => 'Edit, reorder or remove answers';

  @override
  String get editStoryAboutTitle => 'About you';

  @override
  String get editStoryGroupIdentity => 'Identity & preferences';

  @override
  String get editStoryGroupLifestyle => 'Lifestyle & background';

  @override
  String get editStoryGroupDetails => 'Personal details';

  @override
  String get editStoryRowName => 'Name';

  @override
  String get editStoryRowAge => 'Age';

  @override
  String get editStoryAgeValue => 'From your date of birth';

  @override
  String get editStoryRowBio => 'About me';

  @override
  String get editStoryRowGender => 'Gender';

  @override
  String get editStoryRowPreferences => 'Dating preferences';

  @override
  String get editStoryRowComfort => 'Comfort level';

  @override
  String get editStoryRowInterests => 'Interests';

  @override
  String get editStoryRowDistance => 'Approximate distance';

  @override
  String get editStoryNotSet => 'Not set';

  @override
  String editStoryInterestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chosen',
      one: '1 chosen',
      zero: 'None chosen',
    );
    return '$_temp0';
  }

  @override
  String get editStoryShown => 'Shown on your story';

  @override
  String get editStoryPrivate => 'Private — used for matching';

  @override
  String get editStoryDistanceVisibility =>
      'Shown as a distance range, never a location. You can hide it.';

  @override
  String editStoryPreviewWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos waiting for review aren\'t shown here.',
      one: 'One photo waiting for review isn\'t shown here.',
    );
    return '$_temp0';
  }

  @override
  String get photoActionView => 'View photo';

  @override
  String get photoUpdateTitle => 'Update your photo?';

  @override
  String get photoUpdateBody =>
      'Choose how you\'d like to update your Chemistry Story.';

  @override
  String get photoUpdateCancel => 'Cancel';

  @override
  String get photoUpdateLastApproved =>
      'This is your only approved photo. Until another one is approved, your profile won\'t be shown in Discover.';

  @override
  String get safetyPrivacyTitle => 'Safety & privacy';

  @override
  String get safetyPrivacyVerification => 'Verification';

  @override
  String get safetyPrivacySafety => 'Safety';

  @override
  String get safetyPrivacyAccount => 'Account';

  @override
  String get membershipTitle => 'Membership & Connect Minutes';

  @override
  String get membershipPlanLabel => 'Your plan';

  @override
  String get membershipFree => 'Free';

  @override
  String get membershipActive => 'Membership active';

  @override
  String get membershipLoadFailed =>
      'We couldn\'t load your plan. Try again later.';

  @override
  String get membershipIncluded => 'Included for everyone';

  @override
  String get membershipGames => 'Compatibility games';

  @override
  String get membershipChat => 'Text chat after you both choose Keep Talking';

  @override
  String get membershipCalls => 'Voice and video calls with your connections';

  @override
  String get membershipPremium => 'Premium';

  @override
  String get membershipPremiumNote =>
      'One optional subscription. It isn\'t offered yet.';

  @override
  String get membershipMinutes => 'Connect Minutes';

  @override
  String get membershipMinutesNote =>
      'Your balance will appear here once they\'re available.';

  @override
  String get membershipNotYet => 'Not available yet';

  @override
  String requirementsPhotos(int count, int total) {
    return 'Photos: $count/$total';
  }

  @override
  String requirementsQuestions(int count, int total) {
    return 'Questions: $count/$total';
  }

  @override
  String get requirementsChecking => 'Checking your profile…';

  @override
  String get requirementsComplete => 'Your profile is complete.';

  @override
  String requirementsNeeded(int photos, int questions) {
    return 'Add $photos photos and answer $questions questions to finish your profile.';
  }

  @override
  String requirementsWaiting(int photos) {
    return 'Your photos count now. You\'ll appear in Discover once all $photos are approved.';
  }

  @override
  String requirementsHidden(int photos, int questions) {
    return 'Your profile is hidden from Discover until it has $photos approved photos and $questions answers.';
  }

  @override
  String requirementsPhotosStep(int count) {
    return 'Add $count photos to continue. You can change them any time.';
  }

  @override
  String photoUpdateRequired(int count) {
    return 'Your profile needs $count photos. Add a replacement to stay in Discover.';
  }

  @override
  String promptsRequired(int count) {
    return 'Your profile needs $count answers. Choose a replacement to stay in Discover.';
  }

  @override
  String get finishProfileTitle => 'Finish your profile';

  @override
  String get finishProfileAction => 'Finish your story';

  @override
  String get welcomeSupporting =>
      'Meet through games, discover your chemistry, and connect when it feels right.';

  @override
  String get authStartTitle => 'Start your story.';

  @override
  String get authStartSubtitle => 'Choose a secure way to continue.';

  @override
  String get authPhonePrivate =>
      'We text a code to verify it. Your number is never shown to other members.';

  @override
  String get authCodeTitle => 'Check your phone.';

  @override
  String get authCodePrivate =>
      'The code only confirms this number is yours. It is never shared.';

  @override
  String get authDobTitle => 'When’s your birthday?';

  @override
  String get storyOverviewTitle => 'Build your story.';

  @override
  String get storyOverviewBody =>
      'People discover you as a story: your photos, with your answers in between. Three parts, a few minutes.';

  @override
  String get storyOverviewScenes => 'Your Scenes';

  @override
  String get storyOverviewScenesBody =>
      'Six photos. The first is your opening scene.';

  @override
  String get storyOverviewMoments => 'Your Moments';

  @override
  String get storyOverviewMomentsBody =>
      'Three answers that give people something worth asking about.';

  @override
  String get storyOverviewPreview => 'Your Preview';

  @override
  String get storyOverviewPreviewBody =>
      'See your story exactly as others will.';

  @override
  String get storyOverviewStart => 'Start building';

  @override
  String get scenesTitle => 'Your Scenes';

  @override
  String get scenesIntro =>
      'Arrange the moments people discover. Your first photo is your opening scene.';

  @override
  String get scenesAdd => 'Add scene';

  @override
  String get scenesContinue => 'Continue building';

  @override
  String get editStoryLookingTitle => 'What You’re Looking For';

  @override
  String get editStoryLookingSummary =>
      'Who, how far, and your comfort level — private';

  @override
  String get editStoryOrderTitle => 'Story Order';

  @override
  String get editStoryOrderSummary => 'How people discover you, scene by scene';

  @override
  String get editStoryOrderBody =>
      'Your opening scene comes first, then your first answer, your second scene, your other two answers, and the rest of your scenes. Reorder your scenes and answers above to change it.';

  @override
  String get coverOpenStory => 'Open Story';

  @override
  String coverMoreInterests(int count) {
    return '+$count more';
  }

  @override
  String get sparkSheetTitle => 'Send a Spark?';

  @override
  String sparkSheetBody(String name) {
    return 'A Spark tells $name this caught your attention. It doesn’t open a chat — if you both spark, you’ll play together first.';
  }

  @override
  String get sparkSheetSend => 'Send Spark';

  @override
  String get sparkSheetCancel => 'Cancel';

  @override
  String get matchSparkedTitle => 'You both sparked.';

  @override
  String get matchSparkedBody => 'Now discover how you connect.';

  @override
  String get matchFirstGame => 'Choose your first game';

  @override
  String get matchNotNow => 'Not now';

  @override
  String get matchYourPhoto => 'Your photo';

  @override
  String matchTheirPhoto(String name) {
    return '$name’s photo';
  }

  @override
  String get playSectionChoose => 'Choose a game';

  @override
  String get duoYou => 'You';

  @override
  String get secretTeaserHeadline => 'A little more, shared by choice.';

  @override
  String get youPreviewStory => 'Preview story';

  @override
  String get discoverPassProfile => 'Pass on this profile';

  @override
  String get storyInTheirWords => 'In their words';

  @override
  String get storyFlowBothSpark => 'You both Spark';

  @override
  String get storyFlowPlay => 'Play together';

  @override
  String get storyFlowKeepTalking => 'Both choose Keep Talking';

  @override
  String get storyFlowChat => 'Chat unlocks';

  @override
  String storySharedInterest(String interest) {
    return 'You both enjoy $interest';
  }

  @override
  String get detailsRelationship => 'Relationship';

  @override
  String get detailsLifestyle => 'Lifestyle';

  @override
  String get detailsBackground => 'Background';

  @override
  String get detailGender => 'Gender identity';

  @override
  String get detailPronouns => 'Pronouns';

  @override
  String get detailOrientation => 'Orientation';

  @override
  String get detailInterestedIn => 'Interested in';

  @override
  String get detailIntent => 'Looking for';

  @override
  String get detailRelationshipStyle => 'Relationship style';

  @override
  String get detailChildren => 'Children';

  @override
  String get detailFamilyPlans => 'Want children';

  @override
  String get detailSmoking => 'Smoking';

  @override
  String get detailDrinking => 'Drinking';

  @override
  String get detailCannabis => 'Cannabis';

  @override
  String get detailHeight => 'Height';

  @override
  String get detailOccupation => 'Job / occupation';

  @override
  String get detailEducation => 'Education';

  @override
  String get detailReligion => 'Religion / beliefs';

  @override
  String get detailEthnicity => 'Ethnicity / heritage';

  @override
  String get detailHometown => 'Hometown';

  @override
  String get detailLanguages => 'Languages';

  @override
  String get detailAge => 'Age';

  @override
  String get detailAgeHelper => 'Based on your date of birth';

  @override
  String get detailSelfDescribeHint => 'Describe in your own words';

  @override
  String get detailGenderTooSoon =>
      'You can change your gender identity once every 90 days.';

  @override
  String get detailSaveFailed => 'That didn’t save. Please try again.';

  @override
  String get detailOccupationHint => 'For example, Teacher';

  @override
  String get detailHometownHint => 'A city or region — never an address';

  @override
  String get detailSensitiveNote => 'Private unless you choose to show it.';

  @override
  String get glanceTitle => 'At a glance';

  @override
  String get glanceTrans => 'Trans';

  @override
  String get requirementsIntent =>
      'Add what you’re looking for to appear in Discover.';

  @override
  String detailHeightCm(int cm) {
    return '$cm cm';
  }

  @override
  String detailHeightFtIn(int feet, int inches) {
    return '$feet ft $inches in';
  }

  @override
  String glanceFieldValue(String field, String value) {
    return '$field: $value';
  }

  @override
  String optPronouns(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'he_him': 'He/Him',
      'she_her': 'She/Her',
      'they_them': 'They/Them',
      'he_they': 'He/They',
      'she_they': 'She/They',
      'self_describe': 'Self-describe',
      'prefer_not_to_show': 'Prefer not to show',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optOrientation(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'straight': 'Straight',
      'gay': 'Gay',
      'lesbian': 'Lesbian',
      'bisexual': 'Bisexual',
      'pansexual': 'Pansexual',
      'asexual': 'Asexual',
      'queer': 'Queer',
      'self_describe': 'Self-describe',
      'prefer_not_to_say': 'Prefer not to say',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optIntent(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'long_term': 'Long-term relationship',
      'short_term': 'Short-term dating',
      'open_to_either': 'Open to either',
      'friends_first': 'Friendship / connection',
      'not_sure': 'Figuring it out',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optRelationshipStyle(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'monogamous': 'Monogamous',
      'non_monogamous': 'Non-monogamous',
      'open_relationship': 'Open relationship',
      'polyamorous': 'Polyamorous',
      'exploring': 'Exploring',
      'prefer_not_to_say': 'Prefer not to say',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optChildren(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'have': 'Have children',
      'dont_have': 'Don’t have children',
      'prefer_not_to_say': 'Prefer not to say',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optFamilyPlans(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'want': 'Want children',
      'dont_want': 'Don’t want children',
      'open': 'Open to it',
      'unsure': 'Unsure',
      'prefer_not_to_say': 'Prefer not to say',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optSmoking(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'never': 'Never',
      'occasionally': 'Occasionally',
      'socially': 'Socially',
      'regularly': 'Regularly',
      'trying_to_quit': 'Trying to quit',
      'prefer_not_to_say': 'Prefer not to say',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optDrinking(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'never': 'Never',
      'occasionally': 'Occasionally',
      'socially': 'Socially',
      'regularly': 'Regularly',
      'sober': 'Sober',
      'prefer_not_to_say': 'Prefer not to say',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optCannabis(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'never': 'Never',
      'occasionally': 'Occasionally',
      'socially': 'Socially',
      'regularly': 'Regularly',
      'prefer_not_to_say': 'Prefer not to say',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optEducation(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'high_school': 'High school',
      'college': 'College',
      'university': 'University',
      'graduate': 'Graduate degree',
      'trade': 'Trade / vocational',
      'other_education': 'Other',
      'prefer_not_to_say': 'Prefer not to say',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optReligion(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'agnostic': 'Agnostic',
      'atheist': 'Atheist',
      'buddhist': 'Buddhist',
      'christian': 'Christian',
      'hindu': 'Hindu',
      'jewish': 'Jewish',
      'muslim': 'Muslim',
      'sikh': 'Sikh',
      'spiritual': 'Spiritual',
      'self_describe': 'Self-describe',
      'prefer_not_to_say': 'Prefer not to say',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optEthnicity(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'black': 'Black',
      'east_asian': 'East Asian',
      'south_asian': 'South Asian',
      'southeast_asian': 'Southeast Asian',
      'hispanic_latino': 'Hispanic / Latino',
      'middle_eastern_north_african': 'Middle Eastern / North African',
      'indigenous': 'Indigenous',
      'pacific_islander': 'Pacific Islander',
      'white': 'White',
      'self_describe': 'Self-describe',
      'prefer_not_to_say': 'Prefer not to say',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optLanguage(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'en': 'English',
      'fr': 'French',
      'es': 'Spanish',
      'hi': 'Hindi',
      'pa': 'Punjabi',
      'zh': 'Mandarin',
      'yue': 'Cantonese',
      'ar': 'Arabic',
      'tl': 'Tagalog',
      'pt': 'Portuguese',
      'it': 'Italian',
      'de': 'German',
      'ur': 'Urdu',
      'vi': 'Vietnamese',
      'ko': 'Korean',
      'ja': 'Japanese',
      'ru': 'Russian',
      'fa': 'Persian',
      'ta': 'Tamil',
      'gu': 'Gujarati',
      'bn': 'Bengali',
      'pl': 'Polish',
      'uk': 'Ukrainian',
      'el': 'Greek',
      'tr': 'Turkish',
      'he': 'Hebrew',
      'asl': 'ASL',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String optInterestedIn(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'women': 'Women',
      'men': 'Men',
      'unspecified': 'Non-binary people',
      'everyone': 'Everyone',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get identityGenderqueer => 'Genderqueer';

  @override
  String get identityBigender => 'Bigender';

  @override
  String get detailGenderMatchingNote =>
      'Always used to decide who you see, shown or not.';

  @override
  String get profileDetailsTitle => 'Profile details';

  @override
  String get profileDetailsOpen => 'Open profile details';

  @override
  String get detailsEssentials => 'Essentials';

  @override
  String get privacyPrivate => 'Private';

  @override
  String get detailVisibility => 'Visibility';

  @override
  String get detailShowOnStory => 'Show on my story';

  @override
  String get detailKeepPrivate => 'Keep private';

  @override
  String get completeProfileTitle => 'Complete your essentials';

  @override
  String get completeProfileIntent => 'Add what you’re looking for';

  @override
  String get detailSelfNeeded =>
      'Add a few words to use Self-describe. Nothing was changed.';

  @override
  String get detailAgePublicNote => 'Shown with your name on your story.';

  @override
  String get detailPrivateAlways => 'Private — never shown on your story.';

  @override
  String profileEssentialsCount(int done, int total) {
    return 'Profile essentials $done/$total';
  }

  @override
  String get profileEssentialsComplete => 'Profile essentials complete';

  @override
  String profileEssentialsMissing(String fields) {
    return 'Still to add: $fields';
  }

  @override
  String get detailsAddMoreTitle => 'Add more about you';

  @override
  String get detailsAddMoreBody =>
      'Optional details can help people get to know you better.';

  @override
  String get detailsIdentity => 'Optional identity';

  @override
  String get statusVisible => 'Visible';

  @override
  String get statusMatchingOnly => 'Matching only';

  @override
  String get statusRecommended => 'Recommended';

  @override
  String get detailLocation => 'Approximate location';

  @override
  String get detailIntentPublicNote =>
      'Shown on your story whenever it’s set, so people know what you’re looking for.';

  @override
  String get detailMoreAboutGender => 'More about my gender';

  @override
  String get detailShowTrans => 'Show that I’m trans';

  @override
  String get detailShowTransHint =>
      'Optional and off unless you turn it on. Never used for matching, and never assumed from anything else.';

  @override
  String get detailSensitiveFirst =>
      'Optional, and private unless you choose to show it. You can change this any time.';

  @override
  String glanceSmoking(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'never': 'Non-smoker',
      'occasionally': 'Smokes occasionally',
      'socially': 'Social smoker',
      'regularly': 'Smoker',
      'trying_to_quit': 'Trying to quit smoking',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String glanceDrinking(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'never': 'Doesn’t drink',
      'occasionally': 'Drinks occasionally',
      'socially': 'Social drinker',
      'regularly': 'Drinks regularly',
      'sober': 'Sober',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String glanceCannabis(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'never': 'No cannabis',
      'occasionally': 'Cannabis occasionally',
      'socially': 'Cannabis socially',
      'regularly': 'Cannabis regularly',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String glanceChildren(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'have': 'Has children',
      'dont_have': 'No children',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String glanceFamilyPlans(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'want': 'Wants children',
      'dont_want': 'Doesn’t want children',
      'open': 'Open to children',
      'unsure': 'Unsure about children',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get essentialsGateTitle => 'Finish your profile essentials first';

  @override
  String get essentialsGateBody =>
      'You can send a Spark or use Play now once your profile essentials are complete.';

  @override
  String get essentialsGateAction => 'Complete my profile';

  @override
  String get essentialsGateLater => 'Not now';

  @override
  String profileSparkHeading(String spark) {
    return 'Create Your $spark Profile';
  }

  @override
  String get profileSparkWord => 'Spark';

  @override
  String get profileSparkIntro =>
      'A few quick details to help the right people connect with you.';

  @override
  String get profileGenderLabel => 'Your gender';

  @override
  String get profileGenderSelect => 'Select your gender';

  @override
  String get profileSparkLineTitle => 'Your Spark Line';

  @override
  String get profileSparkLineSub => 'One line that shows your vibe.';

  @override
  String get profileSparkAnswerHint => 'Finish the thought…';

  @override
  String get profileSparkOwnWords => 'In your own words';

  @override
  String get profileSparkChipWeekend => 'Perfect weekend';

  @override
  String get profileSparkChipOwn => 'Own words';

  @override
  String get profileSparkPrevious => 'Previous prompt';

  @override
  String get profileSparkNext => 'Next prompt';

  @override
  String get profileSparkPreview => 'Preview';

  @override
  String get profileSparkPreviewEmpty => 'Your Spark Line will appear here.';

  @override
  String get profileHubDatingPrefs => 'Dating Preferences';

  @override
  String get profileHubAccountSettings => 'Account Settings';

  @override
  String get profileHubEditStory => 'Edit Story';

  @override
  String get profileHubManage => 'Manage Your Profile';

  @override
  String get profileHubEditStoryDetail => 'Photos, Spark Line & prompts';

  @override
  String get profileHubDatingPrefsDetail => 'Who you want to meet';

  @override
  String get profileHubSafetyDetail => 'Manage your privacy and safety';

  @override
  String get profileHubAccountDetail =>
      'Personal details, notifications & account';

  @override
  String get profileHubSparkInvite => 'Add your Spark Line';

  @override
  String get profileHubPhotoMissing => 'Add a photo';

  @override
  String get datingPrefsIntroTitle => 'Find your kind of connection';

  @override
  String get datingPrefsIntroBody => 'Choose who you\'d like to meet.';

  @override
  String get datingPrefsWho => 'Who you\'re looking for';

  @override
  String get datingPrefsWhere => 'Location and distance';

  @override
  String get datingPrefsGames => 'Games';

  @override
  String get datingPrefsAgeRange => 'Age range';

  @override
  String datingPrefsAgeValue(int min, int max) {
    return '$min – $max';
  }

  @override
  String get datingPrefsDistance => 'Maximum distance';

  @override
  String get datingPrefsDistanceShown => 'Your distance is shown';

  @override
  String get datingPrefsDistanceHidden => 'Your distance is hidden';

  @override
  String get datingPrefsUnread => 'Couldn\'t load';

  @override
  String get accountSettingsProfile => 'Profile';

  @override
  String get accountSettingsApp => 'App';

  @override
  String get accountSettingsPersonal => 'Personal details';

  @override
  String get accountSettingsPersonalDetail =>
      'Gender, height, lifestyle and more';

  @override
  String get verifyTitle => 'Photo verification';

  @override
  String get verifyRowDetail => 'Verify your photos with a short video';

  @override
  String get verifyIntroTitle => 'Show it\'s really you';

  @override
  String get verifyIntroBody =>
      'Record a short guided video. A Twinnin reviewer compares it with your approved photos. If it matches, your profile shows Photo verified.';

  @override
  String get verifyWhatTitle => 'What happens to your video';

  @override
  String get verifyWhatBody =>
      'It\'s used to check that you\'re the person in your photos, and a member of the Twinnin team reviews it. Your photo and video are kept with your account until you withdraw: withdrawing deletes them.';

  @override
  String get verifyBiometricNote =>
      'Your face on video is sensitive personal information. We never use it for anything else unless you choose to below.';

  @override
  String get verifyWithdrawNote =>
      'You can withdraw at any time in Safety & privacy. Withdrawing removes Photo verified and deletes anything we still hold.';

  @override
  String get verifyConsentVideo => 'Use my video to verify this account';

  @override
  String get verifyConsentVideoNeeded => 'Needed to verify';

  @override
  String get verifyTrainingTitle => 'Help improve verification (optional)';

  @override
  String get verifyConsentTraining =>
      'Allow Twinnin to use my approved capture to improve its verification models';

  @override
  String get verifyTrainingBody =>
      'If you agree, your photo and video are marked as allowed for training and testing Twinnin\'s verification models, and kept separately and securely for that use. Saying no changes nothing about your verification.';

  @override
  String get verifyTrainingRetention =>
      'It\'s kept only for the period our approved retention policy sets, then deleted. You can withdraw at any time: we delete your captures and stop using them, but a model already trained on them can\'t forget what it learned.';

  @override
  String get verifyRewardNote =>
      'As a thank-you, contributing an approved capture earns one month of Premium, free. It doesn\'t renew.';

  @override
  String get verifyIntroShort =>
      'Record a short guided video to confirm you match your profile photos.';

  @override
  String get verifyRequired => 'Required';

  @override
  String get verifyHowItWorks => 'How verification works';

  @override
  String get verifyTrainingSection => 'Help build a safer Twinnin';

  @override
  String get verifyConsentTrainingShort =>
      'Allow my approved capture to help improve Twinnin verification';

  @override
  String get verifyTrainingOptional =>
      'Optional · Get 1 month Premium after an approved contribution';

  @override
  String get verifyHowDataUsed => 'How will my data be used?';

  @override
  String get verifyContinue => 'Continue';

  @override
  String get verifyPendingTitle => 'We\'re reviewing your video';

  @override
  String get verifyPendingBody =>
      'A reviewer will compare it with your photos soon. You don\'t need to stay on this screen.';

  @override
  String get verifyVerifiedTitle => 'Photo verified';

  @override
  String get verifyVerifiedBody =>
      'Your profile shows that your photos are of you. This says nothing about your age or identity.';

  @override
  String get verifyRejectedTitle => 'We couldn\'t verify you this time';

  @override
  String get verifyReasonFaceNotVisible => 'Your face wasn\'t clearly visible.';

  @override
  String get verifyReasonNotMatching => 'The video didn\'t match your photos.';

  @override
  String get verifyReasonPromptsNotFollowed => 'The prompts weren\'t followed.';

  @override
  String get verifyReasonPoorQuality => 'The video was too dark or blurry.';

  @override
  String get verifyReasonOther => 'Something else didn\'t work.';

  @override
  String get verifyTryAgain => 'Try again';

  @override
  String get verifyNotAvailableTitle => 'Not available yet';

  @override
  String get verifyNotAvailableBody =>
      'Photo verification isn\'t offered yet. Nothing is missing from your account.';

  @override
  String get verifyWithdrawVideo => 'Withdraw verification consent';

  @override
  String get verifyWithdrawTraining => 'Stop contributing to model training';

  @override
  String get verifyWithdrawHeadline => 'Withdraw your consent?';

  @override
  String get verifyWithdrawBody =>
      'We\'ll delete what we hold right away. You can verify again later.';

  @override
  String get verifyWithdrawAction => 'Withdraw';

  @override
  String get verifyWithdrawn => 'Your consent is withdrawn.';

  @override
  String get verifyRewardRedeem => 'Claim your free month of Premium';

  @override
  String verifyRewardRedeemed(String date) {
    return 'Premium is yours until $date.';
  }

  @override
  String get verifyFailed => 'Something went wrong. Try again.';

  @override
  String get verifyNoPhoto =>
      'Add an approved photo first, so there\'s something to compare with.';

  @override
  String get verifyTooMany =>
      'You\'ve tried several times today. Try again tomorrow.';

  @override
  String get capIntroTitle => 'A photo, then a short video';

  @override
  String get capIntroBody =>
      'First the camera takes a clear photo of you on its own, then a short video while you turn your head. Find good, even light in front of you and hold your phone at eye level.';

  @override
  String get capOpenCamera => 'Open camera';

  @override
  String get capFlip => 'Flip camera';

  @override
  String get capCameraFront => 'Front camera';

  @override
  String get capCameraBack => 'Back camera';

  @override
  String get capChooseCamera => 'Camera';

  @override
  String get capErrNoCamera => 'No camera was found on this device.';

  @override
  String get capErrDenied =>
      'Twinnin needs your permission to use the camera. Allow it, then try again.';

  @override
  String get capErrBlocked =>
      'Camera access is turned off for Twinnin. Turn it on in your device settings, then try again.';

  @override
  String get capErrInUse =>
      'Another app is using the camera. Close it, then try again.';

  @override
  String get capErrFailed => 'The camera couldn\'t start. Try again.';

  @override
  String get capErrTooLarge =>
      'The video was too large to send. Try again with a quicker take.';

  @override
  String get capRetry => 'Try again';

  @override
  String get capSelfieTitle => 'Step 1 of 2: your photo';

  @override
  String get capVideoTitle => 'Step 2 of 2: your video';

  @override
  String get capTooDark => 'Too dark: face a brighter, even light';

  @override
  String get capTooBright => 'Too bright: move out of direct light';

  @override
  String get capNoFace => 'Put your face in the oval';

  @override
  String get capMultipleFaces => 'Only you should be in the frame';

  @override
  String get capMoveCloser => 'Move closer';

  @override
  String get capMoveBack => 'Move back';

  @override
  String get capCentre => 'Centre your face';

  @override
  String get capLookStraight => 'Look straight at the camera';

  @override
  String get capOpenEyes => 'Keep your eyes open';

  @override
  String get capHold => 'Hold still…';

  @override
  String get capSelfieTaken => 'Photo taken';

  @override
  String get capSelfieNext =>
      'Next, a short video. Turn your head when asked, then come back to the centre.';

  @override
  String get capStartVideo => 'Start video';

  @override
  String get capTakePhoto => 'Take photo';

  @override
  String get capCalibrating => 'Look straight ahead and hold still';

  @override
  String get capTurnLeft => 'Turn your head left';

  @override
  String get capTurnRight => 'Turn your head right';

  @override
  String get capTiltUp => 'Tilt your head up';

  @override
  String get capTiltDown => 'Tilt your head down';

  @override
  String get capBackToCentre => 'Back to the centre';

  @override
  String get capLost => 'We lost your face: move back into the oval';

  @override
  String capStepOf(int n, int total) {
    return '$n of $total';
  }

  @override
  String get capManualHint =>
      'Automatic guidance isn\'t available on this device. Do each movement, then tap Done.';

  @override
  String get capManualDone => 'Done';

  @override
  String get capComplete => 'Capture complete — checking your video';

  @override
  String get capCompleteBody =>
      'A reviewer compares your photo and video with your profile photos. Finishing the movements doesn\'t verify your account on its own.';

  @override
  String get verifyKeptAllowed =>
      'Your photo and video are kept with your account, and you allow them for AI training.';

  @override
  String get verifyKeptNotAllowed =>
      'Your photo and video are kept with your account. They\'re not used for AI training.';

  @override
  String get verifyDevErase => 'Erase my photo and video (test)';

  @override
  String get verifyDevEraseHeadline => 'Erase your verification?';

  @override
  String get verifyDevEraseBody =>
      'This deletes your verification photo and video and resets your consents, so you can try again. Test builds only.';

  @override
  String get verifyDevEraseAction => 'Erase';

  @override
  String get verifyDevErased => 'Erased. You can verify again.';
}

/// The translations for English, as used in Canada (`en_CA`).
class L10nEnCa extends L10nEn {
  L10nEnCa() : super('en_CA');

  @override
  String get accountBody =>
      'We send a code to confirm it\'s a real way to reach you. This is separate from your age — neither one stands in for the other. Your account data is stored in Canada.';
}

/// The translations for English, as used in the United States (`en_US`).
class L10nEnUs extends L10nEn {
  L10nEnUs() : super('en_US');

  @override
  String get dobCheckedDetail =>
      'Where that\'s available. It never leaves us, and it\'s never shown to anyone else.';
}
