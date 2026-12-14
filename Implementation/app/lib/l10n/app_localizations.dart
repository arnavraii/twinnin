import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('en', 'CA'),
    Locale('en', 'US'),
    Locale('fr'),
    Locale('fr', 'CA'),
  ];

  /// Internal working wordmark only (CR-022). Not a branding decision — final logo, splash and store assets stay blocked pending CIPO + USPTO clearance (D-M2-37).
  ///
  /// In en, this message translates to:
  /// **'Twinnin'**
  String get appName;

  /// Sits beside the wordmark on the welcome screen so no one mistakes it for a decision (M3-Screen-Designs §2.1).
  ///
  /// In en, this message translates to:
  /// **'working mark'**
  String get workingMark;

  /// No description provided for @welcomeSignIn.
  ///
  /// In en, this message translates to:
  /// **'I already have an account'**
  String get welcomeSignIn;

  /// ON-08/ON-13 repurposed by CR-027. This IS the date-of-birth entry screen now. No mention of a scan, a camera or a face.
  ///
  /// In en, this message translates to:
  /// **'Let\'s confirm you\'re over 18'**
  String get dobHeadline;

  /// CR-027 UX amendment §2.2: must not imply that entering a date proves anything, or that it is a formality.
  ///
  /// In en, this message translates to:
  /// **'Twinnin is for adults. We ask for your date of birth, and we check it — entering a date is not a formality.'**
  String get dobBody;

  /// No description provided for @dobLabel.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get dobLabel;

  /// No description provided for @dobHintDay.
  ///
  /// In en, this message translates to:
  /// **'DD'**
  String get dobHintDay;

  /// No description provided for @dobHintMonth.
  ///
  /// In en, this message translates to:
  /// **'MM'**
  String get dobHintMonth;

  /// No description provided for @dobHintYear.
  ///
  /// In en, this message translates to:
  /// **'YYYY'**
  String get dobHintYear;

  /// No description provided for @dobContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get dobContinue;

  /// No description provided for @dobIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Enter a complete date to continue.'**
  String get dobIncomplete;

  /// The progressive-onboarding promise, made where the user is deciding whether to continue (M3 §2.2). Wording follows CR-027: eligibility, not verification.
  ///
  /// In en, this message translates to:
  /// **'Your profile stays private until you\'re eligible'**
  String get dobPrivacyClaim;

  /// No description provided for @dobPrivacyDetail.
  ///
  /// In en, this message translates to:
  /// **'No one can see you, like you or message you before then.'**
  String get dobPrivacyDetail;

  /// No description provided for @dobKeptClaim.
  ///
  /// In en, this message translates to:
  /// **'We keep your date of birth, not a scan of your face'**
  String get dobKeptClaim;

  /// No description provided for @dobKeptDetail.
  ///
  /// In en, this message translates to:
  /// **'Standard sign-up asks for a date and a way to reach you. Nothing else.'**
  String get dobKeptDetail;

  /// No description provided for @dobCheckedClaim.
  ///
  /// In en, this message translates to:
  /// **'We check it against what your device\'s app store already knows'**
  String get dobCheckedClaim;

  /// No description provided for @dobCheckedDetail.
  ///
  /// In en, this message translates to:
  /// **'Where that\'s available. It never leaves us, and it\'s never shown to anyone else.'**
  String get dobCheckedDetail;

  /// No description provided for @accountHeadline.
  ///
  /// In en, this message translates to:
  /// **'Where can we reach you?'**
  String get accountHeadline;

  /// FDD G2 / rule 64: five concepts, none implying another. The copy says so rather than leaving the user to assume.
  ///
  /// In en, this message translates to:
  /// **'We send a code to confirm it\'s a real way to reach you. This is separate from your age — neither one stands in for the other.'**
  String get accountBody;

  /// No description provided for @accountEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get accountEmailLabel;

  /// No description provided for @accountPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get accountPhoneLabel;

  /// No description provided for @accountSendCode.
  ///
  /// In en, this message translates to:
  /// **'Send me a code'**
  String get accountSendCode;

  /// No description provided for @accountOrDivider.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get accountOrDivider;

  /// No description provided for @accountGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get accountGoogle;

  /// No description provided for @accountGoogleNote.
  ///
  /// In en, this message translates to:
  /// **'Signing in with Google confirms your email address. It does not confirm your age.'**
  String get accountGoogleNote;

  /// No description provided for @accountCodeHeadline.
  ///
  /// In en, this message translates to:
  /// **'Enter the code'**
  String get accountCodeHeadline;

  /// ON account verification. Deliberately does NOT name a length: the project issues eight-digit codes and this string promised six. A sentence that names a length has to be kept in step with mailer_otp_length, and nothing enforces that.
  ///
  /// In en, this message translates to:
  /// **'We sent a code to {contact}.'**
  String accountCodeSentTo(String contact);

  /// The field label on the verification screen. It deliberately does NOT name a length: the one-time code's length is project configuration (6-10), the client accepts any of them, and this DEV project issues eight. The previous copy said 'Six-digit code' while the server sent eight digits.
  ///
  /// In en, this message translates to:
  /// **'Your code'**
  String get accountCodeLabel;

  /// No description provided for @accountCodeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get accountCodeConfirm;

  /// No description provided for @accountCodeResend.
  ///
  /// In en, this message translates to:
  /// **'Send it again'**
  String get accountCodeResend;

  /// No description provided for @accountCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'That code didn\'t match. Check it and try again.'**
  String get accountCodeInvalid;

  /// No description provided for @checkingHeadline.
  ///
  /// In en, this message translates to:
  /// **'One moment'**
  String get checkingHeadline;

  /// The eligibility evaluation is a SILENT server step (CR-027 UX amendment §2.1). It has no user-facing step of its own unless it returns additional_required, so this copy says nothing about what is being evaluated.
  ///
  /// In en, this message translates to:
  /// **'Setting up your account.'**
  String get checkingBody;

  /// ON-09. Severity 3, terminal. No retry loop, no waitlist (M0 §4.1).
  ///
  /// In en, this message translates to:
  /// **'You need to be 18 to use Twinnin'**
  String get under18Headline;

  /// No description provided for @under18Body.
  ///
  /// In en, this message translates to:
  /// **'Thanks for your interest. We\'ll remove the details you entered.'**
  String get under18Body;

  /// No description provided for @under18Footnote.
  ///
  /// In en, this message translates to:
  /// **'If you believe this is wrong, you can contact support.'**
  String get under18Footnote;

  /// The new severity-2 interstitial. Must NOT read as an accusation or as punishment, and must NOT state why it was triggered where the trigger was a report — disclosing that would identify the reporter and invite retaliation (CR-027 UX amendment §2.9).
  ///
  /// In en, this message translates to:
  /// **'We need one more step'**
  String get additionalHeadline;

  /// No description provided for @additionalBody.
  ///
  /// In en, this message translates to:
  /// **'Before you can carry on, we need to confirm a couple of things. It usually takes a few minutes.'**
  String get additionalBody;

  /// No description provided for @additionalContinue.
  ///
  /// In en, this message translates to:
  /// **'Show me what\'s needed'**
  String get additionalContinue;

  /// No description provided for @additionalLater.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get additionalLater;

  /// The verification-status surface. There is NO single verified badge (CR-027 UX amendment §2.6) — each concept is named and reported on its own terms.
  ///
  /// In en, this message translates to:
  /// **'Your account'**
  String get statusTitle;

  /// No description provided for @statusAgeEligible.
  ///
  /// In en, this message translates to:
  /// **'Age eligibility'**
  String get statusAgeEligible;

  /// No description provided for @statusAgeEligibleYes.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get statusAgeEligibleYes;

  /// No description provided for @statusAgeEligiblePending.
  ///
  /// In en, this message translates to:
  /// **'Not yet confirmed'**
  String get statusAgeEligiblePending;

  /// Age eligibility NEVER establishes identity (rule 64). The copy states it rather than leaving it to be inferred.
  ///
  /// In en, this message translates to:
  /// **'This is what lets you see and be seen. It doesn\'t say who you are.'**
  String get statusAgeEligibleNote;

  /// No description provided for @statusAccountVerified.
  ///
  /// In en, this message translates to:
  /// **'Contact details'**
  String get statusAccountVerified;

  /// No description provided for @statusAccountVerifiedYes.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get statusAccountVerifiedYes;

  /// No description provided for @statusAccountVerifiedNo.
  ///
  /// In en, this message translates to:
  /// **'Not confirmed'**
  String get statusAccountVerifiedNo;

  /// Never shown to other users as a trust signal (CR-027 UX amendment §2.6).
  ///
  /// In en, this message translates to:
  /// **'Only you can see this.'**
  String get statusAccountVerifiedNote;

  /// For photo and identity verification, which are absent from MVP. They must NOT render as 'unverified' — an unimplemented capability showing as a negative is a misleading trust signal, which in a dating product is a safety problem.
  ///
  /// In en, this message translates to:
  /// **'Not offered yet'**
  String get statusNotOffered;

  /// No description provided for @statusPhotoVerified.
  ///
  /// In en, this message translates to:
  /// **'Photo verification'**
  String get statusPhotoVerified;

  /// No description provided for @statusIdentityVerified.
  ///
  /// In en, this message translates to:
  /// **'Identity verification'**
  String get statusIdentityVerified;

  /// No description provided for @statusCapabilityNote.
  ///
  /// In en, this message translates to:
  /// **'We don\'t offer this yet. It isn\'t something you\'re missing.'**
  String get statusCapabilityNote;

  /// No description provided for @tabDiscover.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get tabDiscover;

  /// No description provided for @tabPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get tabPlay;

  /// No description provided for @tabConnections.
  ///
  /// In en, this message translates to:
  /// **'Connections'**
  String get tabConnections;

  /// No description provided for @tabYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get tabYou;

  /// No description provided for @gateHeadline.
  ///
  /// In en, this message translates to:
  /// **'Not quite yet'**
  String get gateHeadline;

  /// What an age-ineligible account sees in place of a root tab. The account is inert and invisible (rule 63); this is the client telling the user so, while the server is what actually enforces it.
  ///
  /// In en, this message translates to:
  /// **'Finish setting up and this opens up.'**
  String get gateBody;

  /// No description provided for @gateContinueSetup.
  ///
  /// In en, this message translates to:
  /// **'Finish setting up'**
  String get gateContinueSetup;

  /// No description provided for @errorOfflineHeadline.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline'**
  String get errorOfflineHeadline;

  /// No description provided for @errorOfflineBody.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get errorOfflineBody;

  /// No description provided for @errorUnavailableHeadline.
  ///
  /// In en, this message translates to:
  /// **'That didn\'t go through'**
  String get errorUnavailableHeadline;

  /// No description provided for @errorUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'Something on our side. Try again in a moment.'**
  String get errorUnavailableBody;

  /// No description provided for @errorRejectedHeadline.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t do that'**
  String get errorRejectedHeadline;

  /// No description provided for @errorRejectedBody.
  ///
  /// In en, this message translates to:
  /// **'Try again, or contact support if it keeps happening.'**
  String get errorRejectedBody;

  /// No description provided for @errorRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get errorRetry;

  /// Rule 37: under reduced motion, copy inherits the job motion was doing. Where full motion is evocative, reduced motion must be LITERAL — state the answers and the resulting state in words rather than describing the animation.
  ///
  /// In en, this message translates to:
  /// **'Both answers are shown at once.'**
  String get reducedMotionReveal;

  /// Semantic label for the back control. Absent from a severity-3 blocking interstitial by design (D-UX-09): that family has no dismiss, only the stated route.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// DS-01. Carries no negative treatment — no red, no error sound. Declining someone is content, not failure.
  ///
  /// In en, this message translates to:
  /// **'Pass'**
  String get discoverPass;

  /// No description provided for @discoverLike.
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get discoverLike;

  /// The wider, accent-filled action. Playing is the differentiator, so it is the primary action on this screen.
  ///
  /// In en, this message translates to:
  /// **'Invite to play'**
  String get discoverInvite;

  /// DS-06. A quiet room, not a broken screen. Never an error tone.
  ///
  /// In en, this message translates to:
  /// **'We are widening the search'**
  String get discoverEmptyHeadline;

  /// No description provided for @discoverEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Nobody within your usual distance just yet, so we are looking further out. We will keep going — check back soon.'**
  String get discoverEmptyBody;

  /// No description provided for @discoverAdjustPreferences.
  ///
  /// In en, this message translates to:
  /// **'Adjust preferences'**
  String get discoverAdjustPreferences;

  /// Band key distance.under_5km. A BAND, never a number — the client is never sent a distance (rule 43).
  ///
  /// In en, this message translates to:
  /// **'Nearby'**
  String get distanceUnder5;

  /// No description provided for @distance5to10.
  ///
  /// In en, this message translates to:
  /// **'A short trip away'**
  String get distance5to10;

  /// No description provided for @distance10to25.
  ///
  /// In en, this message translates to:
  /// **'Across town'**
  String get distance10to25;

  /// No description provided for @distance25to50.
  ///
  /// In en, this message translates to:
  /// **'Further out'**
  String get distance25to50;

  /// No description provided for @distanceOver50.
  ///
  /// In en, this message translates to:
  /// **'A long way away'**
  String get distanceOver50;

  /// Rendered for a null band. Deliberately empty: null covers both 'unknown' and 'they hid it' (D-M5-10), and showing different copy for each would turn a privacy control into a visible signal.
  ///
  /// In en, this message translates to:
  /// **''**
  String get distanceUnknown;

  /// The match moment. A match grants PLAY, not chat — the copy must not promise messaging (CN-03, FDD B3).
  ///
  /// In en, this message translates to:
  /// **'You matched'**
  String get matchHeadline;

  /// No description provided for @matchBody.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to play too.'**
  String matchBody(String name);

  /// No description provided for @matchPlayNow.
  ///
  /// In en, this message translates to:
  /// **'Play now'**
  String get matchPlayNow;

  /// No description provided for @matchKeepLooking.
  ///
  /// In en, this message translates to:
  /// **'Keep looking'**
  String get matchKeepLooking;

  /// Rule 15: comfort is a ceiling, never a starting level. Every new pairing starts at Icebreaker.
  ///
  /// In en, this message translates to:
  /// **'You\'ll start at Icebreaker.'**
  String get matchCeilingNote;

  /// No description provided for @connectionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Connections'**
  String get connectionsTitle;

  /// No description provided for @connectionsEmptyHeadline.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get connectionsEmptyHeadline;

  /// No description provided for @connectionsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Matches show up here. Play a game to turn one into a connection.'**
  String get connectionsEmptyBody;

  /// CN-03. A matched-not-connected row shows a Play pill IN PLACE OF a message preview, because there is no conversation yet. The visual difference states the capability difference.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get connectionsMatchedNotConnected;

  /// No description provided for @connectionsPlayToUnlock.
  ///
  /// In en, this message translates to:
  /// **'Play a game to start talking'**
  String get connectionsPlayToUnlock;

  /// No description provided for @prefsTitle.
  ///
  /// In en, this message translates to:
  /// **'Who you\'d like to meet'**
  String get prefsTitle;

  /// No description provided for @prefsAgeRange.
  ///
  /// In en, this message translates to:
  /// **'Age range'**
  String get prefsAgeRange;

  /// No description provided for @prefsDistance.
  ///
  /// In en, this message translates to:
  /// **'Maximum distance'**
  String get prefsDistance;

  /// No description provided for @prefsDistanceValue.
  ///
  /// In en, this message translates to:
  /// **'{km} km'**
  String prefsDistanceValue(int km);

  /// No description provided for @prefsHideDistance.
  ///
  /// In en, this message translates to:
  /// **'Hide my distance'**
  String get prefsHideDistance;

  /// D-M5-10. The second sentence is load-bearing: a privacy control whose cost is unclear is one people switch off. It states plainly that there is no cost.
  ///
  /// In en, this message translates to:
  /// **'Others won\'t see how far away you are. You\'ll still appear in their results — this doesn\'t reduce who can find you.'**
  String get prefsHideDistanceNote;

  /// No description provided for @prefsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get prefsSave;

  /// The game stage's back control. A chevron plus this label — the control is never an unlabelled glyph.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get gameLeave;

  /// The safety control, reachable from every game surface (FDD 7).
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get gameSafety;

  /// The round indicator in the stage chrome. Positional, never 'Round n of total': there is no round quota in the schema and printing one would invent a target the server does not have.
  ///
  /// In en, this message translates to:
  /// **'Round {n}'**
  String gameRound(int n);

  /// Appears after 20 s of waiting (10 s under reduced motion). Informational, never impatient, and NOT a progress indicator — we cannot know how long another person will take (M2 §3.2).
  ///
  /// In en, this message translates to:
  /// **'Still thinking…'**
  String get gameStillThinking;

  /// The live waiting beat. Carries presence, never progress or elapsed time: a duration on a private decision leaks it (rule 29).
  ///
  /// In en, this message translates to:
  /// **'Waiting for {name}'**
  String gameWaitingFor(String name);

  /// Shown ON THE GAME STAGE when a committed answer did not reach the server. States only that it did not go through: never a status code, never a server detail, and never anything about the other participant — a failure line that varied with their state would be a side channel (rule 78).
  ///
  /// In en, this message translates to:
  /// **'That didn\'t go through.'**
  String get gameAnswerNotSent;

  /// Re-sends the SAME option the player already chose. Never a different one, and safe to press more than once: app.submit_answer treats a duplicate delivery as a no-op, so a retry creates no second answer and no duplicate evidence.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get gameAnswerTryAgain;

  /// The second line of the stage failure state. The point of it is that nothing was taken away: the choice is still local, still theirs, and still the one that will be sent. Not an apology and not an instruction.
  ///
  /// In en, this message translates to:
  /// **'Your choice is still where you put it.'**
  String get gameAnswerStillYours;

  /// A quiet wait while the server is asked where this person is in building their profile. No progress indicator: the duration is unknown and inventing one would be a lie.
  ///
  /// In en, this message translates to:
  /// **'One moment.'**
  String get profileFlowLoading;

  /// Shown for the moment between the profile being enough and the app opening.
  ///
  /// In en, this message translates to:
  /// **'That is everything.'**
  String get profileFlowReady;

  /// A failure during profile building, surfaced on the screen it happened on — the same principle as CR-037 for the game stage.
  ///
  /// In en, this message translates to:
  /// **'That did not go through. Try again.'**
  String get profileFlowFailed;

  /// The profile media screen.
  ///
  /// In en, this message translates to:
  /// **'Your photos'**
  String get photosTitle;

  /// Photo rules, said before upload (CR-071, 2026-12-05). TRUE IN EVERY ENVIRONMENT: it never says whether a person checks before a photo is visible (DEV publishes on upload; elsewhere a person still checks). Deliberately NOT called verification (rule 64).
  ///
  /// In en, this message translates to:
  /// **'Keep it you: no nudity and no one else\'s photos. Photos that break the rules are taken down.'**
  String get photosWhy;

  /// Empty state. A statement, not an instruction — the add control below says what to do.
  ///
  /// In en, this message translates to:
  /// **'No photos yet.'**
  String get photosEmpty;

  /// Opens the system picker. Hidden entirely where the platform has none (rule 72).
  ///
  /// In en, this message translates to:
  /// **'Add a photo'**
  String get photosAdd;

  /// The owner takes their own photo down. Distinct from a rejection: who decided is the difference.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get photosRemove;

  /// Leaves the screen. Available once something is uploaded, even while it waits — holding somebody here until a reviewer reaches them would make our queue their problem.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get photosDone;

  /// Pending. Said as waiting, not as failing: nothing is wrong with the photo.
  ///
  /// In en, this message translates to:
  /// **'Waiting for review'**
  String get photosStateWaiting;

  /// Approved. Phrased as the consequence the person cares about rather than as our internal state name.
  ///
  /// In en, this message translates to:
  /// **'Visible to others'**
  String get photosStateApproved;

  /// Rejected. Plain, and not punitive — no red, no glyph, no judgement of the person.
  ///
  /// In en, this message translates to:
  /// **'Not accepted'**
  String get photosStateRejected;

  /// The owner took it down.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get photosStateRemoved;

  /// How many are with a reviewer.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One photo is waiting for review.} other{{count} photos are waiting for review.}}'**
  String photosWaitingCount(int count);

  /// THE HONEST SENTENCE. Somebody who uploaded a photo and moved on should know they are not discoverable yet, and why — rather than wondering why nobody is seeing them.
  ///
  /// In en, this message translates to:
  /// **'Until one is approved, your profile will not be shown to anyone.'**
  String get photosNoneApprovedYet;

  /// The accessible description of one photo. The status is carried visually by a line of text beside the image; this makes it a single sentence for a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Photo {position}. {status}.'**
  String photosA11yItem(int position, String status);

  /// PB, under a photo waiting for review (owner copy, 2026-12-04). A FACT about who can see it: own photos are served to their owner only until a human approves them (app.servable_media).
  ///
  /// In en, this message translates to:
  /// **'Only you can see this photo until it\'s approved.'**
  String get photosOnlyYou;

  /// PB, replaces a photo that is waiting for review or was not approved (owner copy, 2026-12-04). The original stays until the new photo has uploaded; the new one is reviewed on its own.
  ///
  /// In en, this message translates to:
  /// **'Replace Photo'**
  String get photosReplace;

  /// PB onboarding, under a photo just uploaded (owner, 2026-12-04: remove review friction). A fact about the upload only — it must never imply the photo is visible to others; review status lives in My Photos.
  ///
  /// In en, this message translates to:
  /// **'Photo added'**
  String get photosAdded;

  /// AC-03 My Photos title (owner, 2026-12-04). Two-tone: the last word is gold.
  ///
  /// In en, this message translates to:
  /// **'Your Scenes'**
  String get myPhotosTitle;

  /// How many of the allowed photos are used. Both numbers come from the screen; the maximum is the server's limit, never a claim about the catalogue.
  ///
  /// In en, this message translates to:
  /// **'{count} of {max}'**
  String myPhotosCount(int count, int max);

  /// The label on the first photo: the one people see first once it is approved.
  ///
  /// In en, this message translates to:
  /// **'Opening scene'**
  String get myPhotosMain;

  /// Small indicator on a photo waiting for review (owner, 2026-12-04: small indicators, no large message). Never red.
  ///
  /// In en, this message translates to:
  /// **'Pending review'**
  String get myPhotosChipPending;

  /// Small indicator on a photo a reviewer did not approve. Never red.
  ///
  /// In en, this message translates to:
  /// **'Not approved'**
  String get myPhotosChipRejected;

  /// Under the grid. The drag has a non-gesture equivalent in each photo's sheet (Move earlier / later, Make main photo).
  ///
  /// In en, this message translates to:
  /// **'Hold and drag to reorder. Your opening scene is the first one people see.'**
  String get myPhotosHint;

  /// Photo sheet action. Order is never approval: a waiting photo becomes the main photo for others only once approved.
  ///
  /// In en, this message translates to:
  /// **'Set as opening scene'**
  String get myPhotosMakeMain;

  /// Photo sheet action: one place earlier (the non-gesture equivalent of dragging).
  ///
  /// In en, this message translates to:
  /// **'Move earlier'**
  String get myPhotosMoveEarlier;

  /// Photo sheet action: one place later.
  ///
  /// In en, this message translates to:
  /// **'Move later'**
  String get myPhotosMoveLater;

  /// Photo sheet, a WAITING photo in first place. True by construction: others are served approved photos only, in order.
  ///
  /// In en, this message translates to:
  /// **'It becomes your main photo for others once it\'s approved. Until then, they see your first approved photo.'**
  String get myPhotosMainPendingNote;

  /// After a reorder the server refused; the real order was read back.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t save the new order. Your photos are shown as they are.'**
  String get myPhotosOrderFailed;

  /// Accessibility hint on a photo tile: opens its sheet with details and actions.
  ///
  /// In en, this message translates to:
  /// **'Open photo {position}'**
  String myPhotosOpen(int position);

  /// You tab row: opens the profile prompts editor (owner, 2026-12-04).
  ///
  /// In en, this message translates to:
  /// **'Profile prompts'**
  String get youPromptsRow;

  /// You tab row detail.
  ///
  /// In en, this message translates to:
  /// **'Answer up to three questions'**
  String get youPromptsDetail;

  /// Profile prompts editor title. Two-tone: the last word is gold.
  ///
  /// In en, this message translates to:
  /// **'Choose your moments.'**
  String get promptsTitle;

  /// Profile prompts editor intro. True: answers are shown in the Discover profile story.
  ///
  /// In en, this message translates to:
  /// **'Pick up to three questions. Your answers appear on your profile.'**
  String get promptsIntro;

  /// An empty prompt slot / the question picker title.
  ///
  /// In en, this message translates to:
  /// **'Choose a question'**
  String get promptsChoose;

  /// Hint in the answer field.
  ///
  /// In en, this message translates to:
  /// **'Your answer'**
  String get promptsAnswerHint;

  /// Action on a filled slot: pick a different question (the answer text is kept).
  ///
  /// In en, this message translates to:
  /// **'Change question'**
  String get promptsChange;

  /// Action on a filled slot: removes this prompt.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get promptsRemove;

  /// Saves the prompts.
  ///
  /// In en, this message translates to:
  /// **'Add to my story'**
  String get promptsSave;

  /// After a successful save.
  ///
  /// In en, this message translates to:
  /// **'Saved. Your answers are on your profile.'**
  String get promptsSaved;

  /// After a refused save.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t save your prompts. Please try again.'**
  String get promptsSaveFailed;

  /// Chemistry Stories chapter marker (README §3.2).
  ///
  /// In en, this message translates to:
  /// **'First Impression'**
  String get storyChapterFirst;

  /// Chapter marker.
  ///
  /// In en, this message translates to:
  /// **'Beyond the Photo'**
  String get storyChapterBeyond;

  /// Chapter marker.
  ///
  /// In en, this message translates to:
  /// **'Let\'s Connect'**
  String get storyChapterConnect;

  /// Accessibility label of the thin gold progress line.
  ///
  /// In en, this message translates to:
  /// **'Story progress'**
  String get storyProgress;

  /// The Spark control on a photo or an answer: expresses interest through the EXISTING Like (never unlocks chat).
  ///
  /// In en, this message translates to:
  /// **'Spark'**
  String get sparkSend;

  /// Accessibility label of a Spark control.
  ///
  /// In en, this message translates to:
  /// **'Send {name} a Spark'**
  String sparkSendTo(String name);

  /// Bottom bar: pass to the next profile.
  ///
  /// In en, this message translates to:
  /// **'Pass'**
  String get sparkPass;

  /// The Chemistry Invitation at the end of the story. Never names a count of games (rule 34).
  ///
  /// In en, this message translates to:
  /// **'Start with a game, {name}'**
  String sparkInviteTitle(String name);

  /// Invitation body: the approved flow stated truthfully (mutual interest -> game -> private Keep Talking -> chat).
  ///
  /// In en, this message translates to:
  /// **'Send a Spark with an invitation to play. If you both spark, you play a game built for two — chat opens only if you both choose to keep talking.'**
  String get sparkInviteBody;

  /// Invitation action: the existing invite-to-play decision (a like with play intent).
  ///
  /// In en, this message translates to:
  /// **'Spark and invite to play'**
  String get sparkInviteAction;

  /// Locked teaser in Discover: shows NO image and nothing derived from one.
  ///
  /// In en, this message translates to:
  /// **'Secret Spark'**
  String get secretTeaserTitle;

  /// Teaser body: neutral, never coercive; sharing is the owner's choice after chat unlock.
  ///
  /// In en, this message translates to:
  /// **'{name} keeps one photo private. They can choose to share it with you after you\'re both talking.'**
  String secretTeaserBody(String name);

  /// Preview only: on a photo that others cannot see yet.
  ///
  /// In en, this message translates to:
  /// **'Pending review — only you can see this'**
  String get storyPreviewPending;

  /// Preview screen label (the person's own story as others will see it once approved).
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get storyPreviewTitle;

  /// Build Your Story / Edit Story title. Two-tone: last word gold.
  ///
  /// In en, this message translates to:
  /// **'Your story'**
  String get storyTitle;

  /// Recommendation only; NO new mandatory minimum (README §2).
  ///
  /// In en, this message translates to:
  /// **'Your photos and answers alternate on your profile. We suggest 4 photos and 3 answers — nothing here is required.'**
  String get storyIntro;

  /// Editor section showing the canonical order.
  ///
  /// In en, this message translates to:
  /// **'Story order'**
  String get storyOrderTitle;

  /// A photo slot in the story order.
  ///
  /// In en, this message translates to:
  /// **'Photo {n}'**
  String storyPhotoSlot(int n);

  /// A question slot in the story order.
  ///
  /// In en, this message translates to:
  /// **'Question {n}'**
  String storyQuestionSlot(int n);

  /// An empty photo slot (skipped on the profile).
  ///
  /// In en, this message translates to:
  /// **'No photo here yet'**
  String get storyEmptyPhotoSlot;

  /// An empty question slot (skipped on the profile).
  ///
  /// In en, this message translates to:
  /// **'No answer here yet'**
  String get storyEmptyQuestionSlot;

  /// Opens My Photos (add, replace, remove, reorder).
  ///
  /// In en, this message translates to:
  /// **'Edit photos'**
  String get storyEditPhotos;

  /// Opens the answers editor (pick, write, reorder, remove).
  ///
  /// In en, this message translates to:
  /// **'Edit answers'**
  String get storyEditAnswers;

  /// Opens the preview.
  ///
  /// In en, this message translates to:
  /// **'Preview my story'**
  String get storyPreview;

  /// You -> Edit Profile -> Edit Story (README §4.7).
  ///
  /// In en, this message translates to:
  /// **'Edit story'**
  String get storyEditRow;

  /// Detail of the Edit story row.
  ///
  /// In en, this message translates to:
  /// **'Photos, answers and your Secret Spark'**
  String get storyEditRowDetail;

  /// Onboarding action from Build Your Story (optional step).
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get storyContinue;

  /// Owner section title.
  ///
  /// In en, this message translates to:
  /// **'Secret Spark'**
  String get secretTitle;

  /// Owner explanation. Never promises screenshot-proof media.
  ///
  /// In en, this message translates to:
  /// **'One optional private photo — flirty, never explicit. Nobody sees it unless you share it with a connection after you\'re both talking. You can stop sharing any time.'**
  String get secretIntro;

  /// Owner: the non-explicit policy (CR-071, 2026-12-05). True in every environment: it does not say whether a person checks before it can be shared.
  ///
  /// In en, this message translates to:
  /// **'The usual photo rules apply: no nudity or sexual content. A photo that breaks them is taken down.'**
  String get secretRules;

  /// Owner action.
  ///
  /// In en, this message translates to:
  /// **'Add a Secret Spark'**
  String get secretAdd;

  /// Owner action. A replacement starts with no shares.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get secretReplace;

  /// Owner action. Removes the image and every share.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get secretRemove;

  /// Owner status.
  ///
  /// In en, this message translates to:
  /// **'Waiting for review'**
  String get secretStatePending;

  /// Owner status.
  ///
  /// In en, this message translates to:
  /// **'Approved — ready to share'**
  String get secretStateApproved;

  /// Owner status; neutral, never red.
  ///
  /// In en, this message translates to:
  /// **'Not approved. Replace or remove it.'**
  String get secretStateRejected;

  /// List heading of current shares.
  ///
  /// In en, this message translates to:
  /// **'Shared with'**
  String get secretSharedWith;

  /// No current shares.
  ///
  /// In en, this message translates to:
  /// **'Not shared with anyone.'**
  String get secretNotShared;

  /// Withdraws one share.
  ///
  /// In en, this message translates to:
  /// **'Stop sharing'**
  String get secretStopSharing;

  /// Heading over connections to share with.
  ///
  /// In en, this message translates to:
  /// **'Share with a connection'**
  String get secretShareTitle;

  /// Shares with one connection.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get secretShare;

  /// Shown while not approved.
  ///
  /// In en, this message translates to:
  /// **'You can share it once it\'s approved.'**
  String get secretShareNeedsApproval;

  /// A refused share; never why.
  ///
  /// In en, this message translates to:
  /// **'That connection can\'t receive it right now.'**
  String get secretShareFailed;

  /// Realistic screenshot-deterrence limits (README §5.3).
  ///
  /// In en, this message translates to:
  /// **'Shared photos can still be photographed or screenshotted by the other person. Share only what you\'re comfortable with.'**
  String get secretLimits;

  /// Connection screen row, only when shared with me.
  ///
  /// In en, this message translates to:
  /// **'View their Secret Spark'**
  String get secretViewRow;

  /// Detail of the view row.
  ///
  /// In en, this message translates to:
  /// **'Shared privately with you'**
  String get secretViewRowDetail;

  /// Connection screen row for the owner.
  ///
  /// In en, this message translates to:
  /// **'Share my Secret Spark'**
  String get secretShareRow;

  /// Detail of the share row.
  ///
  /// In en, this message translates to:
  /// **'Only this connection will see it. You can stop any time.'**
  String get secretShareRowDetail;

  /// Connection screen row when already shared.
  ///
  /// In en, this message translates to:
  /// **'Stop sharing my Secret Spark'**
  String get secretUnshareRow;

  /// Viewer caption; no claims about screenshot prevention.
  ///
  /// In en, this message translates to:
  /// **'{name} shared this with you privately. Please respect that trust.'**
  String secretViewerNote(String name);

  /// One answer for every refusal (unshared, revoked, closed chat...).
  ///
  /// In en, this message translates to:
  /// **'This photo isn\'t available.'**
  String get secretViewUnavailable;

  /// A stale save refused by the server (0127).
  ///
  /// In en, this message translates to:
  /// **'Your answers were changed on another device. Close and reopen to see the latest.'**
  String get promptsStale;

  /// Reorder an answer up.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get promptsMoveUp;

  /// Reorder an answer down.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get promptsMoveDown;

  /// PB, under a photo a reviewer did not approve. Never red, never a failure of the person; the reviewer's reason is not shown.
  ///
  /// In en, this message translates to:
  /// **'This photo wasn\'t approved, so nobody else can see it. You can replace it with another.'**
  String get photosRejectedNote;

  /// PB, under an approved photo.
  ///
  /// In en, this message translates to:
  /// **'Approved. People who are shown your profile can see this photo.'**
  String get photosApprovedNote;

  /// PB, after a replacement did not happen (upload failed or the photo changed meanwhile). The original is untouched — say so.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t replace that photo. Your original photo is still there.'**
  String get photosReplaceFailed;

  /// The interest picker, over the 84-tag taxonomy frozen at M1.
  ///
  /// In en, this message translates to:
  /// **'What are you into?'**
  String get interestsTitle;

  /// Always visible, so somebody who has reached the maximum learns it from this line rather than from a tap that appeared to do nothing. M1 §3 sets the bound at 3-10.
  ///
  /// In en, this message translates to:
  /// **'{count} chosen. Pick between {min} and {max}.'**
  String interestsCount(int count, int min, int max);

  /// Commits the selection.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get interestsSave;

  /// The accessible name of a selected tag. The visual state is carried by weight and ink, which a screen-reader user cannot see, so it is said in words.
  ///
  /// In en, this message translates to:
  /// **'{label}, chosen'**
  String interestsChosen(String label);

  /// Why a tag cannot currently be added. Said rather than left as an unexplained non-response.
  ///
  /// In en, this message translates to:
  /// **'{label}, unavailable — you have picked the maximum'**
  String interestsAtMaximum(String label);

  /// Marks a tag whose reviewed fr-CA label does not exist yet, shown ONLY when the app is running in French. A French speaker should be able to tell an untranslated label from our idea of French (rule 9); M1 §5 requires all 84 reviewed before a French-requiring jurisdiction reaches public.
  ///
  /// In en, this message translates to:
  /// **'(EN)'**
  String get interestsUntranslated;

  /// The profile-building screen. Not 'Create your profile': the person is describing themselves, not filling in a record.
  ///
  /// In en, this message translates to:
  /// **'About you'**
  String get profileTitle;

  /// Why the profile matters, said in terms of what actually happens next rather than in terms of completeness.
  ///
  /// In en, this message translates to:
  /// **'This is what someone sees before they decide to play a game with you.'**
  String get profileWhy;

  /// Display name field label.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get profileNameLabel;

  /// Deliberately not 'first name': people choose what they go by, and a dating product should not insist on a legal-looking one.
  ///
  /// In en, this message translates to:
  /// **'What you want to be called'**
  String get profileNameHint;

  /// Bio field label. Singular: one line is enough, and asking for a paragraph produces worse writing.
  ///
  /// In en, this message translates to:
  /// **'A line about you'**
  String get profileBioLabel;

  /// The bio is not required. Said rather than implied.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get profileBioHint;

  /// Gender identity. Phrased as the person's own description rather than as a category being assigned to them (M0 decision D-a). Trans visibility is NEVER folded under this list (F2, rejected at M1).
  ///
  /// In en, this message translates to:
  /// **'How you describe your gender'**
  String get profileIdentityLabel;

  /// Shown only when self-describe is chosen.
  ///
  /// In en, this message translates to:
  /// **'In your own words'**
  String get profileSelfDescribeHint;

  /// What is visible to whom, stated where the data is entered rather than in a privacy policy. The hidden matching category (M0 10.1) is never mentioned because it is never exposed to anyone, including its owner.
  ///
  /// In en, this message translates to:
  /// **'Your name, your line and your photos are shown to people you match with. Your gender is used for matching and is not shown as a label.'**
  String get profileVisibility;

  /// Commits the profile.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get profileSave;

  /// Gender identity option (M0 D-a).
  ///
  /// In en, this message translates to:
  /// **'Woman'**
  String get identityWoman;

  /// Gender identity option.
  ///
  /// In en, this message translates to:
  /// **'Man'**
  String get identityMan;

  /// Gender identity option.
  ///
  /// In en, this message translates to:
  /// **'Non-binary'**
  String get identityNonBinary;

  /// Gender identity option.
  ///
  /// In en, this message translates to:
  /// **'Agender'**
  String get identityAgender;

  /// Gender identity option.
  ///
  /// In en, this message translates to:
  /// **'Genderfluid'**
  String get identityGenderfluid;

  /// Gender identity option. Capitalised as the term is normally written; it is an Indigenous term and is not lower-cased to match the others.
  ///
  /// In en, this message translates to:
  /// **'Two-Spirit'**
  String get identityTwoSpirit;

  /// Opens a free-text field. Paired with a hidden matching category derived server-side (M0 10.1).
  ///
  /// In en, this message translates to:
  /// **'I\'ll describe it myself'**
  String get identitySelfDescribe;

  /// A real answer, not an absence. Someone choosing it still takes part in matching.
  ///
  /// In en, this message translates to:
  /// **'Prefer not to say'**
  String get identityPreferNotToSay;

  /// Country step. Two countries, so people do not scroll sixty-four places to find their own.
  ///
  /// In en, this message translates to:
  /// **'Canada'**
  String get jurisdictionCanada;

  /// Country step.
  ///
  /// In en, this message translates to:
  /// **'United States'**
  String get jurisdictionUnitedStates;

  /// Registration is not open there. NOT an error treatment: a closed jurisdiction is the product working as designed (release is per-jurisdiction and gated), and a severity surface would tell the person they had done something wrong.
  ///
  /// In en, this message translates to:
  /// **'We are not open in {place} yet. We will be in touch when we are.'**
  String jurisdictionNotOpen(String place);

  /// Advances to the next round in Would You Rather.
  ///
  /// In en, this message translates to:
  /// **'Next question'**
  String get gameNextQuestion;

  /// The swallowtail flag. SHAPE carries the meaning first, glyph second, colour third (D-M4-03) — so this label names the choice, never the colour alone, and the accessible description says the shape.
  ///
  /// In en, this message translates to:
  /// **'Red flag'**
  String get rgfRedFlag;

  /// The square banner. See rgfRedFlag: the shape is the signal and the colour is supplementary.
  ///
  /// In en, this message translates to:
  /// **'Green flag'**
  String get rgfGreenFlag;

  /// The red flag named INSIDE a sentence, so 'Your red flag is planted.' does not capitalise mid-sentence. A separate string rather than a lower-cased control label: capitalisation rules are per language, and fr-CA will not follow English's.
  ///
  /// In en, this message translates to:
  /// **'red flag'**
  String get rgfRedFlagInline;

  /// The green flag named inside a sentence. See rgfRedFlagInline.
  ///
  /// In en, this message translates to:
  /// **'green flag'**
  String get rgfGreenFlagInline;

  /// The reading line while choosing. Names the gesture — the flags are thrown up onto the scenario, not tapped like two buttons.
  ///
  /// In en, this message translates to:
  /// **'Throw a flag up onto it.'**
  String get rgfThrowOne;

  /// The reading line once a flag is up but NOT yet committed. Still undoable: until the server has it, the choice is genuinely still open.
  ///
  /// In en, this message translates to:
  /// **'Your {flag} is planted.'**
  String rgfPlanted(String flag);

  /// Committed. Says only what THIS participant's own flag is doing, and says the same thing whether or not the other has answered — a line that varied with their state would disclose it (rule 78).
  ///
  /// In en, this message translates to:
  /// **'Your {flag} is planted. Waiting for {name}.'**
  String rgfWaiting(String flag, String name);

  /// Agreement. Ordinary semantic-key equality: red/red and green/green are both agreement, and neither is 'the good one'.
  ///
  /// In en, this message translates to:
  /// **'You both planted the same flag.'**
  String get rgfSameFlag;

  /// Disagreement, stated as what happened. Never a verdict: choosing 'red flag' is content, not an error, and neither participant is graded as correct (rule 24, rule 36).
  ///
  /// In en, this message translates to:
  /// **'You planted different flags.'**
  String get rgfDifferentFlags;

  /// Label above this participant's planted flag at the reveal. The two labels carry equal weight.
  ///
  /// In en, this message translates to:
  /// **'Your flag'**
  String get rgfYourFlag;

  /// Label above the counterparty's flag at the reveal. Equal weight with rgfYourFlag — neither is the answer the other is measured against.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s flag'**
  String rgfTheirFlag(String name);

  /// Commits the flag that is already up. Selection alone never commits (rule 79).
  ///
  /// In en, this message translates to:
  /// **'Plant it'**
  String get rgfPlantIt;

  /// Returns the planted flag to the base. Available until the answer is committed.
  ///
  /// In en, this message translates to:
  /// **'Take it down'**
  String get rgfTakeItDown;

  /// Advances to the next round. The prompt for this game is a scenario, so the control says so.
  ///
  /// In en, this message translates to:
  /// **'Next scenario'**
  String get rgfNextScenario;

  /// Said once as the round opens. Names the SHAPES, because colour is never the sole accessible label (M7 G2 decision 3) — a screen-reader user who cannot see the flags still learns which is which by silhouette.
  ///
  /// In en, this message translates to:
  /// **'Two flags at the base. {red} is a swallowtail; {green} is a square banner. Throw one up onto the scenario.'**
  String rgfA11yFlags(String red, String green);

  /// The accessible name of each flag control: the choice and its SHAPE. The non-gesture route is fully playable from these two, through the same authoritative answer path.
  ///
  /// In en, this message translates to:
  /// **'{flag}, a {shape}'**
  String rgfA11yFlagChoice(String flag, String shape);

  /// The red flag's silhouette, named. Part of making the game playable without colour.
  ///
  /// In en, this message translates to:
  /// **'swallowtail'**
  String get rgfA11yShapeRed;

  /// The green flag's silhouette, named.
  ///
  /// In en, this message translates to:
  /// **'square banner'**
  String get rgfA11yShapeGreen;

  /// Announced when a flag reaches the scenario but is not yet committed, with both available actions in one complete sentence rather than concatenated fragments.
  ///
  /// In en, this message translates to:
  /// **'{flag} planted. Plant it, or take it down.'**
  String rgfA11yPlanted(String flag);

  /// Agreement, for a screen reader, as a complete sentence.
  ///
  /// In en, this message translates to:
  /// **'You both planted the {flag}.'**
  String rgfA11ySame(String flag);

  /// Disagreement, for a screen reader. Two statements of equal weight and no accuracy language: neither flag is described as right or wrong.
  ///
  /// In en, this message translates to:
  /// **'You planted the {own}. {name} planted the {other}.'**
  String rgfA11yDifferent(String own, String name, String other);

  /// Returns to an open choice. Available until the answer is committed, because until the server has it the choice is genuinely still open (M2 §3.1).
  ///
  /// In en, this message translates to:
  /// **'Choose again'**
  String get gameChooseAgain;

  /// Commits the chosen side in Would You Rather. This is also the NON-GESTURE path: it reaches the same authoritative call as the tap, so a user who cannot make the gesture is not routed around the domain.
  ///
  /// In en, this message translates to:
  /// **'Lock it in'**
  String get gameLockItIn;

  /// Would You Rather's primary instruction. The gesture is the game's identity (M4 §3.1), so the copy names both forms of it.
  ///
  /// In en, this message translates to:
  /// **'Tap a side, or swipe across'**
  String get wyrTapOrSwipe;

  /// Shown once a side is chosen but not yet committed.
  ///
  /// In en, this message translates to:
  /// **'Lock it in when you are sure'**
  String get wyrLockWhenSure;

  /// The reveal beat. Both arrive at the same instant; the copy names them together for the same reason (M2 §3.3).
  ///
  /// In en, this message translates to:
  /// **'Both answers'**
  String get wyrBothAnswers;

  /// The match outcome, stated in words as well as in light — reduced motion inherits the job motion was doing (rule 37).
  ///
  /// In en, this message translates to:
  /// **'You both chose the same side'**
  String get wyrSameSide;

  /// No description provided for @gameChoseDifferently.
  ///
  /// In en, this message translates to:
  /// **'You chose differently'**
  String get gameChoseDifferently;

  /// Chemistry Cards: the deal beat.
  ///
  /// In en, this message translates to:
  /// **'Dealing'**
  String get ccDealing;

  /// Chemistry Cards: both cards turn together — turning only the one you touched would mean choosing before reading.
  ///
  /// In en, this message translates to:
  /// **'Tap the cards to turn them'**
  String get ccTapToTurn;

  /// Chemistry Cards: the 3D turn is in progress.
  ///
  /// In en, this message translates to:
  /// **'Turning'**
  String get ccTurning;

  /// Chemistry Cards: both cards are face up and nothing is chosen.
  ///
  /// In en, this message translates to:
  /// **'Choose a card'**
  String get ccChooseACard;

  /// Chemistry Cards: a card is yours but not committed. The destination is the light, not a drop zone.
  ///
  /// In en, this message translates to:
  /// **'Drag it up into the light'**
  String get ccDragToLight;

  /// Chemistry Cards: the card is inside the capture region.
  ///
  /// In en, this message translates to:
  /// **'Let go in the light'**
  String get ccLetGo;

  /// Chemistry Cards: the reveal beat.
  ///
  /// In en, this message translates to:
  /// **'Turning face up'**
  String get ccTurningFaceUp;

  /// Chemistry Cards: the match outcome, stated in words as well as in choreography (rule 37).
  ///
  /// In en, this message translates to:
  /// **'You both chose the same card'**
  String get ccSameCard;

  /// Chemistry Cards: the NON-GESTURE equivalent of the drag, as a visible control and as a named screen-reader action. Both reach the same authoritative call.
  ///
  /// In en, this message translates to:
  /// **'Pass card'**
  String get ccPassCard;

  /// Chemistry Cards: advances to the next round.
  ///
  /// In en, this message translates to:
  /// **'Next card'**
  String get ccNextCard;

  /// M4 §5: a game is mostly non-text, so every option is announced with its POSITION and its label. Without this the game is unplayable without sight.
  ///
  /// In en, this message translates to:
  /// **'Option {index} of {total}, {label}'**
  String a11yOptionOf(int index, int total, String label);

  /// The same announcement once this option is the chosen one. A separate key rather than a concatenated suffix: a sentence assembled from fragments cannot be given correct grammar in another language.
  ///
  /// In en, this message translates to:
  /// **'Option {index} of {total}, {label}, chosen'**
  String a11yOptionChosen(int index, int total, String label);

  /// M4 §5, the reveal announcement. NEVER 'correct' and never 'incorrect' — the pair of announcements differ only in the last clause, and neither grades the answer (rule 24).
  ///
  /// In en, this message translates to:
  /// **'You chose {own}. {name} chose {other}. You matched'**
  String a11yRevealMatched(String own, String name, String other);

  /// The mismatch announcement. Exactly as neutral as the visual treatment: different answers are content, not failure.
  ///
  /// In en, this message translates to:
  /// **'You chose {own}. {name} chose {other}. You chose differently'**
  String a11yRevealDiffered(String own, String name, String other);

  /// Announced ONCE after 20 s (10 s under reduced motion). Informational, never impatient, and never a count of elapsed time.
  ///
  /// In en, this message translates to:
  /// **'Still waiting for {name}.'**
  String a11yStillWaiting(String name);

  /// Announced when the server accepts the answer — not when the gesture completes, because until the server has it there is no answer.
  ///
  /// In en, this message translates to:
  /// **'Answer locked. Waiting for {name}.'**
  String a11yAnswerLocked(String name);

  /// M4 §5: Chemistry Cards announces the turn, because the turn is the state change.
  ///
  /// In en, this message translates to:
  /// **'Cards turned face up'**
  String get ccA11yTurned;

  /// Names BOTH routes, because the drag is not available to everyone and the alternative must not be something a user has to discover.
  ///
  /// In en, this message translates to:
  /// **'{label} is your card. Drag it into the light, or use the Pass card action.'**
  String ccA11yYourCard(String label);

  /// The commit, announced once the server accepts it.
  ///
  /// In en, this message translates to:
  /// **'Card passed. Waiting for {name}.'**
  String ccA11yCardPassed(String name);

  /// Before the turn there is no label to read, so the announcement says what the card is and what to do.
  ///
  /// In en, this message translates to:
  /// **'Card {index} of {total}, face down. Tap to turn.'**
  String ccA11yFaceDown(int index, int total);

  /// The chosen card, with its action named.
  ///
  /// In en, this message translates to:
  /// **'Your card, {label}. Pass it into the light.'**
  String ccA11yYourCardPass(String label);

  /// The receded card. Still announced: it is still on the stage and the choice can still be changed.
  ///
  /// In en, this message translates to:
  /// **'Not chosen, {label}'**
  String ccA11yNotChosen(String label);

  /// The resolved pair.
  ///
  /// In en, this message translates to:
  /// **'Your card, {label}'**
  String ccA11yOwnCard(String label);

  /// The resolved pair.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s card, {label}'**
  String ccA11yTheirCard(String name, String label);

  /// Their card edge-on during the waiting beat. Presence, never progress.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s card'**
  String ccA11yTheirCardWaiting(String name);

  /// Names the undo as well as the commit: the choice is genuinely still open until it locks (M2 §3.1).
  ///
  /// In en, this message translates to:
  /// **'{label} chosen. Lock it in, or choose the other side.'**
  String wyrA11yChosen(String label);

  /// Who Is More Likely, the COMMIT. Physical, because the gesture is: the weight is in your hand until you set it down. Deliberately not 'Lock it in' — that is Would You Rather's word for its own gesture, and two renderers sharing a verb start sharing an interaction (rule 79).
  ///
  /// In en, this message translates to:
  /// **'Set it down'**
  String get wimlSetItDown;

  /// The undo. Available until the commit, never after: an answer locks on commit (rule 78).
  ///
  /// In en, this message translates to:
  /// **'Pick it up'**
  String get wimlPickItUp;

  /// The round transition. The prompt here is a statement about a person, not a question between options.
  ///
  /// In en, this message translates to:
  /// **'Next statement'**
  String get wimlNextStatement;

  /// The instruction, shown while nothing is placed. Names the mechanic in the material's own terms.
  ///
  /// In en, this message translates to:
  /// **'Put your weight on whoever is more likely'**
  String get wimlWeighItUp;

  /// The participant label for the answering user's own side. The STORED answer is the key `self`; this is presentation only, and a display-name change must never alter what a historical answer meant.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get wimlYou;

  /// M4-Final-Exit-Report: Who Is More Likely states its beam reading, because the result is carried by an ANGLE and an angle cannot be heard or seen at a glance. A level beam is a RESULT, not a failure — no red, no deficit wording (rules 24, 36).
  ///
  /// In en, this message translates to:
  /// **'The beam is level. You each named the other.'**
  String get wimlBeamLevel;

  /// The agreement reading. Names the person both chose rather than saying 'you matched', because here the match IS a person.
  ///
  /// In en, this message translates to:
  /// **'The beam tips toward {name}. You both said it\'s {name}.'**
  String wimlBeamTipped(String name);

  /// The agreement reading when the person both players named is the one reading it. A separate key rather than substituting the participant label into the other sentence, which produced 'You both named You.' — a label doing a pronoun's job, and not a sentence in any locale.
  ///
  /// In en, this message translates to:
  /// **'The beam tips your way. You both said it\'s you.'**
  String get wimlBeamTippedYou;

  /// The waiting reading. It describes the caller's OWN weight and nothing else — before reveal there is nothing true to say about the other participant, and saying anything would be the side channel (CR-035 successor decision 3).
  ///
  /// In en, this message translates to:
  /// **'The beam holds your weight.'**
  String get wimlBeamHeld;

  /// Announced on placement, before commit. `name` is a participant, because the options in this game are the two people.
  ///
  /// In en, this message translates to:
  /// **'{name} named. Set it down, or pick it up and choose again.'**
  String wimlA11yPlaced(String name);

  /// The accessible equivalent of the push, as a button per participant. It takes the SAME authoritative path as the gesture — there is one onAnswer call site in the renderer — so an accessible route can never become a shortcut around domain state (rule 79).
  ///
  /// In en, this message translates to:
  /// **'More likely: {name}'**
  String wimlA11yChoose(String name);

  /// The counterparty is visibly present on the beam (M4 §3.5) and discloses NOTHING: not whether they answered, not when, not which way. This sentence says the same thing whether they have answered or not, which is exactly why it is safe to announce.
  ///
  /// In en, this message translates to:
  /// **'{name} is here, weight not yet set down.'**
  String wimlA11yPresent(Object name);

  /// Guess Me, PREDICTOR, before choosing. States the role in the instruction itself: this participant is guessing the other one's answer (M7 G3 decision 1). The role is server-assigned and never chosen on the device.
  ///
  /// In en, this message translates to:
  /// **'What would {name} say? Carry your guess across the mirror.'**
  String guessMeCarryAcross(String name);

  /// Guess Me, SUBJECT, before choosing. This participant answers truthfully for themselves; their answer stays on their own side of the mirror and does not cross it.
  ///
  /// In en, this message translates to:
  /// **'This one is about you. Set your answer on the glass.'**
  String get guessMeSetOnGlass;

  /// Guess Me, PREDICTOR, guess placed but not yet committed. M4 3.3: 'Your guess is on their side'. Says only what this participant's own guess is doing.
  ///
  /// In en, this message translates to:
  /// **'Your guess is on {name}\'s side.'**
  String guessMeGuessPlaced(String name);

  /// Guess Me, SUBJECT, answer placed but not yet committed. Says only what this participant's own answer is doing.
  ///
  /// In en, this message translates to:
  /// **'Your answer is on the glass.'**
  String get guessMeAnswerPlaced;

  /// Guess Me, PREDICTOR, committed. A complete sentence, never assembled from fragments. It is identical whether or not the other participant has answered, so it discloses nothing about them (rule 29).
  ///
  /// In en, this message translates to:
  /// **'Your guess is on {name}\'s side. Waiting for {name}.'**
  String guessMeGuessWaiting(String name);

  /// Guess Me, SUBJECT, committed. Identical whether or not the other participant has guessed yet, so it discloses nothing about them (rule 29).
  ///
  /// In en, this message translates to:
  /// **'Your answer is on the glass. Waiting for {name}.'**
  String guessMeAnswerWaiting(String name);

  /// Guess Me reveal caption over the PREDICTOR's own contribution. A caption naming whose it is, never a verdict.
  ///
  /// In en, this message translates to:
  /// **'Your guess'**
  String get guessMeYourGuess;

  /// Guess Me reveal caption over the subject's truthful answer, as the predictor sees it. It sits BESIDE the guess on the same baseline, never beneath it (M7 G3 decision 5): two contributions, not an answer and its correction.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s answer'**
  String guessMeTheirAnswer(String name);

  /// Guess Me reveal caption over the SUBJECT's own truthful answer.
  ///
  /// In en, this message translates to:
  /// **'Your answer'**
  String get guessMeYourAnswer;

  /// Guess Me reveal caption over the predictor's guess, as the subject sees it. Beside, on the same baseline, never beneath.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s guess'**
  String guessMeTheirGuess(String name);

  /// Guess Me outcome, PREDICTOR, the guess matched the subject's answer. Stated as what happened. Under reduced motion this sentence is the reveal (rule 37).
  ///
  /// In en, this message translates to:
  /// **'Your guess and {name}\'s answer are the same.'**
  String guessMeSameAsPredictor(String name);

  /// Guess Me outcome, PREDICTOR, the guess and the answer differ. APPROVED FRAMING (M7 G3 decision 5): 'You guessed one thing. They chose another.' and NEVER 'You were wrong'. No grading word in any locale: a different answer is content, not failure (rule 24).
  ///
  /// In en, this message translates to:
  /// **'You guessed one thing. {name} chose another.'**
  String guessMeDifferentAsPredictor(String name);

  /// Guess Me outcome, SUBJECT, the other participant's guess matched this participant's answer.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s guess and your answer are the same.'**
  String guessMeSameAsSubject(String name);

  /// Guess Me outcome, SUBJECT, the guess and the answer differ. The same non-punitive framing as the predictor's sentence, read from the other chair; it never says the other participant got it wrong (rule 24).
  ///
  /// In en, this message translates to:
  /// **'{name} guessed one thing. You chose another.'**
  String guessMeDifferentAsSubject(String name);

  /// Guess Me commit control. This renderer's own verb: the choice is already resting on the mirror, and committing is deciding to leave it. Selection alone never commits (rule 79).
  ///
  /// In en, this message translates to:
  /// **'Leave it there'**
  String get guessMeLeaveItThere;

  /// Guess Me undo control, available until the commit (rule 79).
  ///
  /// In en, this message translates to:
  /// **'Take it back'**
  String get guessMeTakeItBack;

  /// Screen-reader statement of the PREDICTOR role, announced when the round opens and carried by the instruction line. Names the role and the NON-GESTURE route: the cross-mirror drag has a button equivalent that takes the same authoritative path (rule 79).
  ///
  /// In en, this message translates to:
  /// **'You are guessing what {name} would say. Choose an option, then leave it there.'**
  String guessMeA11yRolePredictor(String name);

  /// Screen-reader statement of the SUBJECT role, announced when the round opens and carried by the instruction line. Names the role and the non-gesture route.
  ///
  /// In en, this message translates to:
  /// **'This one is about you. {name} is guessing your answer. Choose an option, then leave it there.'**
  String guessMeA11yRoleSubject(String name);

  /// Announced when the predictor places a guess. Names the undo as well as the commit: the choice is still open until it is committed.
  ///
  /// In en, this message translates to:
  /// **'{label}. Your guess is on {name}\'s side. Leave it there, or take it back.'**
  String guessMeA11yGuessPlaced(String label, String name);

  /// Announced when the subject places an answer. Names the undo as well as the commit.
  ///
  /// In en, this message translates to:
  /// **'{label}. Your answer is on the glass. Leave it there, or take it back.'**
  String guessMeA11yAnswerPlaced(String label);

  /// Screen-reader reveal, PREDICTOR, same option. A complete message with the option stated, never built from fragments.
  ///
  /// In en, this message translates to:
  /// **'You guessed {label}. {name} chose the same.'**
  String guessMeA11ySamePredictor(String label, String name);

  /// Screen-reader reveal, PREDICTOR, different options. States both, in the order they happened, with no grading word (M4 3.3: never 'incorrect'; rule 24).
  ///
  /// In en, this message translates to:
  /// **'You guessed {guess}. {name} chose {answer}.'**
  String guessMeA11yDifferentPredictor(
    String guess,
    String name,
    String answer,
  );

  /// Screen-reader reveal, SUBJECT, same option.
  ///
  /// In en, this message translates to:
  /// **'You chose {label}. {name} guessed the same.'**
  String guessMeA11ySameSubject(String label, String name);

  /// Screen-reader reveal, SUBJECT, different options. States both with no grading word; it never says the other participant got it wrong (rule 24).
  ///
  /// In en, this message translates to:
  /// **'You chose {answer}. {name} guessed {guess}.'**
  String guessMeA11yDifferentSubject(String answer, String name, String guess);

  /// M4 §5: stage entry announces the round and the intensity level BY NAME — the level is carried by light and radius, which a screen-reader user cannot see.
  ///
  /// In en, this message translates to:
  /// **'{round}. {level}.'**
  String a11yStageEntry(String round, String level);

  /// APPROVED BRANDED COPY (M6 final approval, 2026-10-31). The mutual positive outcome. NO EMOJI IN THE STRING (CR-034, 2026-11-01): the sparkle concept is approved BRAND ARTWORK beside the sentence, never a platform-font pictograph inside the copy (rule 29), and never the sole carrier of meaning — this sentence stands alone without it. CATALOGUED, NOT YET RENDERED: no screen references this key, and none may until the approved state exists. It may ONLY be shown when the AUTHORITATIVE SERVER RESULT says the outcome is mutual — never because two local states happen to look positive (rule 6). 'Twinnin' is the product name and is NEVER machine-translated or translated at all; the surrounding copy needs human review for tone in fr-CA, not literal translation (rules 9 and 39).
  ///
  /// In en, this message translates to:
  /// **'You\'re both Twinnin!'**
  String get twinninMutualOutcome;

  /// APPROVED BRANDED COPY (M6 final approval, 2026-10-31). The DISCLOSED rejection/ending outcome. NO EMOJI IN THE STRING (CR-034, 2026-11-01): the spark concept is approved BRAND ARTWORK, never a pictograph inside the copy (rule 29), and never the sole carrier of meaning. CATALOGUED, NOT YET RENDERED. Treatment is playful, never punitive: no red or state.danger, no failure buzzer, no warning haptic, no shake, no negative score, no humiliation animation (rules 24 and 29). **PRIVACY RESTRICTION, BINDING: this string must NEVER render for Keep Talking or any other private mutual-consent decision**, because showing it would reveal which participant declined. The private non-mutual outcome keeps the M4 model — identical copy, animation, timing and notification regardless of who declined, or whether both did. No UI difference may become a side channel. fr-CA needs human review for tone.
  ///
  /// In en, this message translates to:
  /// **'You\'ve been buzzed off.'**
  String get buzzedOffDisclosedOutcome;

  /// PL headline. The purpose, stated before the system prompt appears (CR-040).
  ///
  /// In en, this message translates to:
  /// **'Your next spark could be closer than you think.'**
  String get locationTitle;

  /// PL body. Says what the permission is FOR. A dating app asking for location with no reason given is indistinguishable from one harvesting it.
  ///
  /// In en, this message translates to:
  /// **'Great connections don\'t have to be miles away. Let Twinnin show you people in your area you could actually meet, and find out over a game whether there\'s chemistry.'**
  String get locationWhy;

  /// PL body. A statement of fact about the data (FDD E2, D-M5-08), not a reassurance about our intentions. Keep it factual: never replace it with a claim like 'we protect your privacy'.
  ///
  /// In en, this message translates to:
  /// **'We only keep an approximate area a few kilometres across, never your exact location or where you\'ve been. Other members never see where you are, only a rough distance.'**
  String get locationPrecision;

  /// PL, the heading over locationPrecision (owner copy, 2026-12-03). No emoji (rule 29): the mark beside it is an icon. The sentence under it carries the FACTS; the heading is never shown without it.
  ///
  /// In en, this message translates to:
  /// **'Your privacy comes first.'**
  String get locationPrivacyHeading;

  /// PL primary action. Triggers the system permission prompt.
  ///
  /// In en, this message translates to:
  /// **'Find My Spark'**
  String get locationShare;

  /// PL quiet action. Always available: an account with no location is a usable account.
  ///
  /// In en, this message translates to:
  /// **'Maybe Later'**
  String get locationSkip;

  /// PL, after a position was recorded.
  ///
  /// In en, this message translates to:
  /// **'Got it — we know roughly where to look.'**
  String get locationDone;

  /// PL, after a refusal. NOT an error treatment: a decision, not a mistake. States the consequence and does not ask again on this screen.
  ///
  /// In en, this message translates to:
  /// **'That is fine. Until you turn it on we cannot show you people by distance, and they cannot see you — you can change it any time in your settings.'**
  String get locationDeclined;

  /// PL, when permission is granted but no fix is available. Deliberately different from locationDeclined: telling somebody they declined when they did not is both wrong and discouraging.
  ///
  /// In en, this message translates to:
  /// **'Your device has not given us a position yet. You can carry on and we will try again later.'**
  String get locationUnavailable;

  /// DS-01 candidate caption, shown when the server widened the search to find this person. Shown INSTEAD OF nothing where the candidate hides their distance band, so a distant match is never rendered as though they were nearby (CR-040).
  ///
  /// In en, this message translates to:
  /// **'Further than your usual distance'**
  String get discoverBeyondPreference;

  /// Accessibility label for the contact field on ON-05. Distinct from accountEmailLabel, which names the Email/Phone segmented control: a screen reader reaching the field needs to be told what the field is, not which tab is selected.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get accountEmailFieldLabel;

  /// Accessibility label for the contact field on ON-05 when Phone is selected. Distinct from accountPhoneLabel, which names the segmented control.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get accountPhoneFieldLabel;

  /// Accessibility label for the day cell on ON-08. The visible hint is "DD", which is a format rather than a name.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get dobFieldDay;

  /// Accessibility label for the month cell on ON-08.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get dobFieldMonth;

  /// Accessibility label for the year cell on ON-08.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get dobFieldYear;

  /// CN connection detail (M8-A). The heading above block and report. Plainly worded and on the surface itself — safety is never behind a menu of a menu, and never behind a purchase.
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get connectionSafetyTitle;

  /// M8-A. Names the person, so a mis-tap on a list is obvious before it is confirmed.
  ///
  /// In en, this message translates to:
  /// **'Block {name}'**
  String connectionBlockTitle(String name);

  /// M8-A. Says what actually happens in both directions, without claiming anything about what the other person will be told — they are told nothing.
  ///
  /// In en, this message translates to:
  /// **'You stop seeing each other. Your conversation ends.'**
  String get connectionBlockDetail;

  /// No description provided for @connectionReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Report {name}'**
  String connectionReportTitle(String name);

  /// M8-A. Reporting and blocking are separate decisions offered together; this says so without implying one does the other.
  ///
  /// In en, this message translates to:
  /// **'Tell us what happened. You can block them too.'**
  String get connectionReportDetail;

  /// The quiet context line on a connection (FDD C3, rule 32). The game name is a proper noun and is not translated; this sentence around it is. Chat is not a game surface, so this is one line of body copy and never a badge or a score.
  ///
  /// In en, this message translates to:
  /// **'From {game}'**
  String connectionContext(String game);

  /// Where no originating game is recorded. The connection exists either way, so this says the true shorter thing rather than leaving an empty line.
  ///
  /// In en, this message translates to:
  /// **'You\'re connected'**
  String get connectionContextPlain;

  /// Severity 2 of the one blocking-interstitial family (D-UX-09, rule 18). Severity 2, not 3: it ends a relationship and deserves an explicit acknowledgement, but a severity-3 treatment would read as punishing the person doing the blocking.
  ///
  /// In en, this message translates to:
  /// **'Block {name}?'**
  String blockConfirmHeadline(String name);

  /// The third sentence matters: the person blocking needs to know the other is not notified, because fear of retaliation is a reason people hesitate.
  ///
  /// In en, this message translates to:
  /// **'You\'ll stop seeing each other, and this conversation ends. They aren\'t told.'**
  String get blockConfirmBody;

  /// No description provided for @blockConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get blockConfirmAction;

  /// No description provided for @blockConfirmCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get blockConfirmCancel;

  /// Confirmation after a block. One word, no celebration, no judgement.
  ///
  /// In en, this message translates to:
  /// **'Blocked.'**
  String get blockDone;

  /// No description provided for @reportTitle.
  ///
  /// In en, this message translates to:
  /// **'Report {name}'**
  String reportTitle(String name);

  /// SF report (M8-A). Explicitly optional: someone in the middle of an unpleasant experience should not have to compose prose before they can act.
  ///
  /// In en, this message translates to:
  /// **'Pick what happened. A note helps, but it\'s optional.'**
  String get reportIntro;

  /// No description provided for @reportReasonHarassment.
  ///
  /// In en, this message translates to:
  /// **'Harassment or abuse'**
  String get reportReasonHarassment;

  /// No description provided for @reportReasonInappropriate.
  ///
  /// In en, this message translates to:
  /// **'Inappropriate photos or messages'**
  String get reportReasonInappropriate;

  /// No description provided for @reportReasonFake.
  ///
  /// In en, this message translates to:
  /// **'Fake profile or impersonation'**
  String get reportReasonFake;

  /// Worded as a possibility, not an accusation. The product is 18+ and this is the report that matters most; it must be easy to pick without certainty.
  ///
  /// In en, this message translates to:
  /// **'They may be under 18'**
  String get reportReasonUnderage;

  /// No description provided for @reportReasonSpam.
  ///
  /// In en, this message translates to:
  /// **'Spam or a scam'**
  String get reportReasonSpam;

  /// Pressure to move to another app or platform, a common precursor to a scam.
  ///
  /// In en, this message translates to:
  /// **'Pressure to move somewhere else'**
  String get reportReasonOffPlatform;

  /// The catch-all for a genuine safety concern that does not fit a named category, worded so a person does not have to justify the feeling before reporting it.
  ///
  /// In en, this message translates to:
  /// **'Something that worried me'**
  String get reportReasonSafety;

  /// No description provided for @reportReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get reportReasonOther;

  /// Accessibility label AND the visible heading for the narrative field. REQUIRED as a label: an unlabelled field is announced as 'edit box'.
  ///
  /// In en, this message translates to:
  /// **'What happened'**
  String get reportNarrativeLabel;

  /// True as implemented: the narrative is stored in one table, is never returned to the person reported, and never reaches an operational log (rule 50).
  ///
  /// In en, this message translates to:
  /// **'Optional. Only our safety team reads this.'**
  String get reportNarrativeHelp;

  /// No description provided for @reportAlsoBlock.
  ///
  /// In en, this message translates to:
  /// **'Block them as well'**
  String get reportAlsoBlock;

  /// No description provided for @reportAlsoBlockDetail.
  ///
  /// In en, this message translates to:
  /// **'You\'ll stop seeing each other right away.'**
  String get reportAlsoBlockDetail;

  /// No description provided for @reportSubmit.
  ///
  /// In en, this message translates to:
  /// **'Send report'**
  String get reportSubmit;

  /// Confirmation after a report. It promises a look, never an outcome or a timescale we have not committed to.
  ///
  /// In en, this message translates to:
  /// **'Thanks. We\'ll take a look.'**
  String get reportDone;

  /// M8-A. The FAILED state, kept separate from the empty state: telling someone 'nothing here yet' after a network failure reads as 'your connections are gone'.
  ///
  /// In en, this message translates to:
  /// **'We could not load this'**
  String get connectionsErrorHeadline;

  /// No description provided for @connectionsErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on our side. Your connections are safe.'**
  String get connectionsErrorBody;

  /// No description provided for @connectionsErrorRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get connectionsErrorRetry;

  /// M8-B. The conversation surface's accessible title. Chat is NOT a game surface: no stage, no score, no game chrome (rule 32).
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get chatTitle;

  /// M3 2.10. The header subtitle: the game that produced the connection and the intensity it carries forward. Built from placeholders rather than concatenated, because the separator and order are part of the translation.
  ///
  /// In en, this message translates to:
  /// **'{game} · {level}'**
  String chatContextGame(String game, String level);

  /// M3 2.10. The quiet, centred, non-interactive line at the top of the thread. Stated once, where the history begins.
  ///
  /// In en, this message translates to:
  /// **'You connected after {game}'**
  String chatOpeningLine(String game);

  /// Where no originating game is recorded. A shorter TRUE sentence rather than an empty line or a guess.
  ///
  /// In en, this message translates to:
  /// **'You connected'**
  String get chatOpeningLinePlain;

  /// The EMPTY state, and distinct from the failed state: a network failure must never read as an emptied conversation.
  ///
  /// In en, this message translates to:
  /// **'No messages yet.'**
  String get chatEmpty;

  /// REQUIRED accessibility label for the composer. An unlabelled field is announced as 'edit box'.
  ///
  /// In en, this message translates to:
  /// **'Write a message'**
  String get chatComposerLabel;

  /// No description provided for @chatSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get chatSend;

  /// M3 2.10. A restrained contextual action above the composer, as a hairline pill in ink.mid, never accented. An entry point to another surface, not a game control inside chat (rule 32).
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get chatPlayAgain;

  /// No description provided for @chatEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier messages'**
  String get chatEarlier;

  /// No description provided for @chatLoadingEarlier.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get chatLoadingEarlier;

  /// Screen-reader semantics for an outgoing message. ONE string with a placeholder, never a concatenation: who is speaking changes the grammar of the sentence in French.
  ///
  /// In en, this message translates to:
  /// **'You said: {body}'**
  String chatMessageFromYou(String body);

  /// Screen-reader semantics for an incoming message. One string, for the same reason as chatMessageFromYou.
  ///
  /// In en, this message translates to:
  /// **'{name} said: {body}'**
  String chatMessageFrom(String name, String body);

  /// No description provided for @chatSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get chatSending;

  /// A send that failed. The message is KEPT and retryable; nothing a person typed is discarded because a request failed.
  ///
  /// In en, this message translates to:
  /// **'Not sent'**
  String get chatNotSent;

  /// No description provided for @chatRetrySend.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get chatRetrySend;

  /// Abandons a failed message. Only ever on an explicit choice: nothing drops what someone wrote on its own.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get chatDiscardMessage;

  /// Says only what is true. There is no background queue, so it never promises to send the message later.
  ///
  /// In en, this message translates to:
  /// **'You are offline. This has not sent yet.'**
  String get chatOfflineNotice;

  /// A failed poll. The conversation on screen is kept, and the surface says it may be behind rather than pretending otherwise.
  ///
  /// In en, this message translates to:
  /// **'Not up to date. Still trying…'**
  String get chatStaleNotice;

  /// The conversation is no longer open. Nothing about the other person is stated.
  ///
  /// In en, this message translates to:
  /// **'This conversation is closed.'**
  String get chatClosedNotice;

  /// NON-ATTRIBUTING, and deliberately covers several realities: the other person is not interaction-eligible, or the pair is blocked. The server collapses them into one word and this copy must not widen it — a person who learned which would learn they had been blocked (TDD E2, rule 78).
  ///
  /// In en, this message translates to:
  /// **'You cannot send messages here right now.'**
  String get chatUnavailableNotice;

  /// About the CALLER's own account, which they are entitled to know. An account that is not age eligible is inert (rules 14, 63).
  ///
  /// In en, this message translates to:
  /// **'Finish setting up your account to send messages.'**
  String get chatSenderIneligibleNotice;

  /// No description provided for @chatErrorHeadline.
  ///
  /// In en, this message translates to:
  /// **'We could not load this conversation'**
  String get chatErrorHeadline;

  /// No description provided for @chatErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on our side. Your messages are safe.'**
  String get chatErrorBody;

  /// No description provided for @chatErrorRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get chatErrorRetry;

  /// PL-27. The private mutual-consent decision at the end of a session.
  ///
  /// In en, this message translates to:
  /// **'Keep talking with {name}?'**
  String keepTalkingHeadline(String name);

  /// True as implemented. app.record_keep_talking returns `mutual` only on both yes and one indistinguishable `closed` otherwise — no pending, no counterparty field, no timestamp (rule 78).
  ///
  /// In en, this message translates to:
  /// **'Your answer is private. They are not told either way.'**
  String get keepTalkingPrivate;

  /// No description provided for @keepTalkingYes.
  ///
  /// In en, this message translates to:
  /// **'Keep talking'**
  String get keepTalkingYes;

  /// Declining is a choice, not a failure. No negative treatment, no warning, nothing that reads as losing (rules 24, 25).
  ///
  /// In en, this message translates to:
  /// **'Leave it here'**
  String get keepTalkingNo;

  /// Covers the request only. There is NO 'waiting for them to accept' state and no progress indicator: on a private consent decision the length of a wait is the answer (rule 29).
  ///
  /// In en, this message translates to:
  /// **'One moment…'**
  String get keepTalkingDeciding;

  /// Accompanies twinninMutualOutcome. The sentence carries the whole message on its own, so the brand artwork beside it is never the sole carrier of meaning (CR-034).
  ///
  /// In en, this message translates to:
  /// **'You have a connection. Your conversation is in Connections.'**
  String get twinninMutualBody;

  /// No description provided for @twinninMutualAction.
  ///
  /// In en, this message translates to:
  /// **'Open Connections'**
  String get twinninMutualAction;

  /// THE PRIVATE NON-MUTUAL OUTCOME. Identical copy, timing and treatment regardless of who declined or whether both did, so no UI difference becomes a side channel (rule 75, PL-30). `buzzedOffDisclosedOutcome` must NEVER render here — it would reveal that the other person declined. Playful, never punitive: no red, no state.danger, no failure sound, no shake (rules 24, 36).
  ///
  /// In en, this message translates to:
  /// **'That is a wrap'**
  String get keepTalkingClosedHeadline;

  /// No description provided for @keepTalkingClosedBody.
  ///
  /// In en, this message translates to:
  /// **'No connection from this one. There are more games to play.'**
  String get keepTalkingClosedBody;

  /// No description provided for @keepTalkingClosedAction.
  ///
  /// In en, this message translates to:
  /// **'Back to Play'**
  String get keepTalkingClosedAction;

  /// M8-B. The detail on the Messages row of a connection surface. Says what is behind the row; it never claims a count of unread messages, which the server does not serve and the client must not invent.
  ///
  /// In en, this message translates to:
  /// **'Your conversation, and the game it came from.'**
  String get connectionMessagesDetail;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// M8-C. States the complete set, which is the point: there are only two notification classes and no engagement, streak or re-engagement class exists (rule 25). The sentence is true as implemented.
  ///
  /// In en, this message translates to:
  /// **'We will tell you about new messages and new connections. Nothing else.'**
  String get notificationsIntro;

  /// No description provided for @notificationsPushTitle.
  ///
  /// In en, this message translates to:
  /// **'Push notifications'**
  String get notificationsPushTitle;

  /// No description provided for @notificationsPushOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get notificationsPushOn;

  /// Says what OFF actually does. The server enqueues nothing at all, rather than queueing and withholding, so the copy does not imply a backlog waiting to arrive.
  ///
  /// In en, this message translates to:
  /// **'Off — nothing will be sent to this account'**
  String get notificationsPushOff;

  /// No description provided for @notificationsQuietTitle.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get notificationsQuietTitle;

  /// A local wall-clock window. Built from placeholders rather than concatenated, because the word between the two times is part of the translation.
  ///
  /// In en, this message translates to:
  /// **'{start} to {end}'**
  String notificationsQuietWindow(String start, String end);

  /// Named where the window crosses midnight, so "22:00 to 07:00" reads as a night rather than as a mistake.
  ///
  /// In en, this message translates to:
  /// **'Overnight'**
  String get notificationsQuietOvernight;

  /// The counterpart to 'Overnight'. It describes whether the window CROSSES MIDNIGHT, not whether it is daylight. It read 'During the day', which was plainly false for a 00:00-06:00 window and was caught in the golden.
  ///
  /// In en, this message translates to:
  /// **'Same day'**
  String get notificationsQuietSameDay;

  /// No description provided for @notificationsQuietNone.
  ///
  /// In en, this message translates to:
  /// **'No quiet hours'**
  String get notificationsQuietNone;

  /// No description provided for @notificationsQuietNoneDetail.
  ///
  /// In en, this message translates to:
  /// **'Notifications arrive whenever they happen.'**
  String get notificationsQuietNoneDetail;

  /// Says WHICH ZONE the quiet window is read in. Someone who has travelled should not have to guess; the server stores the zone and schedules against it (TDD B8).
  ///
  /// In en, this message translates to:
  /// **'Read in {zone}, reported by this device.'**
  String notificationsZone(String zone);

  /// TRUE AS IMPLEMENTED. With no stored zone the server delivers immediately rather than holding a notification against a guessed zone, and the copy says so rather than implying the window applies.
  ///
  /// In en, this message translates to:
  /// **'This device has not reported a timezone yet, so notifications arrive straight away.'**
  String get notificationsZoneUnknown;

  /// No description provided for @notificationsErrorHeadline.
  ///
  /// In en, this message translates to:
  /// **'We could not load your settings'**
  String get notificationsErrorHeadline;

  /// No description provided for @notificationsErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on our side. Your settings have not changed.'**
  String get notificationsErrorBody;

  /// No description provided for @youNotificationsRow.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get youNotificationsRow;

  /// No description provided for @youNotificationsDetail.
  ///
  /// In en, this message translates to:
  /// **'Messages, connections and quiet hours.'**
  String get youNotificationsDetail;

  /// M8-C/0048. A SEPARATE list from live connections: an ended relationship among current ones is the interaction resurrection the product owner's decision forbids. The wording names the ending without naming its cause — the list cannot tell a block from any other ending, deliberately.
  ///
  /// In en, this message translates to:
  /// **'Ended conversations'**
  String get archiveTitle;

  /// No description provided for @archiveIntro.
  ///
  /// In en, this message translates to:
  /// **'You can still read these. You cannot send messages in them.'**
  String get archiveIntro;

  /// No description provided for @archiveEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here.'**
  String get archiveEmpty;

  /// A count of what is in the archived conversation. Plural-aware, because French and English differ on where the boundary falls.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 message} other{{count} messages}}'**
  String archiveRowDetail(int count);

  /// M8-D. Voice and video are SEPARATE rows, not one row with a toggle: answering with video is a decision, not a setting to discover mid-ring. Absent rather than disabled where calling cannot be reached, like the Messages row (AP-13).
  ///
  /// In en, this message translates to:
  /// **'Voice call'**
  String get connectionVoiceCallRow;

  /// No description provided for @connectionVoiceCallDetail.
  ///
  /// In en, this message translates to:
  /// **'Talk, with no video.'**
  String get connectionVoiceCallDetail;

  /// No description provided for @connectionVideoCallRow.
  ///
  /// In en, this message translates to:
  /// **'Video call'**
  String get connectionVideoCallRow;

  /// No description provided for @connectionVideoCallDetail.
  ///
  /// In en, this message translates to:
  /// **'See each other while you talk.'**
  String get connectionVideoCallDetail;

  /// A WHOLE SENTENCE with the name in it, not 'Incoming call' plus a name on the next line. French puts the verb elsewhere.
  ///
  /// In en, this message translates to:
  /// **'{name} is calling you.'**
  String callIncomingVoice(String name);

  /// No description provided for @callIncomingVideo.
  ///
  /// In en, this message translates to:
  /// **'{name} is calling you on video.'**
  String callIncomingVideo(String name);

  /// No description provided for @callAnswer.
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get callAnswer;

  /// Declining a call is not a private mutual-consent decision like Keep Talking — the ringing stops either way and the caller can see that. So this control is named plainly. It carries no negative treatment: no red, no danger token, no failure sound (rules 24, 36).
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get callDecline;

  /// No description provided for @callCalling.
  ///
  /// In en, this message translates to:
  /// **'Calling {name}.'**
  String callCalling(String name);

  /// Used only where the server has not yet named the counterparty. 'Calling' alone is true; 'Calling someone' would be strange and 'Calling null' is the bug this string exists to prevent.
  ///
  /// In en, this message translates to:
  /// **'Calling.'**
  String get callCallingUnknown;

  /// No description provided for @callConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting.'**
  String get callConnecting;

  /// The honest state after the server says connected but before their tracks arrive. NOT a progress indicator — rule 29 forbids one while waiting on another player, and this is a sentence rather than a spinner for that reason.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {name} to join.'**
  String callWaitingForThem(String name);

  /// A reconnect is narrated calmly rather than as an error, because it usually resolves. The copy inherits the job motion would have done (rule 37): it states what is happening instead of animating it.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting.'**
  String get callReconnecting;

  /// They left the media room. THIS IS NOT THE END OF THE CALL — they may be reconnecting, and only the server decides. The line explains the silence without claiming an outcome.
  ///
  /// In en, this message translates to:
  /// **'{name} dropped out. Waiting for them.'**
  String callCounterpartyAway(String name);

  /// A statement of fact about THIS call: media is encrypted with a per-call key the provider never receives. It is not a reassurance badge and it is never shown for a call that is not encrypted — the client refuses to join without a key rather than connecting and hiding the line.
  ///
  /// In en, this message translates to:
  /// **'End-to-end encrypted.'**
  String get callEncrypted;

  /// No description provided for @callMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get callMute;

  /// No description provided for @callUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get callUnmute;

  /// No description provided for @callCameraOn.
  ///
  /// In en, this message translates to:
  /// **'Turn camera on'**
  String get callCameraOn;

  /// No description provided for @callCameraOff.
  ///
  /// In en, this message translates to:
  /// **'Turn camera off'**
  String get callCameraOff;

  /// No description provided for @callSwitchCamera.
  ///
  /// In en, this message translates to:
  /// **'Switch camera'**
  String get callSwitchCamera;

  /// No description provided for @callSpeaker.
  ///
  /// In en, this message translates to:
  /// **'Speaker'**
  String get callSpeaker;

  /// The audio route, named by where the sound goes. The control is ABSENT where the platform does not expose the choice, rather than shown doing nothing (AP-13).
  ///
  /// In en, this message translates to:
  /// **'Earpiece'**
  String get callEarpiece;

  /// No description provided for @callEnd.
  ///
  /// In en, this message translates to:
  /// **'End call'**
  String get callEnd;

  /// No description provided for @callEndedTitle.
  ///
  /// In en, this message translates to:
  /// **'Call ended.'**
  String get callEndedTitle;

  /// Shown to BOTH participants, and worded so it reads correctly either way — the person who declined and the person who was declined see the same sentence. No blame, no red, no 'they rejected you'. It is NEVER the branded disclosed-ending string, which rule 75 binds to a different decision entirely.
  ///
  /// In en, this message translates to:
  /// **'Call declined.'**
  String get callEndedDeclined;

  /// No description provided for @callEndedMissed.
  ///
  /// In en, this message translates to:
  /// **'No answer.'**
  String get callEndedMissed;

  /// No description provided for @callEndedCancelled.
  ///
  /// In en, this message translates to:
  /// **'Call cancelled.'**
  String get callEndedCancelled;

  /// THE COLLAPSED ENDING, and the most carefully worded string in M8-D. It covers a block in either direction and a loss of eligibility on either side, and it says none of them — the blocker and the blocked user see this identical sentence. Naming the reason here would undo server-side work done specifically to prevent it (rules 64, 78).
  ///
  /// In en, this message translates to:
  /// **'This call is no longer available.'**
  String get callEndedUnavailable;

  /// No description provided for @callEndedDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get callEndedDone;

  /// No description provided for @callUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'You cannot call right now'**
  String get callUnavailableTitle;

  /// The same collapse as callEndedUnavailable, at the other end of the call. One sentence for every refusal the server makes, so a caller cannot use the control to find out whether they have been blocked.
  ///
  /// In en, this message translates to:
  /// **'This call is not available.'**
  String get callUnavailableBody;

  /// No description provided for @callNotConfiguredTitle.
  ///
  /// In en, this message translates to:
  /// **'Calling is not set up yet'**
  String get callNotConfiguredTitle;

  /// THE HONEST DEVELOPMENT STATE, kept distinct from a refusal on purpose. Production calling is behind a contractual gate, and a missing configuration shown as 'unavailable' would make an open vendor question look like an authorization failure — the one confusion that would hide a real defect.
  ///
  /// In en, this message translates to:
  /// **'This build has no calling service configured. Everything else works.'**
  String get callNotConfiguredBody;

  /// No description provided for @callUnreachableTitle.
  ///
  /// In en, this message translates to:
  /// **'We could not connect'**
  String get callUnreachableTitle;

  /// No description provided for @callUnreachableBody.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get callUnreachableBody;

  /// No description provided for @callRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get callRetry;

  /// No description provided for @dateOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan a date'**
  String get dateOptionsTitle;

  /// No description provided for @dateEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing proposed yet'**
  String get dateEmptyTitle;

  /// AN EMPTY PLAN IS NOT AN ERROR. It is where every plan starts, and the copy says what to do rather than apologising for the absence.
  ///
  /// In en, this message translates to:
  /// **'Suggest somewhere and a time. They can add their own ideas, and you both vote.'**
  String get dateEmptyBody;

  /// No description provided for @dateProposeFirst.
  ///
  /// In en, this message translates to:
  /// **'Suggest somewhere'**
  String get dateProposeFirst;

  /// A quiet text action, never a bordered button (M3 2.6). Adding an option never invalidates votes on the others, so this is additive and safe to offer at any time before confirmation.
  ///
  /// In en, this message translates to:
  /// **'Suggest another'**
  String get dateSuggestAnother;

  /// No description provided for @dateCancelPlan.
  ///
  /// In en, this message translates to:
  /// **'Cancel this plan'**
  String get dateCancelPlan;

  /// A cancellation reason would be free text about another person. Somebody cancelling a date they are uneasy about should not have to explain themselves to the app.
  ///
  /// In en, this message translates to:
  /// **'Either of you can cancel. No reason is asked for.'**
  String get dateCancelPlanDetail;

  /// THE DAY AND THE TIME, each formatted by the locale's own conventions — `jm` gives 11:00 AM in en-US and 11 h 00 in fr-CA, which a hardcoded HH:mm would get wrong for one of them. Rendered in THIS participant's timezone (FDD A7); the wire value is UTC. M3 2.7: the time is what somebody checks at a glance.
  ///
  /// In en, this message translates to:
  /// **'{date}, {time}'**
  String dateWhen(DateTime date, DateTime time);

  /// A venue with no published hours is a REAL case, not missing data. Saying so is better than an empty line or invented hours.
  ///
  /// In en, this message translates to:
  /// **'Hours not published'**
  String get dateHoursUnknown;

  /// R-2 (M11-G). Label on every sample (non-provider) venue in the closed beta. Says it is an example, not a real listing.
  ///
  /// In en, this message translates to:
  /// **'Sample venue — check the details before you go'**
  String get dateSampleVenue;

  /// No description provided for @dateVote.
  ///
  /// In en, this message translates to:
  /// **'Vote for this'**
  String get dateVote;

  /// No description provided for @dateUnvote.
  ///
  /// In en, this message translates to:
  /// **'Remove my vote'**
  String get dateUnvote;

  /// No description provided for @dateVotedNeither.
  ///
  /// In en, this message translates to:
  /// **'No votes yet'**
  String get dateVotedNeither;

  /// No description provided for @dateVotedMine.
  ///
  /// In en, this message translates to:
  /// **'You voted'**
  String get dateVotedMine;

  /// No description provided for @dateVotedTheirs.
  ///
  /// In en, this message translates to:
  /// **'They voted'**
  String get dateVotedTheirs;

  /// Votes are VISIBLE to both (FDD B4): this is coordination, not a private consent decision, and deliberately unlike Keep Talking, where the wait itself would be the answer.
  ///
  /// In en, this message translates to:
  /// **'You both voted'**
  String get dateVotedBoth;

  /// THE RULE, NEVER THE PERSON. It does not say which of the two is too young, because the surface is shown to both and naming one would disclose their age to the other. The age is the venue jurisdiction's minimum, which governs for both people (FDD A5).
  ///
  /// In en, this message translates to:
  /// **'Drinks here need everyone to be {age}. This one cannot be confirmed.'**
  String dateGateUnderAge(int age);

  /// FAILING CLOSED, said plainly. A jurisdiction with no configured rule cannot establish eligibility, and the copy admits we do not know rather than implying the venue is at fault.
  ///
  /// In en, this message translates to:
  /// **'We do not have the local rules for this venue, so this one cannot be confirmed.'**
  String get dateGateNoPolicy;

  /// No description provided for @dateGateUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This one cannot be confirmed.'**
  String get dateGateUnavailable;

  /// STATES THE TRAVEL REQUIREMENT AND NOTHING MORE (FDD A5). It gives no advice on admissibility, eligibility or document validity, and must never imply that either person is able to cross.
  ///
  /// In en, this message translates to:
  /// **'This venue is in another country. Crossing the border requires valid travel documents.'**
  String get dateCrossBorderNotice;

  /// No description provided for @dateAcknowledgeTravel.
  ///
  /// In en, this message translates to:
  /// **'I understand'**
  String get dateAcknowledgeTravel;

  /// Shown because a plan that will not confirm needs a reason. This is not a private consent decision — the notice is procedural, so saying it is outstanding discloses nothing about anybody.
  ///
  /// In en, this message translates to:
  /// **'They have not acknowledged the travel notice yet.'**
  String get dateAwaitingTheirNotice;

  /// No description provided for @dateConfirmedTitle.
  ///
  /// In en, this message translates to:
  /// **'You are on'**
  String get dateConfirmedTitle;

  /// THE PLAN IS CONFIRMED; THE BOOKING IS NOT. The two are never conflated (FDD 5.12, 7), and nothing in the product may imply a reservation exists without a provider confirming one.
  ///
  /// In en, this message translates to:
  /// **'Not booked — walk in'**
  String get dateConfirmedBookingNotBooked;

  /// No description provided for @dateConfirmedBookingDetail.
  ///
  /// In en, this message translates to:
  /// **'Twinnin has not reserved anything.'**
  String get dateConfirmedBookingDetail;

  /// No description provided for @dateProposeTitle.
  ///
  /// In en, this message translates to:
  /// **'Suggest a date'**
  String get dateProposeTitle;

  /// No description provided for @dateProposeVenue.
  ///
  /// In en, this message translates to:
  /// **'Where'**
  String get dateProposeVenue;

  /// No description provided for @dateProposeType.
  ///
  /// In en, this message translates to:
  /// **'What kind'**
  String get dateProposeType;

  /// No description provided for @dateProposeWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get dateProposeWhen;

  /// No description provided for @dateProposeNote.
  ///
  /// In en, this message translates to:
  /// **'Add a note (optional)'**
  String get dateProposeNote;

  /// No description provided for @dateProposeSend.
  ///
  /// In en, this message translates to:
  /// **'Suggest it'**
  String get dateProposeSend;

  /// No description provided for @dateTypeDinner.
  ///
  /// In en, this message translates to:
  /// **'Dinner'**
  String get dateTypeDinner;

  /// No description provided for @dateTypeCoffee.
  ///
  /// In en, this message translates to:
  /// **'Coffee'**
  String get dateTypeCoffee;

  /// No description provided for @dateTypeDrinks.
  ///
  /// In en, this message translates to:
  /// **'Drinks'**
  String get dateTypeDrinks;

  /// No description provided for @dateTypeMovie.
  ///
  /// In en, this message translates to:
  /// **'Movie'**
  String get dateTypeMovie;

  /// No description provided for @dateTypeActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get dateTypeActivity;

  /// No description provided for @dateTypeOutdoors.
  ///
  /// In en, this message translates to:
  /// **'Outdoors'**
  String get dateTypeOutdoors;

  /// No description provided for @dateTypeCustom.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get dateTypeCustom;

  /// No description provided for @connectionPlanDateRow.
  ///
  /// In en, this message translates to:
  /// **'Plan a date'**
  String get connectionPlanDateRow;

  /// No description provided for @connectionPlanDateDetail.
  ///
  /// In en, this message translates to:
  /// **'Suggest somewhere, vote, and confirm together.'**
  String get connectionPlanDateDetail;

  /// THE EXACT SCOPE OF THE LEGAL RULE, and no wider. The restriction is on buying or drinking alcohol at the venue — not on the venue being licensed, not on being present where alcohol is served. Asked only for `custom`, which the server cannot classify from the type. Never inferred from the note.
  ///
  /// In en, this message translates to:
  /// **'Will this involve alcohol?'**
  String get dateAlcoholQuestion;

  /// Says WHY the question is asked and that the rule covers both participants (FDD A5). It does not say which of them might be affected, because the surface is shown to both.
  ///
  /// In en, this message translates to:
  /// **'Buying or drinking alcohol at the venue. Local law sets a minimum age for that, and it applies to both of you.'**
  String get dateAlcoholDetail;

  /// No description provided for @dateAlcoholYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, alcohol is involved'**
  String get dateAlcoholYes;

  /// No description provided for @dateAlcoholNo.
  ///
  /// In en, this message translates to:
  /// **'No alcohol'**
  String get dateAlcoholNo;

  /// An unanswered declaration is REFUSED rather than assumed either way: assuming no is the bypass, and assuming yes would gate a picnic.
  ///
  /// In en, this message translates to:
  /// **'Please answer the alcohol question before suggesting this.'**
  String get dateAlcoholRequired;

  /// Shown when the VENUE decided the classification rather than the declaration. Said plainly rather than silently overriding the person's answer, so a refusal is never mysterious.
  ///
  /// In en, this message translates to:
  /// **'This venue serves alcohol, so the local minimum age applies.'**
  String get dateAlcoholVenueOverride;

  /// No description provided for @dateVenueSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Where to?'**
  String get dateVenueSearchTitle;

  /// No description provided for @dateVenueArea.
  ///
  /// In en, this message translates to:
  /// **'Area'**
  String get dateVenueArea;

  /// The default. The product never narrows by where somebody IS — it has no idea, by design (rule 43) — so 'anywhere' is an honest starting point rather than a fallback.
  ///
  /// In en, this message translates to:
  /// **'Anywhere'**
  String get dateVenueAnyArea;

  /// No description provided for @dateVenueEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get dateVenueEmpty;

  /// AN EMPTY RESULT IS A REAL ANSWER, especially outside big cities where low density is normal (FDD B5's principle). It says what to do next instead of apologising.
  ///
  /// In en, this message translates to:
  /// **'No venues in this area for that kind of date. Try another area, or a different kind.'**
  String get dateVenueEmptyBody;

  /// No description provided for @dateVenueFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not load venues'**
  String get dateVenueFailed;

  /// A FAILED VENUE LIST IS NOT A FAILED PLAN. Everything already proposed stays readable and votable; only adding a new option is unavailable.
  ///
  /// In en, this message translates to:
  /// **'The venue list is unavailable right now. Options already suggested still work.'**
  String get dateVenueFailedBody;

  /// No description provided for @dateVenueNoPhoto.
  ///
  /// In en, this message translates to:
  /// **'No photo'**
  String get dateVenueNoPhoto;

  /// THE VENUE'S OWN BAND, shown with the venue's currency and NEVER converted (FDD A5). There is deliberately no amount: an amount with no currency beside it is how an in-app conversion gets invented.
  ///
  /// In en, this message translates to:
  /// **'{band, select, 1{\$} 2{\$\$} 3{\$\$\$} 4{\$\$\$\$} other{}}'**
  String dateVenuePrice(String band);

  /// Names the currency beside the band so nobody reads a US price as a Canadian one. No conversion is offered anywhere.
  ///
  /// In en, this message translates to:
  /// **'{band} in {currency}'**
  String dateVenuePriceIn(String band, String currency);

  /// No description provided for @dateBookingNotBooked.
  ///
  /// In en, this message translates to:
  /// **'Not booked — walk in'**
  String get dateBookingNotBooked;

  /// THE SENTENCE THAT KEEPS THE TWO APART (FDD 5.12, FDD 7). A confirmed Twinnin date is an agreement between two people and says nothing about a venue holding a table.
  ///
  /// In en, this message translates to:
  /// **'Twinnin has not reserved anything. A confirmed date means you both agreed on the plan.'**
  String get dateBookingNotBookedDetail;

  /// No description provided for @dateBookingHandoffStarted.
  ///
  /// In en, this message translates to:
  /// **'You opened the venue\'s booking page'**
  String get dateBookingHandoffStarted;

  /// WE KNOW THEY LEFT AND NOTHING MORE, and the copy says exactly that rather than implying a reservation. Without a partner integration there is no way to know, and pretending otherwise would send somebody to a venue that is not expecting them.
  ///
  /// In en, this message translates to:
  /// **'We do not know whether a booking was made. Check with the venue.'**
  String get dateBookingHandoffDetail;

  /// THE ONLY COPY THAT CLAIMS A TABLE IS HELD, and it renders only on authoritative provider state carrying a provider reference. With no partner contracts it is unreachable today, and that is correct rather than a gap.
  ///
  /// In en, this message translates to:
  /// **'Reserved with {provider}'**
  String dateBookingReserved(String provider);

  /// No description provided for @dateBookingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No booking partner here'**
  String get dateBookingUnavailable;

  /// No description provided for @dateBookingUnavailableDetail.
  ///
  /// In en, this message translates to:
  /// **'The plan still stands. You can contact the venue yourself.'**
  String get dateBookingUnavailableDetail;

  /// No description provided for @dateBookingFailed.
  ///
  /// In en, this message translates to:
  /// **'The booking did not go through'**
  String get dateBookingFailed;

  /// No description provided for @dateBookingFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'The plan still stands.'**
  String get dateBookingFailedDetail;

  /// No description provided for @dateOpenVenueSite.
  ///
  /// In en, this message translates to:
  /// **'Open the venue\'s site'**
  String get dateOpenVenueSite;

  /// No description provided for @dateOpenBookingPage.
  ///
  /// In en, this message translates to:
  /// **'Open the booking page'**
  String get dateOpenBookingPage;

  /// Shown when nothing on the device could handle the link, or when it failed validation. Says the truth without blaming the person or the venue.
  ///
  /// In en, this message translates to:
  /// **'That link could not be opened'**
  String get dateLinkUnavailable;

  /// NAMES THE HOST BEFORE LEAVING. The product says where it is sending somebody rather than deciding for them whether a site is trustworthy — which is not a judgement a URL parser can make.
  ///
  /// In en, this message translates to:
  /// **'This opens {host} outside Twinnin.'**
  String dateLinkLeaving(String host);

  /// No description provided for @dateVenueKind.
  ///
  /// In en, this message translates to:
  /// **'Kind of place'**
  String get dateVenueKind;

  /// A category the person chooses before a provider search. A FILTER, never an input to a decision: the alcohol classification is made at selection, from the provider.
  ///
  /// In en, this message translates to:
  /// **'{category, select, restaurant{Restaurants} cafe{Cafés} bar{Bars} cinema{Cinemas} activity{Activities} outdoors{Outdoors} other{Places}}'**
  String dateVenueCategory(String category);

  /// No description provided for @dateVenueChooseFirst.
  ///
  /// In en, this message translates to:
  /// **'Choose an area and a kind of place'**
  String get dateVenueChooseFirst;

  /// WHY THERE IS NO 'ANYWHERE' WITH A REAL PROVIDER: a search sends an area NAME, and the product does not know where the person is and will not ask (rule 43). Says so plainly rather than looking like a missing feature.
  ///
  /// In en, this message translates to:
  /// **'Twinnin searches the area you choose. It never uses where you are.'**
  String get dateVenueChooseFirstBody;

  /// No description provided for @dateVenueTimeout.
  ///
  /// In en, this message translates to:
  /// **'Venue search is taking too long'**
  String get dateVenueTimeout;

  /// No description provided for @dateVenueTimeoutBody.
  ///
  /// In en, this message translates to:
  /// **'Try again in a moment. Options already suggested still work.'**
  String get dateVenueTimeoutBody;

  /// No description provided for @dateVenueRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get dateVenueRetry;

  /// A quiet line while a provider venue's display is fetched. Not a progress indicator, and nothing about another person (rule 29).
  ///
  /// In en, this message translates to:
  /// **'Loading venue details'**
  String get dateVenueDetailsLoading;

  /// No description provided for @dateVenueDetailsStale.
  ///
  /// In en, this message translates to:
  /// **'This venue\'s details are no longer available'**
  String get dateVenueDetailsStale;

  /// STALE PROVIDER DATA IS NOT A FAILED PLAN. The place no longer resolves at the provider; the option's gate and votes are ours and still hold.
  ///
  /// In en, this message translates to:
  /// **'The option still stands and can still be voted on.'**
  String get dateVenueDetailsStaleBody;

  /// No description provided for @dateVenueDetailsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Venue details could not be loaded'**
  String get dateVenueDetailsUnavailable;

  /// THE PHOTOGRAPHER'S CREDIT, required by Google wherever a Places photo is shown. The author's name is theirs and is never translated.
  ///
  /// In en, this message translates to:
  /// **'Photo: {author}'**
  String datePhotoBy(String author);

  /// Google requires that people can reach the source photo on Google Maps. 'Google Maps' is a product name and is never translated or restyled.
  ///
  /// In en, this message translates to:
  /// **'View this photo on Google Maps'**
  String get datePhotoOnMaps;

  /// No description provided for @dateOpenInMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in Google Maps'**
  String get dateOpenInMaps;

  /// A venue outside every configured jurisdiction cannot be gated, so it cannot be chosen. Fails closed and says so, rather than guessing a drinking age.
  ///
  /// In en, this message translates to:
  /// **'This venue is somewhere Twinnin does not cover yet'**
  String get dateVenueUnsupported;

  /// The heading over GOOGLE'S results, directly above the 'Google Maps' attribution, so Google-sourced content is introduced as Google's before the first result (M9-B.1).
  ///
  /// In en, this message translates to:
  /// **'Places'**
  String get dateVenueResults;

  /// The AREA decides a venue's jurisdiction, so a place Google locates elsewhere is refused rather than relabelled (M9-B.1). Says what to do next.
  ///
  /// In en, this message translates to:
  /// **'This place is outside the area you chose. Choose one in that area.'**
  String get dateVenueOutsideArea;

  /// No description provided for @dateAddToCalendar.
  ///
  /// In en, this message translates to:
  /// **'Add to calendar'**
  String get dateAddToCalendar;

  /// DT-14. The person's own calendar app, with an editable entry. Twinnin stores and sends nothing.
  ///
  /// In en, this message translates to:
  /// **'Opens your calendar. Nothing is saved until you save it.'**
  String get dateAddToCalendarDetail;

  /// The calendar entry's title. Names the PLACE, never the other person: calendars sync to third parties.
  ///
  /// In en, this message translates to:
  /// **'Date at {venue}'**
  String dateCalendarTitle(String venue);

  /// No description provided for @dateCalendarTitlePlain.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get dateCalendarTitlePlain;

  /// No description provided for @dateShareTrusted.
  ///
  /// In en, this message translates to:
  /// **'Share with someone you trust'**
  String get dateShareTrusted;

  /// DT-16. Opt-in; only the details the person approves (FDD 5.13). Shared through their own messaging app.
  ///
  /// In en, this message translates to:
  /// **'You choose what to share. Twinnin sends nothing.'**
  String get dateShareTrustedDetail;

  /// No description provided for @dateShareTitle.
  ///
  /// In en, this message translates to:
  /// **'What to share'**
  String get dateShareTitle;

  /// No description provided for @dateShareWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get dateShareWhen;

  /// No description provided for @dateShareVenue.
  ///
  /// In en, this message translates to:
  /// **'Where'**
  String get dateShareVenue;

  /// No description provided for @dateShareIntro.
  ///
  /// In en, this message translates to:
  /// **'I have a date. Here are the details:'**
  String get dateShareIntro;

  /// The other person did not consent to being shared with a third party (D-M9-03).
  ///
  /// In en, this message translates to:
  /// **'Never included: who the date is with.'**
  String get dateShareNever;

  /// No description provided for @dateSharePreview.
  ///
  /// In en, this message translates to:
  /// **'They will see'**
  String get dateSharePreview;

  /// No description provided for @dateShareChooseOne.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one detail.'**
  String get dateShareChooseOne;

  /// No description provided for @dateShareSend.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get dateShareSend;

  /// No description provided for @dateActionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'That couldn\'t be opened on this device.'**
  String get dateActionUnavailable;

  /// No description provided for @dateCheckinRow.
  ///
  /// In en, this message translates to:
  /// **'Safety check-in'**
  String get dateCheckinRow;

  /// No description provided for @dateCheckinRowOff.
  ///
  /// In en, this message translates to:
  /// **'If you don\'t check in by a time you choose, someone you trust is told.'**
  String get dateCheckinRowOff;

  /// No description provided for @dateCheckinRowOn.
  ///
  /// In en, this message translates to:
  /// **'Check in by {time}'**
  String dateCheckinRowOn(String time);

  /// D-M9-03 Option B, stated plainly so it implies no monitoring. No automatic emergency contact.
  ///
  /// In en, this message translates to:
  /// **'Choose a time. Twinnin reminds you then. If you haven\'t checked in when the extra time runs out, the person you choose gets a message saying you haven\'t checked in yet. Twinnin never contacts police or emergency services.'**
  String get dateCheckinExplain;

  /// No description provided for @dateCheckinBy.
  ///
  /// In en, this message translates to:
  /// **'Check in by'**
  String get dateCheckinBy;

  /// No description provided for @dateCheckinEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get dateCheckinEarlier;

  /// No description provided for @dateCheckinLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get dateCheckinLater;

  /// No description provided for @dateCheckinGrace.
  ///
  /// In en, this message translates to:
  /// **'Extra time before they\'re told'**
  String get dateCheckinGrace;

  /// No description provided for @dateCheckinMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String dateCheckinMinutes(int count);

  /// No description provided for @dateCheckinYourName.
  ///
  /// In en, this message translates to:
  /// **'Your name, as they know you'**
  String get dateCheckinYourName;

  /// No description provided for @dateCheckinTheirName.
  ///
  /// In en, this message translates to:
  /// **'Their name'**
  String get dateCheckinTheirName;

  /// No description provided for @dateCheckinHow.
  ///
  /// In en, this message translates to:
  /// **'How to reach them'**
  String get dateCheckinHow;

  /// No description provided for @dateCheckinByText.
  ///
  /// In en, this message translates to:
  /// **'Text message'**
  String get dateCheckinByText;

  /// No description provided for @dateCheckinByEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get dateCheckinByEmail;

  /// No description provided for @dateCheckinPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone number with country code, like +14165550123'**
  String get dateCheckinPhone;

  /// No description provided for @dateCheckinEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get dateCheckinEmailAddress;

  /// No description provided for @dateCheckinLanguage.
  ///
  /// In en, this message translates to:
  /// **'Their language'**
  String get dateCheckinLanguage;

  /// No description provided for @dateCheckinIncludeTime.
  ///
  /// In en, this message translates to:
  /// **'Include the date\'s time'**
  String get dateCheckinIncludeTime;

  /// No description provided for @dateCheckinIncludeVenue.
  ///
  /// In en, this message translates to:
  /// **'Include the place'**
  String get dateCheckinIncludeVenue;

  /// No description provided for @dateCheckinNeverIncluded.
  ///
  /// In en, this message translates to:
  /// **'They are never told who the date is with.'**
  String get dateCheckinNeverIncluded;

  /// No description provided for @dateCheckinStart.
  ///
  /// In en, this message translates to:
  /// **'Turn on check-in'**
  String get dateCheckinStart;

  /// No description provided for @dateCheckinAlertAt.
  ///
  /// In en, this message translates to:
  /// **'If you haven\'t checked in by {time}, {name} is told.'**
  String dateCheckinAlertAt(String time, String name);

  /// FDD A7 honours quiet hours for a check-in reminder; the person is told plainly rather than surprised. NO FINAL PERIOD: en times end in 'a.m.'/'p.m.', which would read 'p.m..'.
  ///
  /// In en, this message translates to:
  /// **'Your quiet hours will delay the reminder until {time}'**
  String dateCheckinHeld(String time);

  /// No description provided for @dateCheckinPushOff.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off, so there will be no reminder.'**
  String get dateCheckinPushOff;

  /// No description provided for @dateCheckinOk.
  ///
  /// In en, this message translates to:
  /// **'I\'m OK'**
  String get dateCheckinOk;

  /// No description provided for @dateCheckinTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off check-in'**
  String get dateCheckinTurnOff;

  /// No description provided for @dateCheckinAsk.
  ///
  /// In en, this message translates to:
  /// **'Are you OK?'**
  String get dateCheckinAsk;

  /// DT-17, the informational interstitial. Neutral; implies nothing happened.
  ///
  /// In en, this message translates to:
  /// **'You asked Twinnin to check in after your date. Tap I\'m OK to let us know.'**
  String get dateCheckinAskBody;

  /// No description provided for @dateCheckinNotified.
  ///
  /// In en, this message translates to:
  /// **'{name} was told you haven\'t checked in.'**
  String dateCheckinNotified(String name);

  /// No description provided for @dateCheckinDone.
  ///
  /// In en, this message translates to:
  /// **'You checked in.'**
  String get dateCheckinDone;

  /// No description provided for @dateCheckinDoneTold.
  ///
  /// In en, this message translates to:
  /// **'We\'ll let them know you\'ve checked in.'**
  String get dateCheckinDoneTold;

  /// No description provided for @dateCheckinOff.
  ///
  /// In en, this message translates to:
  /// **'Check-in is off.'**
  String get dateCheckinOff;

  /// No description provided for @dateCheckinRefusedWindow.
  ///
  /// In en, this message translates to:
  /// **'Choose a time during or after the date, within a day.'**
  String get dateCheckinRefusedWindow;

  /// No description provided for @dateCheckinRefusedPast.
  ///
  /// In en, this message translates to:
  /// **'Choose a time that hasn\'t passed.'**
  String get dateCheckinRefusedPast;

  /// No description provided for @dateCheckinRefusedLimit.
  ///
  /// In en, this message translates to:
  /// **'You\'ve set the most check-ins allowed today.'**
  String get dateCheckinRefusedLimit;

  /// No description provided for @dateCheckinRefusedContact.
  ///
  /// In en, this message translates to:
  /// **'Check the phone number or email address.'**
  String get dateCheckinRefusedContact;

  /// No description provided for @dateCheckinRefusedExists.
  ///
  /// In en, this message translates to:
  /// **'You already have a check-in for this date.'**
  String get dateCheckinRefusedExists;

  /// No description provided for @dateCheckinRefusedOther.
  ///
  /// In en, this message translates to:
  /// **'That didn\'t go through. Try again.'**
  String get dateCheckinRefusedOther;

  /// No description provided for @dateFeedbackRow.
  ///
  /// In en, this message translates to:
  /// **'How did it go?'**
  String get dateFeedbackRow;

  /// DT-18. A private decision about another person: never shown, notified or logged.
  ///
  /// In en, this message translates to:
  /// **'Just for you. They never see your answer.'**
  String get dateFeedbackDetail;

  /// No description provided for @dateFeedbackQuestion.
  ///
  /// In en, this message translates to:
  /// **'Would you like another date?'**
  String get dateFeedbackQuestion;

  /// No description provided for @dateFeedbackAgain.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get dateFeedbackAgain;

  /// No description provided for @dateFeedbackNotAgain.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get dateFeedbackNotAgain;

  /// No description provided for @dateFeedbackUnsure.
  ///
  /// In en, this message translates to:
  /// **'Not sure'**
  String get dateFeedbackUnsure;

  /// No description provided for @dateFeedbackThanks.
  ///
  /// In en, this message translates to:
  /// **'Thanks. Nobody else sees this answer.'**
  String get dateFeedbackThanks;

  /// No description provided for @dateFeedbackSafety.
  ///
  /// In en, this message translates to:
  /// **'Something felt wrong? You can report or block from the connection.'**
  String get dateFeedbackSafety;

  /// No description provided for @dateFeedbackToConnection.
  ///
  /// In en, this message translates to:
  /// **'Go to the connection'**
  String get dateFeedbackToConnection;

  /// No description provided for @dateCheckinNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get dateCheckinNotNow;

  /// M9-D / M0 C10. The screen title.
  ///
  /// In en, this message translates to:
  /// **'Safety resources'**
  String get safetyResourcesTitle;

  /// Says what tapping does BEFORE anyone taps: the dialler opens with the number, nothing is dialled by the app.
  ///
  /// In en, this message translates to:
  /// **'Help that is available where you are. These open your phone\'s dialler, messages or browser; Twinnin doesn\'t place calls for you.'**
  String get safetyResourcesIntro;

  /// Plain loading line; no spinner on a safety surface.
  ///
  /// In en, this message translates to:
  /// **'Loading resources'**
  String get safetyResourcesLoading;

  /// NO COPY AND NO CONNECTION: still the one instruction that is true everywhere. Deliberately names no number — that is policy data.
  ///
  /// In en, this message translates to:
  /// **'Resources couldn\'t load. In an emergency, call your local emergency number.'**
  String get safetyResourcesUnavailable;

  /// Shown when the list comes from the device copy (offline, M1 SF-06/07).
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone. Numbers can change; check when you\'re back online.'**
  String get safetyResourcesSaved;

  /// A jurisdiction with no configured rows: said plainly, never an empty screen.
  ///
  /// In en, this message translates to:
  /// **'We don\'t have resources listed for this area yet. In an emergency, call your local emergency number.'**
  String get safetyResourcesNone;

  /// A confirmed date in another jurisdiction (M0 9.4). {region} is the policy display name.
  ///
  /// In en, this message translates to:
  /// **'Where your date is — {region}'**
  String safetyResourcesWhereDate(String region);

  /// The person's own jurisdiction. {region} is the policy display name.
  ///
  /// In en, this message translates to:
  /// **'Where you live — {region}'**
  String safetyResourcesWhereHome(String region);

  /// A launch that nothing handled: said where it happened.
  ///
  /// In en, this message translates to:
  /// **'Nothing on this phone could open that. You can dial the number yourself.'**
  String get safetyResourcesActionFailed;

  /// Consistent with D-M9-03: no automatic emergency contact anywhere in the product.
  ///
  /// In en, this message translates to:
  /// **'Twinnin never contacts police or emergency services for you.'**
  String get safetyResourcesNeverForYou;

  /// The kind of help, from the policy row's type.
  ///
  /// In en, this message translates to:
  /// **'{type, select, emergency{Emergency} crisis{Crisis support} sexualViolence{Sexual violence support} support{Support} policeNonEmergency{Police, non-emergency} other{Support}}'**
  String safetyResourceType(String type);

  /// Opens the dialler with the number filled in.
  ///
  /// In en, this message translates to:
  /// **'Call {number}'**
  String safetyResourceCall(String number);

  /// Opens the messages app addressed to the number.
  ///
  /// In en, this message translates to:
  /// **'Text {number}'**
  String safetyResourceText(String number);

  /// Names the host before leaving the app (the M9-B external-link rule).
  ///
  /// In en, this message translates to:
  /// **'Website: {host}'**
  String safetyResourceWeb(String host);

  /// Row in the connection's Safety section.
  ///
  /// In en, this message translates to:
  /// **'Safety resources'**
  String get connectionSafetyResources;

  /// Detail under the row.
  ///
  /// In en, this message translates to:
  /// **'Crisis lines and emergency numbers where you are.'**
  String get connectionSafetyResourcesDetail;

  /// After-care row on a confirmed date; adds the date's jurisdiction when it differs.
  ///
  /// In en, this message translates to:
  /// **'Safety resources'**
  String get dateSafetyResources;

  /// Detail under the date row.
  ///
  /// In en, this message translates to:
  /// **'Help where you live, and where the date is.'**
  String get dateSafetyResourcesDetail;

  /// M9-D: said BEFORE the check-in is turned on. Naming someone is not their consent.
  ///
  /// In en, this message translates to:
  /// **'The first time you name someone, Twinnin asks them to agree. Until they do, they won\'t be told anything.'**
  String get dateCheckinConsentNote;

  /// M9-D: never 'is told' for a contact who has not agreed — that would promise a safety net that is not there. Does NOT say Twinnin has asked them: with no approved provider in production, no request is sent (fail-closed), and the copy must stay true.
  ///
  /// In en, this message translates to:
  /// **'{name} hasn\'t agreed yet. Until they do, they won\'t be told anything.'**
  String dateCheckinContactPending(String name);

  /// Declined, withdrawn or expired: said plainly. The name is gone — their details were deleted.
  ///
  /// In en, this message translates to:
  /// **'Your contact didn\'t agree, so nobody will be told. Your own reminder still comes.'**
  String get dateCheckinContactNo;

  /// The contact-request limit (policy). The rule, never a code.
  ///
  /// In en, this message translates to:
  /// **'You\'ve asked the most new contacts allowed today.'**
  String get dateCheckinRefusedContactLimit;

  /// No description provided for @youHelpRow.
  ///
  /// In en, this message translates to:
  /// **'Help & support'**
  String get youHelpRow;

  /// No description provided for @youHelpDetail.
  ///
  /// In en, this message translates to:
  /// **'Ask us about your account, your data or something that isn\'t working'**
  String get youHelpDetail;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Help & support'**
  String get helpTitle;

  /// No description provided for @helpIntro.
  ///
  /// In en, this message translates to:
  /// **'A person at Twinnin reads every request and replies here.'**
  String get helpIntro;

  /// AC-13. First thing on the screen, before any form: support is not an emergency channel (M10-D runbook). No number is hardcoded — SF-07 carries the jurisdiction's resources.
  ///
  /// In en, this message translates to:
  /// **'Support isn\'t an emergency service. If you\'re in danger now, contact emergency services.'**
  String get helpNotEmergency;

  /// No description provided for @helpResourcesRow.
  ///
  /// In en, this message translates to:
  /// **'Emergency and support resources'**
  String get helpResourcesRow;

  /// No description provided for @helpNewRequest.
  ///
  /// In en, this message translates to:
  /// **'New request'**
  String get helpNewRequest;

  /// No description provided for @helpYourRequests.
  ///
  /// In en, this message translates to:
  /// **'Your requests'**
  String get helpYourRequests;

  /// No description provided for @helpNone.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t asked us anything yet.'**
  String get helpNone;

  /// No description provided for @helpLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading your requests'**
  String get helpLoading;

  /// No description provided for @helpUnavailable.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your requests. Try again in a moment.'**
  String get helpUnavailable;

  /// No description provided for @helpCategoryAccountAccess.
  ///
  /// In en, this message translates to:
  /// **'Signing in or using my account'**
  String get helpCategoryAccountAccess;

  /// No description provided for @helpCategoryDataRights.
  ///
  /// In en, this message translates to:
  /// **'My data and privacy'**
  String get helpCategoryDataRights;

  /// No description provided for @helpCategoryTechnical.
  ///
  /// In en, this message translates to:
  /// **'Something isn\'t working'**
  String get helpCategoryTechnical;

  /// No description provided for @helpCategorySafety.
  ///
  /// In en, this message translates to:
  /// **'My safety'**
  String get helpCategorySafety;

  /// No description provided for @helpCategoryOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get helpCategoryOther;

  /// No description provided for @helpStatusInProgress.
  ///
  /// In en, this message translates to:
  /// **'We\'re on it'**
  String get helpStatusInProgress;

  /// No description provided for @helpStatusNeedsReply.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your reply'**
  String get helpStatusNeedsReply;

  /// No description provided for @helpStatusResolved.
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get helpStatusResolved;

  /// AC-13 list row: the coarse status, then the day the request last changed.
  ///
  /// In en, this message translates to:
  /// **'{status} · {date}'**
  String helpRowDetail(String status, DateTime date);

  /// No description provided for @helpComposeTitle.
  ///
  /// In en, this message translates to:
  /// **'What do you need help with?'**
  String get helpComposeTitle;

  /// No description provided for @helpComposeBodyLabel.
  ///
  /// In en, this message translates to:
  /// **'Tell us what\'s happening'**
  String get helpComposeBodyLabel;

  /// No description provided for @helpComposeBodyHelp.
  ///
  /// In en, this message translates to:
  /// **'Never include a password or a card number. We\'ll reply here.'**
  String get helpComposeBodyHelp;

  /// No description provided for @helpComposeSafety.
  ///
  /// In en, this message translates to:
  /// **'If someone is threatening you or you feel unsafe now, contact emergency services first. You can also report and block them from their profile.'**
  String get helpComposeSafety;

  /// No description provided for @helpSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get helpSend;

  /// No description provided for @helpSendFailed.
  ///
  /// In en, this message translates to:
  /// **'That didn\'t send. Try again in a moment.'**
  String get helpSendFailed;

  /// The open-case limit is a POLICY ROW (policy.support_settings); the copy names no number so it never disagrees with the policy.
  ///
  /// In en, this message translates to:
  /// **'You already have several open requests. Add to one of those instead.'**
  String get helpTooManyOpen;

  /// No description provided for @helpTooManyToday.
  ///
  /// In en, this message translates to:
  /// **'You\'ve sent several requests today. Add to an open one, or try again tomorrow.'**
  String get helpTooManyToday;

  /// No description provided for @helpThreadYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get helpThreadYou;

  /// No description provided for @helpThreadSupport.
  ///
  /// In en, this message translates to:
  /// **'Twinnin support'**
  String get helpThreadSupport;

  /// AC-13 thread: the day a message was sent, in the reader's own locale.
  ///
  /// In en, this message translates to:
  /// **'{date}'**
  String helpMessageAt(DateTime date);

  /// No description provided for @helpReplyLabel.
  ///
  /// In en, this message translates to:
  /// **'Your reply'**
  String get helpReplyLabel;

  /// No description provided for @helpReplySend.
  ///
  /// In en, this message translates to:
  /// **'Send reply'**
  String get helpReplySend;

  /// No description provided for @helpResolvedNote.
  ///
  /// In en, this message translates to:
  /// **'This request is resolved. Replying opens it again.'**
  String get helpResolvedNote;

  /// No description provided for @restrictionHeadline.
  ///
  /// In en, this message translates to:
  /// **'Your account is restricted'**
  String get restrictionHeadline;

  /// SF-09 (CR-047). The scope of the approved matrix, and the end date in the person's own locale. Never the reason in detail, the operator or a report.
  ///
  /// In en, this message translates to:
  /// **'Until {date}, you can\'t appear in or use discovery, play, send messages, make calls, plan dates or edit your profile.'**
  String restrictionScopeUntil(DateTime date);

  /// No description provided for @restrictionScopePermanent.
  ///
  /// In en, this message translates to:
  /// **'You can\'t appear in or use discovery, play, send messages, make calls, plan dates or edit your profile. This restriction doesn\'t end on a set date.'**
  String get restrictionScopePermanent;

  /// SF-09. {category} is one of the restrictionCategory* labels (lower case, mid-sentence).
  ///
  /// In en, this message translates to:
  /// **'Reason: {category}.'**
  String restrictionReason(String category);

  /// No description provided for @restrictionStillAvailable.
  ///
  /// In en, this message translates to:
  /// **'You can still read your conversations, block and report, use safety resources, contact Help & support, and request access to, export or deletion of your data.'**
  String get restrictionStillAvailable;

  /// No description provided for @restrictionCategoryHarassment.
  ///
  /// In en, this message translates to:
  /// **'harassment'**
  String get restrictionCategoryHarassment;

  /// No description provided for @restrictionCategoryInappropriate.
  ///
  /// In en, this message translates to:
  /// **'inappropriate content'**
  String get restrictionCategoryInappropriate;

  /// No description provided for @restrictionCategoryFake.
  ///
  /// In en, this message translates to:
  /// **'a fake profile or impersonation'**
  String get restrictionCategoryFake;

  /// No description provided for @restrictionCategorySpam.
  ///
  /// In en, this message translates to:
  /// **'spam or a scam'**
  String get restrictionCategorySpam;

  /// No description provided for @restrictionCategorySafety.
  ///
  /// In en, this message translates to:
  /// **'the safety of others'**
  String get restrictionCategorySafety;

  /// No description provided for @restrictionCategoryAge.
  ///
  /// In en, this message translates to:
  /// **'our age requirement'**
  String get restrictionCategoryAge;

  /// No description provided for @restrictionCategoryOther.
  ///
  /// In en, this message translates to:
  /// **'a breach of our rules'**
  String get restrictionCategoryOther;

  /// No description provided for @restrictionAppeal.
  ///
  /// In en, this message translates to:
  /// **'Appeal'**
  String get restrictionAppeal;

  /// No description provided for @restrictionContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue (read only)'**
  String get restrictionContinue;

  /// No description provided for @restrictionAppealOpen.
  ///
  /// In en, this message translates to:
  /// **'Your appeal is being reviewed by someone who wasn\'t involved in this decision. We\'ll reply in Help & support.'**
  String get restrictionAppealOpen;

  /// No description provided for @restrictionAppealDecided.
  ///
  /// In en, this message translates to:
  /// **'Your appeal has been decided. If you have questions, contact Help & support.'**
  String get restrictionAppealDecided;

  /// No description provided for @restrictionAppealTitle.
  ///
  /// In en, this message translates to:
  /// **'Appeal this restriction'**
  String get restrictionAppealTitle;

  /// No description provided for @restrictionAppealHelp.
  ///
  /// In en, this message translates to:
  /// **'Tell us why you think this decision is wrong. A safety lead who wasn\'t involved will review it, and we\'ll reply in Help & support.'**
  String get restrictionAppealHelp;

  /// No description provided for @restrictionAppealSend.
  ///
  /// In en, this message translates to:
  /// **'Send appeal'**
  String get restrictionAppealSend;

  /// No description provided for @youRestrictedRow.
  ///
  /// In en, this message translates to:
  /// **'Account restricted'**
  String get youRestrictedRow;

  /// No description provided for @youRestrictedDetail.
  ///
  /// In en, this message translates to:
  /// **'What this means, and how to appeal'**
  String get youRestrictedDetail;

  /// No description provided for @chatSenderRestrictedNotice.
  ///
  /// In en, this message translates to:
  /// **'Your account is restricted, so you can\'t send messages right now. You can still read this conversation.'**
  String get chatSenderRestrictedNotice;

  /// CR-047 decision 2: a NEUTRAL acknowledgement to the reporter — that the report was received, never an outcome or anything about the other account.
  ///
  /// In en, this message translates to:
  /// **'We received your report. To protect everyone involved, we don\'t share what happens next.'**
  String get reportReceivedBody;

  /// No description provided for @reportReceivedClose.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get reportReceivedClose;

  /// CR-051: the server refused a send as rate_limited. The message is KEPT with Retry. Neutral, never a warning, and never says how many or how long (the limit is policy, not copy).
  ///
  /// In en, this message translates to:
  /// **'Sending too quickly. Wait a moment, then retry.'**
  String get chatSendThrottled;

  /// No description provided for @pushOfferHeadline.
  ///
  /// In en, this message translates to:
  /// **'Know when they reply'**
  String get pushOfferHeadline;

  /// M11-F: shown once, right after a match moment closes — never during onboarding. The system permission dialog appears only if the person chooses to turn notifications on.
  ///
  /// In en, this message translates to:
  /// **'Turn on notifications to hear when a match messages you, invites you to play or calls you. You can change this any time in You, under Notifications.'**
  String get pushOfferBody;

  /// No description provided for @pushOfferAllow.
  ///
  /// In en, this message translates to:
  /// **'Turn on notifications'**
  String get pushOfferAllow;

  /// No description provided for @pushOfferNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get pushOfferNotNow;

  /// No description provided for @playInvitationCaption.
  ///
  /// In en, this message translates to:
  /// **'INVITATION'**
  String get playInvitationCaption;

  /// M11-F: the Play tab row for an invitation this person received. Replaces a hard-coded English row.
  ///
  /// In en, this message translates to:
  /// **'{name} invited you to play'**
  String playInvitationReceived(String name);

  /// M11-F: names the game the INVITATION is for (it used to say Chemistry Cards for every game). {game} comes from the shared game-name lookup.
  ///
  /// In en, this message translates to:
  /// **'{game} — accept'**
  String playInvitationAccept(String game);

  /// M11-F: the row for an invitation this person sent.
  ///
  /// In en, this message translates to:
  /// **'Invited {name}'**
  String playInvitationSent(String name);

  /// M11-F: factual, no urgency language and no elapsed time (rule 29).
  ///
  /// In en, this message translates to:
  /// **'{game} — waiting for them to join'**
  String playInvitationSentDetail(String game);

  /// M11-D (moved out of a hard-coded literal). Play tab heading. Rule 34: never a catalogue count.
  ///
  /// In en, this message translates to:
  /// **'Games built for two'**
  String get playTitle;

  /// M11-D (moved out of a hard-coded literal). Play tab, the paragraph under the heading.
  ///
  /// In en, this message translates to:
  /// **'A game needs both of you. Invite someone you have matched with, and play when they join.'**
  String get playIntro;

  /// M11-D (moved out of a hard-coded literal). Play tab, while the matches load.
  ///
  /// In en, this message translates to:
  /// **'Loading your matches…'**
  String get playLoadingMatches;

  /// M11-D (moved out of a hard-coded literal). Play tab, empty state when there are no matches.
  ///
  /// In en, this message translates to:
  /// **'No one to play with yet. Matches appear here.'**
  String get playNoMatches;

  /// M11-D (moved out of a hard-coded literal). Play tab, uppercase caption above the match list.
  ///
  /// In en, this message translates to:
  /// **'YOUR MATCHES'**
  String get playYourMatches;

  /// M11-D (moved out of a hard-coded literal). Under a game row while the invitation is being sent.
  ///
  /// In en, this message translates to:
  /// **'Inviting…'**
  String get playInviting;

  /// M11-D (moved out of a hard-coded literal). Under a game row, idle.
  ///
  /// In en, this message translates to:
  /// **'Invite to play'**
  String get playInvite;

  /// M11-D (moved out of a hard-coded literal). Play tab, while a game session starts.
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get playStarting;

  /// M11-D (moved out of a hard-coded literal). Uppercase caption above an in-progress game.
  ///
  /// In en, this message translates to:
  /// **'IN PROGRESS'**
  String get playInProgress;

  /// M11-D (moved out of a hard-coded literal). In-progress game row title. {game} is the game's display name (titles are not translated); {name} the other player.
  ///
  /// In en, this message translates to:
  /// **'{game} with {name}'**
  String playSessionWith(String game, String name);

  /// M11-D (moved out of a hard-coded literal). In-progress row once both players are ready. No duration, no timestamp (rule 29).
  ///
  /// In en, this message translates to:
  /// **'Both ready — continue'**
  String get playBothReady;

  /// M11-D (moved out of a hard-coded literal). In-progress row before this player is ready.
  ///
  /// In en, this message translates to:
  /// **'Tap when you are ready'**
  String get playTapWhenReady;

  /// M11-D (moved out of a hard-coded literal). Play tab error state when the lobby fails to load.
  ///
  /// In en, this message translates to:
  /// **'That did not load.'**
  String get playLoadFailed;

  /// M11-D (moved out of a hard-coded literal). The retry control in the Play tab error state.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get playRetry;

  /// M11-D (moved out of a hard-coded literal). Notice while the other player is not ready yet. Presence, never progress (rule 29).
  ///
  /// In en, this message translates to:
  /// **'Waiting for {name} to be ready'**
  String playWaitingReady(String name);

  /// M11-D (moved out of a hard-coded literal). Notice when nothing is servable for BOTH players' locales (rule 35).
  ///
  /// In en, this message translates to:
  /// **'No more cards for this pair right now'**
  String get playNoMoreCards;

  /// M11-D (moved out of a hard-coded literal). Play notice: no connection.
  ///
  /// In en, this message translates to:
  /// **'You are offline.'**
  String get playOffline;

  /// M11-D (moved out of a hard-coded literal). Play notice: the session expired.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to play.'**
  String get playSignInAgain;

  /// M11-D (moved out of a hard-coded literal). Play notice: the server refused the pairing. Never says why (disclosure parity).
  ///
  /// In en, this message translates to:
  /// **'You cannot start a game with them right now.'**
  String get playCannotStart;

  /// M11-D (moved out of a hard-coded literal). Play notice: any other refusal. Generic on purpose — the refusal is not necessarily about one option.
  ///
  /// In en, this message translates to:
  /// **'That is not available.'**
  String get playNotAvailable;

  /// M11-D (moved out of a hard-coded literal). Play notice: the server was unavailable.
  ///
  /// In en, this message translates to:
  /// **'That did not work. Try again.'**
  String get playDidNotWork;

  /// M11-D (moved out of a hard-coded literal). Play notice: the server refused because a game with this person is already in progress.
  ///
  /// In en, this message translates to:
  /// **'You already have a game going with them.'**
  String get playAlreadyInProgress;

  /// M11-D (moved out of a hard-coded literal). Play notice: the session can no longer be played (eligibility or ceiling changed). Never says why.
  ///
  /// In en, this message translates to:
  /// **'This game cannot continue.'**
  String get playSessionNotPermitted;

  /// M11-D (moved out of a hard-coded literal). Play notice: an answer was already committed and locks (rule 78).
  ///
  /// In en, this message translates to:
  /// **'Your card is already down.'**
  String get playAnswerLocked;

  /// SY-12 (CR-055). Headline when Twinnin is not currently available in the person's own jurisdiction. Severity 2, deliberately NOT SF-09: not a decision about the person. Never says why.
  ///
  /// In en, this message translates to:
  /// **'Not available where you are right now'**
  String get regionUnavailableHeadline;

  /// SY-12. What is paused and what is kept. No legal, regulatory or enforcement detail.
  ///
  /// In en, this message translates to:
  /// **'Twinnin isn\'t available in your region at the moment, so new matches, messages, games, calls and date plans are on hold. Your conversations and history are kept.'**
  String get regionUnavailableBody;

  /// SY-12. The protected capabilities that stay available (CR-047 never_restricted list).
  ///
  /// In en, this message translates to:
  /// **'You can still read your conversations, block and report, use safety resources, contact Help & support, appeal a decision, and request access to, export or deletion of your data.'**
  String get regionUnavailableStillAvailable;

  /// SY-12 route to Help & support.
  ///
  /// In en, this message translates to:
  /// **'Help & support'**
  String get regionUnavailableHelp;

  /// SY-12 route to safety resources.
  ///
  /// In en, this message translates to:
  /// **'Safety resources'**
  String get regionUnavailableSafety;

  /// SY-12 dismiss route. Severity 2 is dismissable.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get regionUnavailableContinue;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'This couldn\'t be loaded. Check your connection and try again.'**
  String get accountLoadFailed;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Twinnin, your game prompts and your notifications use this language.'**
  String get languageIntro;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Your language couldn\'t be changed. Try again.'**
  String get languageFailed;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Comfort level'**
  String get comfortTitle;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'The most intense level you\'re open to. Every new game still starts at Icebreaker, and nothing goes further unless you both agree.'**
  String get comfortIntro;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Icebreaker'**
  String get comfortIcebreaker;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Romantic'**
  String get comfortRomantic;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Flirty'**
  String get comfortFlirty;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Chemistry'**
  String get comfortChemistry;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Light, easy questions only'**
  String get comfortIcebreakerDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Up to questions about romance and what you\'re looking for'**
  String get comfortRomanticDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Up to playful, flirtatious questions'**
  String get comfortFlirtyDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Up to more personal questions about attraction'**
  String get comfortChemistryDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Your comfort level couldn\'t be changed. Try again.'**
  String get comfortFailed;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Your region'**
  String get regionTitle;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Your region decides which rules, age requirements and safety resources apply to your account.'**
  String get regionBody;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Moved somewhere new?'**
  String get regionChangeRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Ask Help & support to update your region'**
  String get regionChangeDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Blocked accounts'**
  String get blockedTitle;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'People you\'ve blocked can\'t see you, message you, call you or play with you.'**
  String get blockedIntro;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'You haven\'t blocked anyone.'**
  String get blockedEmpty;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Someone'**
  String get blockedUnknownName;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get blockedUnblockAction;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Unblock {name}?'**
  String unblockConfirmHeadline(String name);

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'They won\'t be told. Your match and any conversation you had stay ended.'**
  String get unblockConfirmBody;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get unblockConfirmAction;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Privacy and your data'**
  String get privacyTitle;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'You can ask for a copy of your data or ask us to delete your account. Your request goes to our team through Help & support, and we\'ll reply there.'**
  String get privacyIntro;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Request a copy of your data'**
  String get privacyExportRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'We\'ll confirm it\'s you before sending anything'**
  String get privacyExportDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Request account deletion'**
  String get privacyDeleteRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Once it\'s carried out, it can\'t be undone'**
  String get privacyDeleteDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'I\'d like a copy of my data.'**
  String get privacyExportDraft;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'I\'d like my account deleted.'**
  String get privacyDeleteDraft;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutHeadline;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'You can sign back in any time.'**
  String get signOutBody;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOutAction;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Unmatch {name}'**
  String unmatchRow(String name);

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'End this connection for both of you'**
  String get unmatchRowDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Unmatch {name}?'**
  String unmatchConfirmHeadline(String name);

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Your chat, date plans and calls with {name} end for both of you. This can\'t be undone, and {name} won\'t be told why.'**
  String unmatchConfirmBody(String name);

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Unmatch'**
  String get unmatchConfirmAction;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Your profile'**
  String get youProfileSection;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get youEditProfileRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Name, gender and bio'**
  String get youEditProfileDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Interests'**
  String get youInterestsRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'What you\'re into'**
  String get youInterestsDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get youPhotosRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Add or remove photos'**
  String get youPhotosDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Dating preferences'**
  String get youPreferencesRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Who you\'d like to meet'**
  String get youPreferencesDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Comfort level'**
  String get youComfortRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'How far games can go'**
  String get youComfortDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get youSettingsSection;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get youLanguageRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get youRegionRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Where your account is set'**
  String get youRegionDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Safety and privacy'**
  String get youSafetySection;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Blocked accounts'**
  String get youBlockedRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'People you\'ve blocked'**
  String get youBlockedDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Safety resources'**
  String get youSafetyResourcesRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Support lines where you are'**
  String get youSafetyResourcesDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Privacy and your data'**
  String get youPrivacyRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Request a copy or deletion'**
  String get youPrivacyDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get youSignOutRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'End this session on this device'**
  String get youSignOutDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Take it up to {level}?'**
  String escalationQuestion(String level);

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Only if you both say yes. Otherwise you\'ll keep playing at {level}, and nobody is told who chose what.'**
  String escalationExplainer(String level);

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Yes, go to {level}'**
  String escalationYes(String level);

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Stay at {level}'**
  String escalationStay(String level);

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Play now'**
  String get gameNowRow;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Get paired with someone free to play right now'**
  String get gameNowRowDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Play now'**
  String get gameNowTitle;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Pick a game. We\'ll pair you with someone who\'s free right now and fits your preferences. You\'ll both choose whether to play.'**
  String get gameNowIntro;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Find someone to play with'**
  String get gameNowChoose;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Looking for someone to play {game}'**
  String gameNowSearching(String game);

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'This can take a few minutes, and sometimes no one is free. You can stop any time.'**
  String get gameNowSearchingBody;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Stop looking'**
  String get gameNowStop;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Play {game} with {name}?'**
  String gameNowFound(String game, String name);

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'You both decide. If either of you says not this time, nobody is told who.'**
  String get gameNowFoundBody;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get gameNowPlay;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Not this time'**
  String get gameNowNotThisTime;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Thanks, we\'ll take it from here'**
  String get gameNowDecided;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'If the game is on, it starts in a moment. If not, you can try again.'**
  String get gameNowDecidedBody;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Your game is starting'**
  String get gameNowStarted;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'This game didn\'t start'**
  String get gameNowClosed;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'That happens. Nobody is told why, and nothing about it counts against you.'**
  String get gameNowClosedBody;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get gameNowTryAgain;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'No one\'s free to play right now'**
  String get gameNowUnavailable;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Turn-based games don\'t need you both online at once. Invite one of your matches and play at your own pace.'**
  String get gameNowUnavailableBody;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Invite a match'**
  String get gameNowInviteMatch;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'Play turn by turn, whenever suits you both'**
  String get gameNowInviteMatchDetail;

  /// Functional completion 2026-11-25 (M11H inventory)
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t check just now. We\'ll keep trying.'**
  String get gameNowCheckFailed;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'That surprised me'**
  String get reactionSurprised;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'I see your point'**
  String get reactionSeeYourPoint;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'Let\'s keep going'**
  String get reactionKeepGoing;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'That was fun'**
  String get reactionWasFun;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'React'**
  String get reactionsCaption;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'{name}: {reaction}'**
  String reactionTheirs(String name, String reaction);

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'Your reaction didn\'t send. Try again.'**
  String get reactionFailed;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'Play a game'**
  String get callGamePlay;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'Choose a game to play together'**
  String get callGameChoose;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'{name} wants to play {game}'**
  String callGameInvited(String name, String game);

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get callGameAccept;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get callGameDecline;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'Invitation sent: {game}'**
  String callGameSent(String game);

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'Continue {game}'**
  String callGameContinue(String game);

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'Back to call'**
  String get callGameBackToCall;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'On a call with {name}'**
  String callGameOnCall(String name);

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'That didn\'t work. Try again.'**
  String get callGameFailed;

  /// M11-H 2026-11-26 (reactions PL-22, in-call games)
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get callGameCancel;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Your verification and account status.'**
  String get youAccountSubtitle;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Account status'**
  String get youStatusLabel;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Partially verified'**
  String get youStatusPartial;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'You can use Twinnin now. More verification options will be added later.'**
  String get youStatusPartialNote;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Not finished yet'**
  String get youStatusSetup;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Finish the steps below to start using Twinnin.'**
  String get youStatusSetupNote;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Coming later'**
  String get youComingLater;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'More about this'**
  String get youMoreInfo;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'About verification'**
  String get youAboutTitle;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'We keep things simple for now. We may add photo or identity verification in the future.'**
  String get youAboutBody;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Name, photos, interests, preferences and comfort'**
  String get youProfileRowDetail;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Notifications, language and region'**
  String get youSettingsRowDetail;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Sign-in'**
  String get youSignInRow;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'How you sign in, and sign out'**
  String get youSignInRowDetail;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'You sign in with a one-time code sent to your email or phone, or with Google. Twinnin has no password to change.'**
  String get youSignInExplain;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get youPrivacyCardRow;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Blocked accounts and your data'**
  String get youPrivacyCardDetail;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get youDataRow;

  /// CR-063 You tab (owner's reference design).
  ///
  /// In en, this message translates to:
  /// **'Get help, safety resources and contact us'**
  String get youHelpCardDetail;

  /// CR-065 Welcome (Screen 1, black-and-gold identity).
  ///
  /// In en, this message translates to:
  /// **'18+ Only'**
  String get welcomeAdultsBadge;

  /// CR-065 Welcome (Screen 1, black-and-gold identity).
  ///
  /// In en, this message translates to:
  /// **'Play. Connect. Feel the Chemistry.'**
  String get welcomeTagline;

  /// CR-065 Welcome (Screen 1, black-and-gold identity).
  ///
  /// In en, this message translates to:
  /// **'Meet someone through games, conversations and real connections.'**
  String get welcomeDescription;

  /// CR-065 Welcome (Screen 1, black-and-gold identity).
  ///
  /// In en, this message translates to:
  /// **'Create an account'**
  String get welcomeCreateAccount;

  /// CR-065 Welcome (Screen 1, black-and-gold identity).
  ///
  /// In en, this message translates to:
  /// **'By continuing, you agree to our {terms} and acknowledge our {privacy}.'**
  String welcomeLegal(String terms, String privacy);

  /// CR-065 Welcome (Screen 1, black-and-gold identity).
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get welcomeTerms;

  /// CR-065 Welcome (Screen 1, black-and-gold identity).
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get welcomePrivacy;

  /// CR-065 Screen 2, country selection (black-and-gold identity).
  ///
  /// In en, this message translates to:
  /// **'BEFORE WE BEGIN'**
  String get countryEyebrow;

  /// CR-065 Screen 2, country selection (black-and-gold identity).
  ///
  /// In en, this message translates to:
  /// **'Where do you live?'**
  String get countryTitle;

  /// CR-065 Screen 2, country selection (black-and-gold identity).
  ///
  /// In en, this message translates to:
  /// **'Your location helps us apply the right age requirements, safety resources and local rules.'**
  String get countryWhy;

  /// CR-065 Screen 2, country selection (black-and-gold identity).
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get countryContinue;

  /// CR-065 location step: one screen, country and province/state as dependent selections.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get countryField;

  /// CR-065 location step: one screen, country and province/state as dependent selections.
  ///
  /// In en, this message translates to:
  /// **'Select country'**
  String get countrySelect;

  /// CR-065 location step: one screen, country and province/state as dependent selections.
  ///
  /// In en, this message translates to:
  /// **'Province or territory'**
  String get placeFieldCanada;

  /// CR-065 location step: one screen, country and province/state as dependent selections.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get placeFieldUs;

  /// CR-065 location step: one screen, country and province/state as dependent selections.
  ///
  /// In en, this message translates to:
  /// **'Province / State'**
  String get placeFieldNone;

  /// CR-065 location step: one screen, country and province/state as dependent selections.
  ///
  /// In en, this message translates to:
  /// **'Select province or territory'**
  String get placeSelectCanada;

  /// CR-065 location step: one screen, country and province/state as dependent selections.
  ///
  /// In en, this message translates to:
  /// **'Select state'**
  String get placeSelectUs;

  /// CR-065 location step: one screen, country and province/state as dependent selections.
  ///
  /// In en, this message translates to:
  /// **'Choose a country first'**
  String get placeNeedsCountry;

  /// CR-065 location step: one screen, country and province/state as dependent selections.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get placeSearch;

  /// CR-065 location step: one screen, country and province/state as dependent selections.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get placeNoMatch;

  /// CR-065 About You: the gender dropdown's prompt when nothing is chosen yet.
  ///
  /// In en, this message translates to:
  /// **'Choose one'**
  String get profileIdentityChoose;

  /// TWINNIN UI redesign §3.1 (Discover): the full-profile control and the photo-position label read by screen readers.
  ///
  /// In en, this message translates to:
  /// **'View profile'**
  String get discoverViewProfile;

  /// TWINNIN UI redesign §3.1 (Discover): the full-profile control and the photo-position label read by screen readers.
  ///
  /// In en, this message translates to:
  /// **'Photo {position} of {total}'**
  String discoverPhotoPosition(int position, int total);

  /// DS-01 top bar: opens the existing preferences (who, age, distance). Owner, 2026-12-04.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get discoverFilters;

  /// DS-01 profile story: the interest passage (M3 §2.9).
  ///
  /// In en, this message translates to:
  /// **'Interests'**
  String get discoverInterestsTitle;

  /// Accessibility label for an interest the viewer ALSO chose. A fact about two selections, never a score (rule 31).
  ///
  /// In en, this message translates to:
  /// **'{label}, in common'**
  String discoverInCommon(String label);

  /// DS-01 profile story: heading over the person's own bio (their words, never generated).
  ///
  /// In en, this message translates to:
  /// **'About {name}'**
  String discoverAboutTitle(String name);

  /// DS-01 profile story: the game invitation passage. Never names a count of games (rule 34).
  ///
  /// In en, this message translates to:
  /// **'Get to know {name} through a game'**
  String discoverPlayTitle(String name);

  /// DS-01 game passage: the approved flow, stated truthfully (match -> game -> private Keep Talking -> chat). Rule 34: no catalogue size.
  ///
  /// In en, this message translates to:
  /// **'Games built for two come first. Chat opens only if you both choose to keep talking.'**
  String get discoverPlayBody;

  /// DS-01 game passage button: the SAME 'invite to play' decision as the bottom action.
  ///
  /// In en, this message translates to:
  /// **'Invite {name} to play'**
  String discoverPlayInvite(String name);

  /// Accessibility label of the like control beside a photo or passage: the existing profile-level Like decision.
  ///
  /// In en, this message translates to:
  /// **'Like {name}'**
  String discoverLikeName(String name);

  /// DS-01: the end of one profile story, above Pass / Like.
  ///
  /// In en, this message translates to:
  /// **'That\'s {name}\'s profile.'**
  String discoverStoryEnd(String name);

  /// TWINNIN UI redesign §3.3: the Connections list's section labels.
  ///
  /// In en, this message translates to:
  /// **'CONNECTED'**
  String get connectionsSectionConnected;

  /// TWINNIN UI redesign §3.3: the Connections list's section labels.
  ///
  /// In en, this message translates to:
  /// **'MATCHES'**
  String get connectionsSectionMatches;

  /// TWINNIN UI redesign §3.5: the Safety Centre (provisional English; fr-CA pending the owner's final pass).
  ///
  /// In en, this message translates to:
  /// **'Safety centre'**
  String get safetyCentreTitle;

  /// TWINNIN UI redesign §3.5: the Safety Centre (provisional English; fr-CA pending the owner's final pass).
  ///
  /// In en, this message translates to:
  /// **'Support lines, blocking, reporting and help'**
  String get safetyCentreDetail;

  /// TWINNIN UI redesign §3.5: the Safety Centre (provisional English; fr-CA pending the owner's final pass).
  ///
  /// In en, this message translates to:
  /// **'Everything here is free, and stays open to you whatever else is happening with your account.'**
  String get safetyCentreIntro;

  /// TWINNIN UI redesign §3.5: the Safety Centre (provisional English; fr-CA pending the owner's final pass).
  ///
  /// In en, this message translates to:
  /// **'Get help now'**
  String get safetyCentreGetHelp;

  /// TWINNIN UI redesign §3.5: the Safety Centre (provisional English; fr-CA pending the owner's final pass).
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get safetyCentrePeople;

  /// TWINNIN UI redesign §3.5: the Safety Centre (provisional English; fr-CA pending the owner's final pass).
  ///
  /// In en, this message translates to:
  /// **'Your account'**
  String get safetyCentreAccount;

  /// TWINNIN UI redesign §3.5: the Safety Centre (provisional English; fr-CA pending the owner's final pass).
  ///
  /// In en, this message translates to:
  /// **'Report or block someone'**
  String get safetyCentreReportTitle;

  /// TWINNIN UI redesign §3.5: the Safety Centre (provisional English; fr-CA pending the owner's final pass).
  ///
  /// In en, this message translates to:
  /// **'Open them in Connections and choose Safety, or use Safety inside a game.'**
  String get safetyCentreReportHow;

  /// Sign-in (owner, 2026-12-02): Sign in with Apple, offered on iOS only, and the note shown when both providers appear.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get accountApple;

  /// Sign-in (owner, 2026-12-02): Sign in with Apple, offered on iOS only, and the note shown when both providers appear.
  ///
  /// In en, this message translates to:
  /// **'Signing in with Google or Apple confirms your email address. It does not confirm your age.'**
  String get accountProviderNote;

  /// Welcome headline (owner, 2026-12-02), two lines styled separately: line 1 ivory, line 2 italic gold.
  ///
  /// In en, this message translates to:
  /// **'Less Swiping.'**
  String get welcomeHeadlineLess;

  /// Welcome headline (owner, 2026-12-02), two lines styled separately: line 1 ivory, line 2 italic gold.
  ///
  /// In en, this message translates to:
  /// **'More Sparking.'**
  String get welcomeHeadlineMore;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Let’s make your first impression'**
  String get profileOnboardTitle;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Share a few details so people get to know you before you match and play together.'**
  String get profileOnboardWhy;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'What should we call you?'**
  String get profileNamePrompt;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Enter your name'**
  String get profileNameEnter;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Your vibe in one line'**
  String get profileVibeLabel;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'A short line that shows your personality. Optional.'**
  String get profileVibePrompt;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Tell us a bit about yourself…'**
  String get profileVibeHint;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'My perfect weekend looks like…'**
  String get profileStarterWeekend;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'I’m into…'**
  String get profileStarterInto;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'You’ll find me…'**
  String get profileStarterFindMe;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Used for matching and is not shown as a label.'**
  String get profileIdentityPrompt;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Your name, your line and your photos are shown to people you match with.'**
  String get profileVisibilityShown;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'How you’ll appear'**
  String get profilePreviewLabel;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get profileContinue;

  /// About You redesign (owner, 2026-12-03): onboarding title, live preview, field prompts, line starters, progress. fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String profileStepOf(int step, int total);

  /// Interests redesign (owner, 2026-12-03). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Pick a few ({min} – {max}) to show what you’re into.'**
  String interestsIntro(int min, int max);

  /// Interests redesign (owner, 2026-12-03). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No interests selected} =1{1 interest selected} other{{count} interests selected}}'**
  String interestsSelected(int count);

  /// Unified profile redesign (owner, 2026-12-05). You tab: the primary destination.
  ///
  /// In en, this message translates to:
  /// **'Edit your story'**
  String get youEditStoryCard;

  /// Unified profile redesign (owner, 2026-12-05). You tab card detail.
  ///
  /// In en, this message translates to:
  /// **'Photos, questions, about you and your Secret Spark'**
  String get youEditStoryCardDetail;

  /// Unified profile redesign (owner, 2026-12-05). You tab destination.
  ///
  /// In en, this message translates to:
  /// **'Safety & privacy'**
  String get youSafetyPrivacyCard;

  /// Unified profile redesign (owner, 2026-12-05). You tab card detail.
  ///
  /// In en, this message translates to:
  /// **'Verification, blocked accounts, safety and your account'**
  String get youSafetyPrivacyCardDetail;

  /// Unified profile redesign (owner, 2026-12-05). You tab destination. 'Connect Minutes' is a product name.
  ///
  /// In en, this message translates to:
  /// **'Membership & Connect Minutes'**
  String get youMembershipCard;

  /// Unified profile redesign (owner, 2026-12-05). You tab card detail.
  ///
  /// In en, this message translates to:
  /// **'Your plan and what\'s included'**
  String get youMembershipCardDetail;

  /// Unified profile redesign (owner, 2026-12-05). The unified editor's title.
  ///
  /// In en, this message translates to:
  /// **'Edit your story'**
  String get editStoryTitle;

  /// Unified profile redesign (owner, 2026-12-05). Leaves the editor; every change is already saved.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get editStoryDone;

  /// Unified profile redesign (owner, 2026-12-05). Tab.
  ///
  /// In en, this message translates to:
  /// **'Build'**
  String get editStoryTabEdit;

  /// Unified profile redesign (owner, 2026-12-05). Tab.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get editStoryTabPreview;

  /// Unified profile redesign (owner, 2026-12-05). Section.
  ///
  /// In en, this message translates to:
  /// **'Your Scenes'**
  String get editStoryPhotosTitle;

  /// Unified profile redesign (owner, 2026-12-05). Section hint; a suggestion only.
  ///
  /// In en, this message translates to:
  /// **'Your first photo is your main photo. Your profile needs six.'**
  String get editStoryPhotosHint;

  /// Unified profile redesign (owner, 2026-12-05). Section.
  ///
  /// In en, this message translates to:
  /// **'Your Moments'**
  String get editStoryQuestionsTitle;

  /// Unified profile redesign (owner, 2026-12-05). Section hint; a suggestion only.
  ///
  /// In en, this message translates to:
  /// **'Answer in your own words. Your profile needs three answers.'**
  String get editStoryQuestionsHint;

  /// Unified profile redesign (owner, 2026-12-05). Opens the question editor.
  ///
  /// In en, this message translates to:
  /// **'Add an answer'**
  String get editStoryAddAnswer;

  /// Unified profile redesign (owner, 2026-12-05). Opens the question editor.
  ///
  /// In en, this message translates to:
  /// **'Edit, reorder or remove answers'**
  String get editStoryEditAnswers;

  /// Unified profile redesign (owner, 2026-12-05). Section.
  ///
  /// In en, this message translates to:
  /// **'About you'**
  String get editStoryAboutTitle;

  /// Unified profile redesign (owner, 2026-12-05). Group.
  ///
  /// In en, this message translates to:
  /// **'Identity & preferences'**
  String get editStoryGroupIdentity;

  /// Unified profile redesign (owner, 2026-12-05). Group.
  ///
  /// In en, this message translates to:
  /// **'Lifestyle & background'**
  String get editStoryGroupLifestyle;

  /// Unified profile redesign (owner, 2026-12-05). Group.
  ///
  /// In en, this message translates to:
  /// **'Personal details'**
  String get editStoryGroupDetails;

  /// Unified profile redesign (owner, 2026-12-05). Row.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get editStoryRowName;

  /// Unified profile redesign (owner, 2026-12-05). Row (read-only: the server computes it).
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get editStoryRowAge;

  /// Unified profile redesign (owner, 2026-12-05). Age row value: it cannot be edited here.
  ///
  /// In en, this message translates to:
  /// **'From your date of birth'**
  String get editStoryAgeValue;

  /// Unified profile redesign (owner, 2026-12-05). Row.
  ///
  /// In en, this message translates to:
  /// **'About me'**
  String get editStoryRowBio;

  /// Unified profile redesign (owner, 2026-12-05). Row.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get editStoryRowGender;

  /// Unified profile redesign (owner, 2026-12-05). Row: who you'd like to meet, ages and distance.
  ///
  /// In en, this message translates to:
  /// **'Dating preferences'**
  String get editStoryRowPreferences;

  /// Unified profile redesign (owner, 2026-12-05). Row: the game intensity ceiling.
  ///
  /// In en, this message translates to:
  /// **'Comfort level'**
  String get editStoryRowComfort;

  /// Unified profile redesign (owner, 2026-12-05). Row.
  ///
  /// In en, this message translates to:
  /// **'Interests'**
  String get editStoryRowInterests;

  /// Unified profile redesign (owner, 2026-12-05). Row: shown as a band, or hidden in preferences.
  ///
  /// In en, this message translates to:
  /// **'Approximate distance'**
  String get editStoryRowDistance;

  /// Unified profile redesign (owner, 2026-12-05). Row value.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get editStoryNotSet;

  /// Unified profile redesign (owner, 2026-12-05). Row value.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{None chosen} =1{1 chosen} other{{count} chosen}}'**
  String editStoryInterestsCount(int count);

  /// Unified profile redesign (owner, 2026-12-05). Visibility: the server serves this to people you're shown to.
  ///
  /// In en, this message translates to:
  /// **'Shown on your story'**
  String get editStoryShown;

  /// Unified profile redesign (owner, 2026-12-05). Visibility: never shown to anyone.
  ///
  /// In en, this message translates to:
  /// **'Private — used for matching'**
  String get editStoryPrivate;

  /// Unified profile redesign (owner, 2026-12-05). Visibility for distance (rule 43).
  ///
  /// In en, this message translates to:
  /// **'Shown as a distance range, never a location. You can hide it.'**
  String get editStoryDistanceVisibility;

  /// Unified profile redesign (owner, 2026-12-05). Preview: only photos others can actually be shown appear.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One photo waiting for review isn\'t shown here.} other{{count} photos waiting for review aren\'t shown here.}}'**
  String editStoryPreviewWaiting(int count);

  /// Unified profile redesign (owner, 2026-12-05). Photo action.
  ///
  /// In en, this message translates to:
  /// **'View photo'**
  String get photoActionView;

  /// Unified profile redesign (owner, 2026-12-05). Owner copy: the replace/remove dialog.
  ///
  /// In en, this message translates to:
  /// **'Update your photo?'**
  String get photoUpdateTitle;

  /// Unified profile redesign (owner, 2026-12-05). Owner copy. 'Chemistry Story' is a feature name.
  ///
  /// In en, this message translates to:
  /// **'Choose how you\'d like to update your Chemistry Story.'**
  String get photoUpdateBody;

  /// Unified profile redesign (owner, 2026-12-05). Dialog action.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get photoUpdateCancel;

  /// Unified profile redesign (owner, 2026-12-05). The consequence of removing the last approved photo (readiness needs one approved photo).
  ///
  /// In en, this message translates to:
  /// **'This is your only approved photo. Until another one is approved, your profile won\'t be shown in Discover.'**
  String get photoUpdateLastApproved;

  /// Unified profile redesign (owner, 2026-12-05). Screen title.
  ///
  /// In en, this message translates to:
  /// **'Safety & privacy'**
  String get safetyPrivacyTitle;

  /// Unified profile redesign (owner, 2026-12-05). Group.
  ///
  /// In en, this message translates to:
  /// **'Verification'**
  String get safetyPrivacyVerification;

  /// Unified profile redesign (owner, 2026-12-05). Group.
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get safetyPrivacySafety;

  /// Unified profile redesign (owner, 2026-12-05). Group.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get safetyPrivacyAccount;

  /// Unified profile redesign (owner, 2026-12-05). Screen title.
  ///
  /// In en, this message translates to:
  /// **'Membership & Connect Minutes'**
  String get membershipTitle;

  /// Unified profile redesign (owner, 2026-12-05). Label.
  ///
  /// In en, this message translates to:
  /// **'Your plan'**
  String get membershipPlanLabel;

  /// Unified profile redesign (owner, 2026-12-05). The plan when the server reports no entitlement.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get membershipFree;

  /// Unified profile redesign (owner, 2026-12-05). The plan when the server reports an entitlement (keys are opaque).
  ///
  /// In en, this message translates to:
  /// **'Membership active'**
  String get membershipActive;

  /// Unified profile redesign (owner, 2026-12-05). Never a guessed plan.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t load your plan. Try again later.'**
  String get membershipLoadFailed;

  /// Unified profile redesign (owner, 2026-12-05). Heading.
  ///
  /// In en, this message translates to:
  /// **'Included for everyone'**
  String get membershipIncluded;

  /// Unified profile redesign (owner, 2026-12-05). Included item.
  ///
  /// In en, this message translates to:
  /// **'Compatibility games'**
  String get membershipGames;

  /// Unified profile redesign (owner, 2026-12-05). Included item. 'Keep Talking' is the game's mutual decision.
  ///
  /// In en, this message translates to:
  /// **'Text chat after you both choose Keep Talking'**
  String get membershipChat;

  /// Unified profile redesign (owner, 2026-12-05). Included item — true today; calls are not charged.
  ///
  /// In en, this message translates to:
  /// **'Voice and video calls with your connections'**
  String get membershipCalls;

  /// Unified profile redesign (owner, 2026-12-05). The one optional subscription (not offered yet).
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get membershipPremium;

  /// Unified profile redesign (owner, 2026-12-05). Never a price, never a countdown.
  ///
  /// In en, this message translates to:
  /// **'One optional subscription. It isn\'t offered yet.'**
  String get membershipPremiumNote;

  /// Unified profile redesign (owner, 2026-12-05). Product name.
  ///
  /// In en, this message translates to:
  /// **'Connect Minutes'**
  String get membershipMinutes;

  /// Unified profile redesign (owner, 2026-12-05). Never a fabricated balance.
  ///
  /// In en, this message translates to:
  /// **'Your balance will appear here once they\'re available.'**
  String get membershipMinutesNote;

  /// Unified profile redesign (owner, 2026-12-05). Status pill.
  ///
  /// In en, this message translates to:
  /// **'Not available yet'**
  String get membershipNotYet;

  /// CR-075: profile minimums (six public photos, three answers).
  ///
  /// In en, this message translates to:
  /// **'Photos: {count}/{total}'**
  String requirementsPhotos(int count, int total);

  /// CR-075: profile minimums (six public photos, three answers).
  ///
  /// In en, this message translates to:
  /// **'Questions: {count}/{total}'**
  String requirementsQuestions(int count, int total);

  /// CR-075: profile minimums (six public photos, three answers).
  ///
  /// In en, this message translates to:
  /// **'Checking your profile…'**
  String get requirementsChecking;

  /// CR-075: profile minimums (six public photos, three answers).
  ///
  /// In en, this message translates to:
  /// **'Your profile is complete.'**
  String get requirementsComplete;

  /// CR-075: profile minimums (six public photos, three answers).
  ///
  /// In en, this message translates to:
  /// **'Add {photos} photos and answer {questions} questions to finish your profile.'**
  String requirementsNeeded(int photos, int questions);

  /// CR-075: profile minimums (six public photos, three answers).
  ///
  /// In en, this message translates to:
  /// **'Your photos count now. You\'ll appear in Discover once all {photos} are approved.'**
  String requirementsWaiting(int photos);

  /// CR-075: profile minimums (six public photos, three answers).
  ///
  /// In en, this message translates to:
  /// **'Your profile is hidden from Discover until it has {photos} approved photos and {questions} answers.'**
  String requirementsHidden(int photos, int questions);

  /// CR-075: profile minimums (six public photos, three answers).
  ///
  /// In en, this message translates to:
  /// **'Add {count} photos to continue. You can change them any time.'**
  String requirementsPhotosStep(int count);

  /// CR-075: profile minimums (six public photos, three answers).
  ///
  /// In en, this message translates to:
  /// **'Your profile needs {count} photos. Add a replacement to stay in Discover.'**
  String photoUpdateRequired(int count);

  /// CR-075: profile minimums (six public photos, three answers).
  ///
  /// In en, this message translates to:
  /// **'Your profile needs {count} answers. Choose a replacement to stay in Discover.'**
  String promptsRequired(int count);

  /// CR-075: profile minimums (six public photos, three answers).
  ///
  /// In en, this message translates to:
  /// **'Finish your profile'**
  String get finishProfileTitle;

  /// CR-075: profile minimums (six public photos, three answers).
  ///
  /// In en, this message translates to:
  /// **'Finish your story'**
  String get finishProfileAction;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Meet through games, discover your chemistry, and connect when it feels right.'**
  String get welcomeSupporting;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Start your story.'**
  String get authStartTitle;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Choose a secure way to continue.'**
  String get authStartSubtitle;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'We text a code to verify it. Your number is never shown to other members.'**
  String get authPhonePrivate;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Check your phone.'**
  String get authCodeTitle;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'The code only confirms this number is yours. It is never shared.'**
  String get authCodePrivate;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'When’s your birthday?'**
  String get authDobTitle;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Build your story.'**
  String get storyOverviewTitle;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'People discover you as a story: your photos, with your answers in between. Three parts, a few minutes.'**
  String get storyOverviewBody;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Your Scenes'**
  String get storyOverviewScenes;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Six photos. The first is your opening scene.'**
  String get storyOverviewScenesBody;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Your Moments'**
  String get storyOverviewMoments;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Three answers that give people something worth asking about.'**
  String get storyOverviewMomentsBody;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Your Preview'**
  String get storyOverviewPreview;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'See your story exactly as others will.'**
  String get storyOverviewPreviewBody;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Start building'**
  String get storyOverviewStart;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Your Scenes'**
  String get scenesTitle;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Arrange the moments people discover. Your first photo is your opening scene.'**
  String get scenesIntro;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Add scene'**
  String get scenesAdd;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Continue building'**
  String get scenesContinue;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'What You’re Looking For'**
  String get editStoryLookingTitle;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Who, how far, and your comfort level — private'**
  String get editStoryLookingSummary;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Story Order'**
  String get editStoryOrderTitle;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'How people discover you, scene by scene'**
  String get editStoryOrderSummary;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Your opening scene comes first, then your first answer, your second scene, your other two answers, and the rest of your scenes. Reorder your scenes and answers above to change it.'**
  String get editStoryOrderBody;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Open Story'**
  String get coverOpenStory;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String coverMoreInterests(int count);

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Send a Spark?'**
  String get sparkSheetTitle;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'A Spark tells {name} this caught your attention. It doesn’t open a chat — if you both spark, you’ll play together first.'**
  String sparkSheetBody(String name);

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Send Spark'**
  String get sparkSheetSend;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get sparkSheetCancel;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'You both sparked.'**
  String get matchSparkedTitle;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Now discover how you connect.'**
  String get matchSparkedBody;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Choose your first game'**
  String get matchFirstGame;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get matchNotNow;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Your photo'**
  String get matchYourPhoto;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'{name}’s photo'**
  String matchTheirPhoto(String name);

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Choose a game'**
  String get playSectionChoose;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get duoYou;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'A little more, shared by choice.'**
  String get secretTeaserHeadline;

  /// CR-076 Chemistry Theatre (owner, 2026-12-05).
  ///
  /// In en, this message translates to:
  /// **'Preview story'**
  String get youPreviewStory;

  /// Discover landing: the screen-reader label of the Pass control. Never negative (rule 24).
  ///
  /// In en, this message translates to:
  /// **'Pass on this profile'**
  String get discoverPassProfile;

  /// Discover story (owner, 2026-12-09): the label over the person's own bio, inside First Impression.
  ///
  /// In en, this message translates to:
  /// **'In their words'**
  String get storyInTheirWords;

  /// Discover story, Let's Connect: step 1 of how a connection forms. Chat never opens on a Spark alone (rules 16, 78).
  ///
  /// In en, this message translates to:
  /// **'You both Spark'**
  String get storyFlowBothSpark;

  /// Discover story, Let's Connect: step 2.
  ///
  /// In en, this message translates to:
  /// **'Play together'**
  String get storyFlowPlay;

  /// Discover story, Let's Connect: step 3. A private decision; never says who chose.
  ///
  /// In en, this message translates to:
  /// **'Both choose Keep Talking'**
  String get storyFlowKeepTalking;

  /// Discover story, Let's Connect: step 4.
  ///
  /// In en, this message translates to:
  /// **'Chat unlocks'**
  String get storyFlowChat;

  /// Discover story (owner, 2026-12-09): the Chemistry Cue, shown ONLY when the server marks an interest as shared. A fact, never a score.
  ///
  /// In en, this message translates to:
  /// **'You both enjoy {interest}'**
  String storySharedInterest(String interest);

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Relationship'**
  String get detailsRelationship;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Lifestyle'**
  String get detailsLifestyle;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get detailsBackground;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Gender identity'**
  String get detailGender;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Pronouns'**
  String get detailPronouns;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Orientation'**
  String get detailOrientation;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Interested in'**
  String get detailInterestedIn;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Looking for'**
  String get detailIntent;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Relationship style'**
  String get detailRelationshipStyle;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Children'**
  String get detailChildren;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Want children'**
  String get detailFamilyPlans;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Smoking'**
  String get detailSmoking;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Drinking'**
  String get detailDrinking;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Cannabis'**
  String get detailCannabis;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get detailHeight;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Job / occupation'**
  String get detailOccupation;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Education'**
  String get detailEducation;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Religion / beliefs'**
  String get detailReligion;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Ethnicity / heritage'**
  String get detailEthnicity;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Hometown'**
  String get detailHometown;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Languages'**
  String get detailLanguages;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get detailAge;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Based on your date of birth'**
  String get detailAgeHelper;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Describe in your own words'**
  String get detailSelfDescribeHint;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'You can change your gender identity once every 90 days.'**
  String get detailGenderTooSoon;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'That didn’t save. Please try again.'**
  String get detailSaveFailed;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'For example, Teacher'**
  String get detailOccupationHint;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'A city or region — never an address'**
  String get detailHometownHint;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Private unless you choose to show it.'**
  String get detailSensitiveNote;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'At a glance'**
  String get glanceTitle;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Trans'**
  String get glanceTrans;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'Add what you’re looking for to appear in Discover.'**
  String get requirementsIntent;

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'{cm} cm'**
  String detailHeightCm(int cm);

  /// CR-079 About You (owner, 2026-12-09).
  ///
  /// In en, this message translates to:
  /// **'{feet} ft {inches} in'**
  String detailHeightFtIn(int feet, int inches);

  /// CR-079 About You (owner, 2026-12-09). A lifestyle fact in At a glance, e.g. 'Smoking: Never'.
  ///
  /// In en, this message translates to:
  /// **'{field}: {value}'**
  String glanceFieldValue(String field, String value);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, he_him{He/Him} she_her{She/Her} they_them{They/Them} he_they{He/They} she_they{She/They} self_describe{Self-describe} prefer_not_to_show{Prefer not to show} other{}}'**
  String optPronouns(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, straight{Straight} gay{Gay} lesbian{Lesbian} bisexual{Bisexual} pansexual{Pansexual} asexual{Asexual} queer{Queer} self_describe{Self-describe} prefer_not_to_say{Prefer not to say} other{}}'**
  String optOrientation(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, long_term{Long-term relationship} short_term{Short-term dating} open_to_either{Open to either} friends_first{Friendship / connection} not_sure{Figuring it out} other{}}'**
  String optIntent(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, monogamous{Monogamous} non_monogamous{Non-monogamous} open_relationship{Open relationship} polyamorous{Polyamorous} exploring{Exploring} prefer_not_to_say{Prefer not to say} other{}}'**
  String optRelationshipStyle(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, have{Have children} dont_have{Don’t have children} prefer_not_to_say{Prefer not to say} other{}}'**
  String optChildren(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, want{Want children} dont_want{Don’t want children} open{Open to it} unsure{Unsure} prefer_not_to_say{Prefer not to say} other{}}'**
  String optFamilyPlans(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, never{Never} occasionally{Occasionally} socially{Socially} regularly{Regularly} trying_to_quit{Trying to quit} prefer_not_to_say{Prefer not to say} other{}}'**
  String optSmoking(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, never{Never} occasionally{Occasionally} socially{Socially} regularly{Regularly} sober{Sober} prefer_not_to_say{Prefer not to say} other{}}'**
  String optDrinking(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, never{Never} occasionally{Occasionally} socially{Socially} regularly{Regularly} prefer_not_to_say{Prefer not to say} other{}}'**
  String optCannabis(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, high_school{High school} college{College} university{University} graduate{Graduate degree} trade{Trade / vocational} other_education{Other} prefer_not_to_say{Prefer not to say} other{}}'**
  String optEducation(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, agnostic{Agnostic} atheist{Atheist} buddhist{Buddhist} christian{Christian} hindu{Hindu} jewish{Jewish} muslim{Muslim} sikh{Sikh} spiritual{Spiritual} self_describe{Self-describe} prefer_not_to_say{Prefer not to say} other{}}'**
  String optReligion(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, black{Black} east_asian{East Asian} south_asian{South Asian} southeast_asian{Southeast Asian} hispanic_latino{Hispanic / Latino} middle_eastern_north_african{Middle Eastern / North African} indigenous{Indigenous} pacific_islander{Pacific Islander} white{White} self_describe{Self-describe} prefer_not_to_say{Prefer not to say} other{}}'**
  String optEthnicity(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, en{English} fr{French} es{Spanish} hi{Hindi} pa{Punjabi} zh{Mandarin} yue{Cantonese} ar{Arabic} tl{Tagalog} pt{Portuguese} it{Italian} de{German} ur{Urdu} vi{Vietnamese} ko{Korean} ja{Japanese} ru{Russian} fa{Persian} ta{Tamil} gu{Gujarati} bn{Bengali} pl{Polish} uk{Ukrainian} el{Greek} tr{Turkish} he{Hebrew} asl{ASL} other{}}'**
  String optLanguage(String code);

  /// CR-079 About You (owner, 2026-12-09). Option labels by stored code.
  ///
  /// In en, this message translates to:
  /// **'{code, select, women{Women} men{Men} unspecified{Non-binary people} everyone{Everyone} other{}}'**
  String optInterestedIn(String code);

  /// CR-079 About You (owner, 2026-12-09). M0 10.1.
  ///
  /// In en, this message translates to:
  /// **'Genderqueer'**
  String get identityGenderqueer;

  /// CR-079 About You (owner, 2026-12-09). M0 10.1.
  ///
  /// In en, this message translates to:
  /// **'Bigender'**
  String get identityBigender;

  /// CR-079 About You (owner, 2026-12-09). Under the gender Show switch: matching always uses it.
  ///
  /// In en, this message translates to:
  /// **'Always used to decide who you see, shown or not.'**
  String get detailGenderMatchingNote;

  /// CR-079 Profile Details redesign (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Profile details'**
  String get profileDetailsTitle;

  /// CR-079 Profile Details redesign (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Open profile details'**
  String get profileDetailsOpen;

  /// CR-079 Profile Details redesign (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Essentials'**
  String get detailsEssentials;

  /// CR-079 Profile Details redesign (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get privacyPrivate;

  /// CR-079 Profile Details redesign (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get detailVisibility;

  /// CR-079 Profile Details redesign (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Show on my story'**
  String get detailShowOnStory;

  /// CR-079 Profile Details redesign (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Keep private'**
  String get detailKeepPrivate;

  /// CR-079 Profile Details redesign (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Complete your essentials'**
  String get completeProfileTitle;

  /// CR-079 Profile Details redesign (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Add what you’re looking for'**
  String get completeProfileIntent;

  /// CR-079 Profile Details redesign (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Add a few words to use Self-describe. Nothing was changed.'**
  String get detailSelfNeeded;

  /// CR-079 Profile Details redesign (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Shown with your name on your story.'**
  String get detailAgePublicNote;

  /// CR-079 Profile Details redesign (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Private — never shown on your story.'**
  String get detailPrivateAlways;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Profile essentials {done}/{total}'**
  String profileEssentialsCount(int done, int total);

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Profile essentials complete'**
  String get profileEssentialsComplete;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Still to add: {fields}'**
  String profileEssentialsMissing(String fields);

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Add more about you'**
  String get detailsAddMoreTitle;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Optional details can help people get to know you better.'**
  String get detailsAddMoreBody;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Optional identity'**
  String get detailsIdentity;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Visible'**
  String get statusVisible;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Matching only'**
  String get statusMatchingOnly;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get statusRecommended;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Approximate location'**
  String get detailLocation;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Shown on your story whenever it’s set, so people know what you’re looking for.'**
  String get detailIntentPublicNote;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'More about my gender'**
  String get detailMoreAboutGender;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Show that I’m trans'**
  String get detailShowTrans;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Optional and off unless you turn it on. Never used for matching, and never assumed from anything else.'**
  String get detailShowTransHint;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Optional, and private unless you choose to show it. You can change this any time.'**
  String get detailSensitiveFirst;

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'{code, select, never{Non-smoker} occasionally{Smokes occasionally} socially{Social smoker} regularly{Smoker} trying_to_quit{Trying to quit smoking} other{}}'**
  String glanceSmoking(String code);

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'{code, select, never{Doesn’t drink} occasionally{Drinks occasionally} socially{Social drinker} regularly{Drinks regularly} sober{Sober} other{}}'**
  String glanceDrinking(String code);

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'{code, select, never{No cannabis} occasionally{Cannabis occasionally} socially{Cannabis socially} regularly{Cannabis regularly} other{}}'**
  String glanceCannabis(String code);

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'{code, select, have{Has children} dont_have{No children} other{}}'**
  String glanceChildren(String code);

  /// CR-079 amendment 2 — field classification (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'{code, select, want{Wants children} dont_want{Doesn’t want children} open{Open to children} unsure{Unsure about children} other{}}'**
  String glanceFamilyPlans(String code);

  /// 0137 — no request until the profile essentials are complete (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Finish your profile essentials first'**
  String get essentialsGateTitle;

  /// 0137 — no request until the profile essentials are complete (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'You can send a Spark or use Play now once your profile essentials are complete.'**
  String get essentialsGateBody;

  /// 0137 — no request until the profile essentials are complete (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Complete my profile'**
  String get essentialsGateAction;

  /// 0137 — no request until the profile essentials are complete (owner, 2026-12-10).
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get essentialsGateLater;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Create Your {spark} Profile'**
  String profileSparkHeading(String spark);

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Spark'**
  String get profileSparkWord;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'A few quick details to help the right people connect with you.'**
  String get profileSparkIntro;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Your gender'**
  String get profileGenderLabel;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Select your gender'**
  String get profileGenderSelect;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Your Spark Line'**
  String get profileSparkLineTitle;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'One line that shows your vibe.'**
  String get profileSparkLineSub;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Finish the thought…'**
  String get profileSparkAnswerHint;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'In your own words'**
  String get profileSparkOwnWords;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Perfect weekend'**
  String get profileSparkChipWeekend;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Own words'**
  String get profileSparkChipOwn;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Previous prompt'**
  String get profileSparkPrevious;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Next prompt'**
  String get profileSparkNext;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get profileSparkPreview;

  /// Spark Profile redesign of About you (Neon Heart, 2026-12-10). fr-CA draft, PENDING the owner's end-of-project review.
  ///
  /// In en, this message translates to:
  /// **'Your Spark Line will appear here.'**
  String get profileSparkPreviewEmpty;

  /// Profile Experience redesign (2026-12-10). Profile Dashboard: the filter icon's label and the Dating Preferences title.
  ///
  /// In en, this message translates to:
  /// **'Dating Preferences'**
  String get profileHubDatingPrefs;

  /// Profile Experience redesign (2026-12-10). Profile Dashboard: the gear icon's label and the Account Settings title.
  ///
  /// In en, this message translates to:
  /// **'Account Settings'**
  String get profileHubAccountSettings;

  /// Profile Experience redesign (2026-12-10). Profile Dashboard: the pencil on the photo and the Edit Story card.
  ///
  /// In en, this message translates to:
  /// **'Edit Story'**
  String get profileHubEditStory;

  /// Profile Experience redesign (2026-12-10). Profile Dashboard section heading.
  ///
  /// In en, this message translates to:
  /// **'Manage Your Profile'**
  String get profileHubManage;

  /// Profile Experience redesign (2026-12-10). Edit Story card subtitle.
  ///
  /// In en, this message translates to:
  /// **'Photos, Spark Line & prompts'**
  String get profileHubEditStoryDetail;

  /// Profile Experience redesign (2026-12-10). Dating Preferences card subtitle.
  ///
  /// In en, this message translates to:
  /// **'Who you want to meet'**
  String get profileHubDatingPrefsDetail;

  /// Profile Experience redesign (2026-12-10). Safety & privacy row subtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage your privacy and safety'**
  String get profileHubSafetyDetail;

  /// Profile Experience redesign (2026-12-10). Account Settings row subtitle.
  ///
  /// In en, this message translates to:
  /// **'Personal details, notifications & account'**
  String get profileHubAccountDetail;

  /// Profile Experience redesign (2026-12-10). Shown under the name when the person has no Spark Line yet; opens Edit Story.
  ///
  /// In en, this message translates to:
  /// **'Add your Spark Line'**
  String get profileHubSparkInvite;

  /// Profile Experience redesign (2026-12-10). Accessibility label of the empty avatar; opens Edit Story.
  ///
  /// In en, this message translates to:
  /// **'Add a photo'**
  String get profileHubPhotoMissing;

  /// Profile Experience redesign (2026-12-10). Dating Preferences intro heading.
  ///
  /// In en, this message translates to:
  /// **'Find your kind of connection'**
  String get datingPrefsIntroTitle;

  /// Profile Experience redesign (2026-12-10). Dating Preferences intro line.
  ///
  /// In en, this message translates to:
  /// **'Choose who you\'d like to meet.'**
  String get datingPrefsIntroBody;

  /// Profile Experience redesign (2026-12-10). Dating Preferences group heading.
  ///
  /// In en, this message translates to:
  /// **'Who you\'re looking for'**
  String get datingPrefsWho;

  /// Profile Experience redesign (2026-12-10). Dating Preferences group heading.
  ///
  /// In en, this message translates to:
  /// **'Location and distance'**
  String get datingPrefsWhere;

  /// Profile Experience redesign (2026-12-10). Dating Preferences group heading for the game comfort level.
  ///
  /// In en, this message translates to:
  /// **'Games'**
  String get datingPrefsGames;

  /// Profile Experience redesign (2026-12-10). Dating Preferences row.
  ///
  /// In en, this message translates to:
  /// **'Age range'**
  String get datingPrefsAgeRange;

  /// Profile Experience redesign (2026-12-10). Age range value. Numbers only.
  ///
  /// In en, this message translates to:
  /// **'{min} – {max}'**
  String datingPrefsAgeValue(int min, int max);

  /// Profile Experience redesign (2026-12-10). Dating Preferences row.
  ///
  /// In en, this message translates to:
  /// **'Maximum distance'**
  String get datingPrefsDistance;

  /// Profile Experience redesign (2026-12-10). Distance visibility row value.
  ///
  /// In en, this message translates to:
  /// **'Your distance is shown'**
  String get datingPrefsDistanceShown;

  /// Profile Experience redesign (2026-12-10). Distance visibility row value.
  ///
  /// In en, this message translates to:
  /// **'Your distance is hidden'**
  String get datingPrefsDistanceHidden;

  /// Profile Experience redesign (2026-12-10). A row whose stored value could not be read. Never a guessed value.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load'**
  String get datingPrefsUnread;

  /// Profile Experience redesign (2026-12-10). Account Settings group heading.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get accountSettingsProfile;

  /// Profile Experience redesign (2026-12-10). Account Settings group heading: notifications, language, region.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get accountSettingsApp;

  /// Profile Experience redesign (2026-12-10). Account Settings row: opens Profile Details.
  ///
  /// In en, this message translates to:
  /// **'Personal details'**
  String get accountSettingsPersonal;

  /// Profile Experience redesign (2026-12-10). Account Settings row subtitle.
  ///
  /// In en, this message translates to:
  /// **'Gender, height, lifestyle and more'**
  String get accountSettingsPersonalDetail;

  /// CR-085 video verification (2026-12-11). Screen and row title.
  ///
  /// In en, this message translates to:
  /// **'Photo verification'**
  String get verifyTitle;

  /// CR-085 video verification (2026-12-11). Safety & privacy row subtitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your photos with a short video'**
  String get verifyRowDetail;

  /// CR-085 video verification (2026-12-11). Intro heading.
  ///
  /// In en, this message translates to:
  /// **'Show it\'s really you'**
  String get verifyIntroTitle;

  /// CR-085 video verification (2026-12-11). Intro body.
  ///
  /// In en, this message translates to:
  /// **'Record a short guided video. A Twinnin reviewer compares it with your approved photos. If it matches, your profile shows Photo verified.'**
  String get verifyIntroBody;

  /// CR-085 video verification (2026-12-11). Heading.
  ///
  /// In en, this message translates to:
  /// **'What happens to your video'**
  String get verifyWhatTitle;

  /// CR-085 video verification (2026-12-11). Retention and access.
  ///
  /// In en, this message translates to:
  /// **'It\'s used to check that you\'re the person in your photos, and a member of the Twinnin team reviews it. Your photo and video are kept with your account until you withdraw: withdrawing deletes them.'**
  String get verifyWhatBody;

  /// CR-085 video verification (2026-12-11). Biometric notice.
  ///
  /// In en, this message translates to:
  /// **'Your face on video is sensitive personal information. We never use it for anything else unless you choose to below.'**
  String get verifyBiometricNote;

  /// CR-085 video verification (2026-12-11). Withdrawal rights.
  ///
  /// In en, this message translates to:
  /// **'You can withdraw at any time in Safety & privacy. Withdrawing removes Photo verified and deletes anything we still hold.'**
  String get verifyWithdrawNote;

  /// CR-085 video verification (2026-12-11). Required consent checkbox.
  ///
  /// In en, this message translates to:
  /// **'Use my video to verify this account'**
  String get verifyConsentVideo;

  /// CR-085 video verification (2026-12-11). Marks the required consent.
  ///
  /// In en, this message translates to:
  /// **'Needed to verify'**
  String get verifyConsentVideoNeeded;

  /// CR-085 video verification (2026-12-11). Optional section heading.
  ///
  /// In en, this message translates to:
  /// **'Help improve verification (optional)'**
  String get verifyTrainingTitle;

  /// CR-085 video verification (2026-12-11). Optional consent checkbox, unchecked by default.
  ///
  /// In en, this message translates to:
  /// **'Allow Twinnin to use my approved capture to improve its verification models'**
  String get verifyConsentTraining;

  /// CR-085 video verification (2026-12-11). Training purpose.
  ///
  /// In en, this message translates to:
  /// **'If you agree, your photo and video are marked as allowed for training and testing Twinnin\'s verification models, and kept separately and securely for that use. Saying no changes nothing about your verification.'**
  String get verifyTrainingBody;

  /// CR-085 video verification (2026-12-11). Training retention and withdrawal.
  ///
  /// In en, this message translates to:
  /// **'It\'s kept only for the period our approved retention policy sets, then deleted. You can withdraw at any time: we delete your captures and stop using them, but a model already trained on them can\'t forget what it learned.'**
  String get verifyTrainingRetention;

  /// CR-085 video verification (2026-12-11). Reward explanation; shown only when the server offers it.
  ///
  /// In en, this message translates to:
  /// **'As a thank-you, contributing an approved capture earns one month of Premium, free. It doesn\'t renew.'**
  String get verifyRewardNote;

  /// CR-085 photo verification redesign (owner, 2026-12-12). The one-line introduction; the full explanation is behind How verification works.
  ///
  /// In en, this message translates to:
  /// **'Record a short guided video to confirm you match your profile photos.'**
  String get verifyIntroShort;

  /// CR-085 photo verification redesign (owner, 2026-12-12). Status under the required verification consent.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get verifyRequired;

  /// CR-085 photo verification redesign (owner, 2026-12-12). Opens the sheet with the full verification disclosure; also its title.
  ///
  /// In en, this message translates to:
  /// **'How verification works'**
  String get verifyHowItWorks;

  /// CR-085 photo verification redesign (owner, 2026-12-12). Heading of the OPTIONAL training section.
  ///
  /// In en, this message translates to:
  /// **'Help build a safer Twinnin'**
  String get verifyTrainingSection;

  /// CR-085 photo verification redesign (owner, 2026-12-12). The optional training consent; unchecked by default.
  ///
  /// In en, this message translates to:
  /// **'Allow my approved capture to help improve Twinnin verification'**
  String get verifyConsentTrainingShort;

  /// CR-085 photo verification redesign (owner, 2026-12-12). Under the optional consent. The reward needs an APPROVED contribution, never just the tick.
  ///
  /// In en, this message translates to:
  /// **'Optional · Get 1 month Premium after an approved contribution'**
  String get verifyTrainingOptional;

  /// CR-085 photo verification redesign (owner, 2026-12-12). Opens the sheet with the full training disclosure; also its title.
  ///
  /// In en, this message translates to:
  /// **'How will my data be used?'**
  String get verifyHowDataUsed;

  /// CR-085 video verification (2026-12-11). Primary action.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get verifyContinue;

  /// CR-085 video verification (2026-12-11). Pending heading.
  ///
  /// In en, this message translates to:
  /// **'We\'re reviewing your video'**
  String get verifyPendingTitle;

  /// CR-085 video verification (2026-12-11). Pending body.
  ///
  /// In en, this message translates to:
  /// **'A reviewer will compare it with your photos soon. You don\'t need to stay on this screen.'**
  String get verifyPendingBody;

  /// CR-085 video verification (2026-12-11). Verified heading.
  ///
  /// In en, this message translates to:
  /// **'Photo verified'**
  String get verifyVerifiedTitle;

  /// CR-085 video verification (2026-12-11). Verified body; rule 64.
  ///
  /// In en, this message translates to:
  /// **'Your profile shows that your photos are of you. This says nothing about your age or identity.'**
  String get verifyVerifiedBody;

  /// CR-085 video verification (2026-12-11). Rejected heading.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t verify you this time'**
  String get verifyRejectedTitle;

  /// CR-085 video verification (2026-12-11). Reason.
  ///
  /// In en, this message translates to:
  /// **'Your face wasn\'t clearly visible.'**
  String get verifyReasonFaceNotVisible;

  /// CR-085 video verification (2026-12-11). Reason.
  ///
  /// In en, this message translates to:
  /// **'The video didn\'t match your photos.'**
  String get verifyReasonNotMatching;

  /// CR-085 video verification (2026-12-11). Reason.
  ///
  /// In en, this message translates to:
  /// **'The prompts weren\'t followed.'**
  String get verifyReasonPromptsNotFollowed;

  /// CR-085 video verification (2026-12-11). Reason.
  ///
  /// In en, this message translates to:
  /// **'The video was too dark or blurry.'**
  String get verifyReasonPoorQuality;

  /// CR-085 video verification (2026-12-11). Reason.
  ///
  /// In en, this message translates to:
  /// **'Something else didn\'t work.'**
  String get verifyReasonOther;

  /// CR-085 video verification (2026-12-11). Retry action.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get verifyTryAgain;

  /// CR-085 video verification (2026-12-11). Feature closed heading.
  ///
  /// In en, this message translates to:
  /// **'Not available yet'**
  String get verifyNotAvailableTitle;

  /// CR-085 video verification (2026-12-11). Feature closed body.
  ///
  /// In en, this message translates to:
  /// **'Photo verification isn\'t offered yet. Nothing is missing from your account.'**
  String get verifyNotAvailableBody;

  /// CR-085 video verification (2026-12-11). Withdraw action.
  ///
  /// In en, this message translates to:
  /// **'Withdraw verification consent'**
  String get verifyWithdrawVideo;

  /// CR-085 video verification (2026-12-11). Withdraw action.
  ///
  /// In en, this message translates to:
  /// **'Stop contributing to model training'**
  String get verifyWithdrawTraining;

  /// CR-085 video verification (2026-12-11). Confirm heading.
  ///
  /// In en, this message translates to:
  /// **'Withdraw your consent?'**
  String get verifyWithdrawHeadline;

  /// CR-085 video verification (2026-12-11). Confirm body.
  ///
  /// In en, this message translates to:
  /// **'We\'ll delete what we hold right away. You can verify again later.'**
  String get verifyWithdrawBody;

  /// CR-085 video verification (2026-12-11). Confirm action.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get verifyWithdrawAction;

  /// CR-085 video verification (2026-12-11). Result.
  ///
  /// In en, this message translates to:
  /// **'Your consent is withdrawn.'**
  String get verifyWithdrawn;

  /// CR-085 video verification (2026-12-11). Reward action.
  ///
  /// In en, this message translates to:
  /// **'Claim your free month of Premium'**
  String get verifyRewardRedeem;

  /// CR-085 video verification (2026-12-11). Reward result.
  ///
  /// In en, this message translates to:
  /// **'Premium is yours until {date}.'**
  String verifyRewardRedeemed(String date);

  /// CR-085 video verification (2026-12-11). Generic failure.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get verifyFailed;

  /// CR-085 video verification (2026-12-11). Refusal no_approved_photo.
  ///
  /// In en, this message translates to:
  /// **'Add an approved photo first, so there\'s something to compare with.'**
  String get verifyNoPhoto;

  /// CR-085 video verification (2026-12-11). Refusal too_many_attempts.
  ///
  /// In en, this message translates to:
  /// **'You\'ve tried several times today. Try again tomorrow.'**
  String get verifyTooMany;

  /// CR-086 guided capture (2026-12-11). Capture intro heading.
  ///
  /// In en, this message translates to:
  /// **'A photo, then a short video'**
  String get capIntroTitle;

  /// CR-086 guided capture (2026-12-11). Capture intro body.
  ///
  /// In en, this message translates to:
  /// **'First the camera takes a clear photo of you on its own, then a short video while you turn your head. Find good, even light in front of you and hold your phone at eye level.'**
  String get capIntroBody;

  /// CR-086 guided capture (2026-12-11). Opens the camera.
  ///
  /// In en, this message translates to:
  /// **'Open camera'**
  String get capOpenCamera;

  /// CR-086 guided capture (2026-12-11). Switches camera.
  ///
  /// In en, this message translates to:
  /// **'Flip camera'**
  String get capFlip;

  /// CR-086 guided capture (2026-12-11). Camera label.
  ///
  /// In en, this message translates to:
  /// **'Front camera'**
  String get capCameraFront;

  /// CR-086 guided capture (2026-12-11). Camera label.
  ///
  /// In en, this message translates to:
  /// **'Back camera'**
  String get capCameraBack;

  /// CR-086 guided capture (2026-12-11). Camera selector label.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get capChooseCamera;

  /// CR-086 guided capture (2026-12-11). Error.
  ///
  /// In en, this message translates to:
  /// **'No camera was found on this device.'**
  String get capErrNoCamera;

  /// CR-086 guided capture (2026-12-11). Error.
  ///
  /// In en, this message translates to:
  /// **'Twinnin needs your permission to use the camera. Allow it, then try again.'**
  String get capErrDenied;

  /// CR-086 guided capture (2026-12-11). Error.
  ///
  /// In en, this message translates to:
  /// **'Camera access is turned off for Twinnin. Turn it on in your device settings, then try again.'**
  String get capErrBlocked;

  /// CR-086 guided capture (2026-12-11). Error.
  ///
  /// In en, this message translates to:
  /// **'Another app is using the camera. Close it, then try again.'**
  String get capErrInUse;

  /// CR-086 guided capture (2026-12-11). Error.
  ///
  /// In en, this message translates to:
  /// **'The camera couldn\'t start. Try again.'**
  String get capErrFailed;

  /// CR-086 guided capture (2026-12-11). Error.
  ///
  /// In en, this message translates to:
  /// **'The video was too large to send. Try again with a quicker take.'**
  String get capErrTooLarge;

  /// CR-086 guided capture (2026-12-11). Retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get capRetry;

  /// CR-086 guided capture (2026-12-11). Heading.
  ///
  /// In en, this message translates to:
  /// **'Step 1 of 2: your photo'**
  String get capSelfieTitle;

  /// CR-086 guided capture (2026-12-11). Heading.
  ///
  /// In en, this message translates to:
  /// **'Step 2 of 2: your video'**
  String get capVideoTitle;

  /// CR-086 guided capture (2026-12-11). Hint.
  ///
  /// In en, this message translates to:
  /// **'Too dark: face a brighter, even light'**
  String get capTooDark;

  /// CR-086 guided capture (2026-12-11). Hint.
  ///
  /// In en, this message translates to:
  /// **'Too bright: move out of direct light'**
  String get capTooBright;

  /// CR-086 guided capture (2026-12-11). Hint.
  ///
  /// In en, this message translates to:
  /// **'Put your face in the oval'**
  String get capNoFace;

  /// CR-086 guided capture (2026-12-11). Hint.
  ///
  /// In en, this message translates to:
  /// **'Only you should be in the frame'**
  String get capMultipleFaces;

  /// CR-086 guided capture (2026-12-11). Hint.
  ///
  /// In en, this message translates to:
  /// **'Move closer'**
  String get capMoveCloser;

  /// CR-086 guided capture (2026-12-11). Hint.
  ///
  /// In en, this message translates to:
  /// **'Move back'**
  String get capMoveBack;

  /// CR-086 guided capture (2026-12-11). Hint.
  ///
  /// In en, this message translates to:
  /// **'Centre your face'**
  String get capCentre;

  /// CR-086 guided capture (2026-12-11). Hint.
  ///
  /// In en, this message translates to:
  /// **'Look straight at the camera'**
  String get capLookStraight;

  /// CR-086 guided capture (2026-12-11). Hint.
  ///
  /// In en, this message translates to:
  /// **'Keep your eyes open'**
  String get capOpenEyes;

  /// CR-086 guided capture (2026-12-11). Hint.
  ///
  /// In en, this message translates to:
  /// **'Hold still…'**
  String get capHold;

  /// CR-086 guided capture (2026-12-11). Selfie done.
  ///
  /// In en, this message translates to:
  /// **'Photo taken'**
  String get capSelfieTaken;

  /// CR-086 guided capture (2026-12-11). Between steps.
  ///
  /// In en, this message translates to:
  /// **'Next, a short video. Turn your head when asked, then come back to the centre.'**
  String get capSelfieNext;

  /// CR-086 guided capture (2026-12-11). Starts recording.
  ///
  /// In en, this message translates to:
  /// **'Start video'**
  String get capStartVideo;

  /// CR-086 guided capture (2026-12-11). Manual mode.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get capTakePhoto;

  /// CR-086 guided capture (2026-12-11). Video baseline.
  ///
  /// In en, this message translates to:
  /// **'Look straight ahead and hold still'**
  String get capCalibrating;

  /// CR-086 guided capture (2026-12-11). Video step.
  ///
  /// In en, this message translates to:
  /// **'Turn your head left'**
  String get capTurnLeft;

  /// CR-086 guided capture (2026-12-11). Video step.
  ///
  /// In en, this message translates to:
  /// **'Turn your head right'**
  String get capTurnRight;

  /// CR-086 guided capture (2026-12-11). Video step.
  ///
  /// In en, this message translates to:
  /// **'Tilt your head up'**
  String get capTiltUp;

  /// CR-086 guided capture (2026-12-11). Video step.
  ///
  /// In en, this message translates to:
  /// **'Tilt your head down'**
  String get capTiltDown;

  /// CR-086 guided capture (2026-12-11). Video step.
  ///
  /// In en, this message translates to:
  /// **'Back to the centre'**
  String get capBackToCentre;

  /// CR-086 guided capture (2026-12-11). Paused.
  ///
  /// In en, this message translates to:
  /// **'We lost your face: move back into the oval'**
  String get capLost;

  /// CR-086 guided capture (2026-12-11). Progress.
  ///
  /// In en, this message translates to:
  /// **'{n} of {total}'**
  String capStepOf(int n, int total);

  /// CR-086 guided capture (2026-12-11). Manual mode.
  ///
  /// In en, this message translates to:
  /// **'Automatic guidance isn\'t available on this device. Do each movement, then tap Done.'**
  String get capManualHint;

  /// CR-086 guided capture (2026-12-11). Manual mode.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get capManualDone;

  /// CR-086 guided capture (2026-12-11). Shown after the last step.
  ///
  /// In en, this message translates to:
  /// **'Capture complete — checking your video'**
  String get capComplete;

  /// CR-086 guided capture (2026-12-11). Shown after the last step.
  ///
  /// In en, this message translates to:
  /// **'A reviewer compares your photo and video with your profile photos. Finishing the movements doesn\'t verify your account on its own.'**
  String get capCompleteBody;

  /// CR-087 (2026-12-11). CR-087: what is kept, with training allowed.
  ///
  /// In en, this message translates to:
  /// **'Your photo and video are kept with your account, and you allow them for AI training.'**
  String get verifyKeptAllowed;

  /// CR-087 (2026-12-11). CR-087: what is kept, training not allowed.
  ///
  /// In en, this message translates to:
  /// **'Your photo and video are kept with your account. They\'re not used for AI training.'**
  String get verifyKeptNotAllowed;

  /// 0144 DEV test reset (2026-12-11). DEV-only test reset button.
  ///
  /// In en, this message translates to:
  /// **'Erase my photo and video (test)'**
  String get verifyDevErase;

  /// 0144 DEV test reset (2026-12-11). Confirm heading.
  ///
  /// In en, this message translates to:
  /// **'Erase your verification?'**
  String get verifyDevEraseHeadline;

  /// 0144 DEV test reset (2026-12-11). Confirm body.
  ///
  /// In en, this message translates to:
  /// **'This deletes your verification photo and video and resets your consents, so you can try again. Test builds only.'**
  String get verifyDevEraseBody;

  /// 0144 DEV test reset (2026-12-11). Confirm action.
  ///
  /// In en, this message translates to:
  /// **'Erase'**
  String get verifyDevEraseAction;

  /// 0144 DEV test reset (2026-12-11). Result.
  ///
  /// In en, this message translates to:
  /// **'Erased. You can verify again.'**
  String get verifyDevErased;
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'en':
      {
        switch (locale.countryCode) {
          case 'CA':
            return L10nEnCa();
          case 'US':
            return L10nEnUs();
        }
        break;
      }
    case 'fr':
      {
        switch (locale.countryCode) {
          case 'CA':
            return L10nFrCa();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return L10nEn();
    case 'fr':
      return L10nFr();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
