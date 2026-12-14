/// Renders each built screen to a PNG for the implementation-fidelity
/// checkpoint, and then keeps them as goldens.
///
/// Run `flutter test --update-goldens test/screens_golden_test.dart` to
/// regenerate. The files land in `test/goldens/`.
///
/// Two reasons this is a golden test rather than a screenshot script:
///
/// * It renders at the **390pt base** the type scale and content width are
///   specified against, so what is reviewed is what was designed — not a
///   desktop window's accidental proportions.
/// * It renders every screen in **both modes and in fr-CA**, which is the
///   combination a manual pass skips. Nocturne is not dark everywhere (D-M2-38)
///   and a surface is not complete until it is complete in every required
///   locale (rule 9), so the matrix is the point.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/features/safety/safety_centre_screen.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/features/play/play_controller.dart';
import 'package:twinnin/features/play/play_tab.dart';
import 'package:twinnin/app/discovery_controller.dart';
import 'package:twinnin/app/router.dart';
import 'package:twinnin/design/components/interstitial.dart';
import 'package:twinnin/design/components/screen.dart';
import 'package:twinnin/design/surface.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/discovery_fixtures.dart';
import 'package:twinnin/domain/eligibility.dart';
import 'package:twinnin/features/account/verification_status_screen.dart';
import 'package:twinnin/domain/verification.dart';
import 'package:twinnin/features/verification/video_verification_screen.dart';
import 'package:twinnin/features/account/dating_preferences_screen.dart';
import 'package:twinnin/features/account/you_header.dart';
import 'package:twinnin/domain/account.dart'
    show AccountSettings, ComfortLevel, OwnProfile;
import 'package:twinnin/features/onboarding/account_screen.dart';
import 'package:twinnin/features/onboarding/date_of_birth_screen.dart';
import 'package:twinnin/features/onboarding/welcome_screen.dart';
import 'package:twinnin/features/onboarding/jurisdiction_screen.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/features/account/my_photos_screen.dart';
import 'package:twinnin/features/account/edit_story_screen.dart';
import 'package:twinnin/features/account/membership_screen.dart';
import 'package:twinnin/domain/entitlements.dart';
import 'package:twinnin/features/connections/secret_spark_viewer.dart';
import 'package:twinnin/domain/secret_spark.dart';
import 'package:twinnin/features/account/profile_prompts_screen.dart';
import 'package:twinnin/features/onboarding/launch_screen.dart';
import 'package:twinnin/features/onboarding/profile_screen.dart';
import 'package:twinnin/features/onboarding/location_screen.dart';
import 'package:twinnin/features/onboarding/photos_screen.dart';
import 'package:twinnin/features/onboarding/interests_screen.dart';
import 'package:twinnin/design/components/brand_gold.dart';
import 'package:twinnin/app/chat_controller.dart';
import 'package:twinnin/app/notifications_controller.dart';
import 'package:twinnin/domain/notifications.dart';
import 'package:twinnin/features/account/notification_settings_screen.dart';
import 'package:twinnin/app/call_controller.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/domain/call_media.dart';
import 'package:twinnin/app/dates_controller.dart';
import 'package:twinnin/domain/calls.dart';
import 'package:twinnin/domain/dates.dart';
import 'package:twinnin/features/dates/date_confirmed_screen.dart';
import 'package:twinnin/app/date_safety_controller.dart';
import 'package:twinnin/domain/date_safety.dart';
import 'package:twinnin/features/dates/date_safety_screens.dart';
import 'package:twinnin/app/safety_resources_controller.dart';
import 'package:twinnin/domain/external_link.dart';
import 'package:twinnin/domain/safety_resources.dart';
import 'package:twinnin/features/safety/safety_resources_screen.dart';
import 'package:twinnin/features/dates/date_options_screen.dart';
import 'package:twinnin/features/dates/venue_picker.dart';
import 'package:twinnin/features/call/call_screen.dart';
import 'package:twinnin/features/call/incoming_call_screen.dart';
import 'package:twinnin/features/chat/archive_screen.dart';
import 'package:twinnin/domain/chat.dart';
import 'package:twinnin/domain/result.dart' as domain_result;
import 'package:twinnin/features/chat/conversation_screen.dart';
import 'package:twinnin/features/connections/connections_screen.dart';
import 'package:twinnin/features/play/session_outcome_screen.dart';
import 'package:twinnin/domain/profile_details.dart';
import 'package:twinnin/features/account/about_you.dart';
import 'package:twinnin/features/discovery/discover_screen.dart';
import 'package:twinnin/features/discovery/match_screen.dart';
import 'package:twinnin/features/onboarding/scenes_screen.dart';
import 'package:twinnin/features/discovery/preferences_screen.dart';
import 'package:twinnin/features/shell/root_shell.dart';
import 'package:twinnin/observability/analytics.dart';
import 'package:twinnin/l10n/app_localizations.dart';

/// 390 × 844 — the base width the scale is specified against, at a phone height.
const _phone = Size(390, 844);

void main() {
  // CHEMISTRY FIELD (owner's brief, 2026-12-06): the living background as it stands behind real screens.
  group('Chemistry Field — applied', () {
    testWidgets('Connections constellation', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        TwinninScreen(
          surfaceClass: SurfaceClass.gallery,
          background: const TwinninChemistryBackground(
            variant: ChemistryVariant.connections,
          ),
          child: ConnectionsScreen(
            matches: _matches,
            onPlay: (_) {},
            onOpen: (_) {},
          ),
        ),
      );
      await _expectGolden(tester, 'field-applied-connections');
    });

    testWidgets('Play duo stage', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        TwinninScreen(
          surfaceClass: SurfaceClass.workshop,
          child: PlayTab(
            controller: PlayController(client: const UnavailableGameClient()),
            matches: () async => domain_result.Result.ok(_matches),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await _expectGolden(tester, 'field-applied-play');
    });
  });

  // DISCOVER LANDING (owner's brief, 2026-12-06): the First Impression and its loading, empty and error states. Test
  // photos cannot load, so the hero shows the dark faceted silhouette a failed link shows.
  group('Discover — story first', () {
    Widget landing() => DiscoverScreen(
      candidate: _candidate,
      photos: const ['https://example.invalid/1', 'https://example.invalid/2'],
      onDecide: (_) {},
      onFilters: () {},
    );
    // As the shell shows them: the Discover tab's screen, with the aurora behind.
    Widget onField(Widget child) => TwinninScreen(
      surfaceClass: SurfaceClass.gallery,
      background: const TwinninChemistryBackground(
        variant: ChemistryVariant.discover,
      ),
      child: child,
    );

    // Rule 58, CR-078 amended (owner, 2026-12-09): the landing cover is retired; Discover opens on the story, whose
    // top, small-phone and 200 % captures are the DS-01 story goldens. French is kept here.
    testWidgets('story — fr-CA', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        landing(),
        locale: const Locale('fr', 'CA'),
      );
      expect(tester.takeException(), isNull);
      await _expectGolden(tester, 'discover-story-fr');
    });

    testWidgets('loading', (tester) async {
      await _pump(tester, Brightness.dark, DiscoverLoading(onFilters: () {}));
      tester.view.physicalSize = const Size(412, 915) * 2;
      await tester.pumpAndSettle();
      await _expectGolden(tester, 'discover-loading');
    });

    testWidgets('empty', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        onField(DiscoverEmpty(onAdjustPreferences: () {}, onRetry: () {})),
      );
      await _expectGolden(tester, 'discover-empty');
    });

    testWidgets('error', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        onField(
          DiscoverError(
            failure: const DomainFailure(
              kind: FailureKind.offline,
              code: 'offline',
            ),
            onRetry: () {},
          ),
        ),
      );
      await _expectGolden(tester, 'discover-error');
    });
  });

  // CR-079 ABOUT YOU — the owner's Profile Details redesign (2026-12-10): the editor's summary and prompt, the panel,
  // two sheets and At a glance, for review. Rule 58: the 2026-12-09 captures (groups, full-screen pickers) are replaced.
  group('About You', () {
    const own = OwnDetails(
      details: ProfileDetails({
        'pronouns': 'he_him',
        'pronouns_public': true,
        'orientation': 'straight',
        'smoking': 'never',
        'smoking_public': true,
        'drinking': 'socially',
        'drinking_public': true,
        'height_cm': 180,
        'height_public': true,
        'languages': ['en', 'fr'],
        'languages_public': true,
        'gender_public': true,
      }),
      interestedIn: ['women'],
      age: 31,
    );
    const view = DetailsView(
      own: own,
      genderIdentity: 'man',
      displayName: 'Eli',
      hasLocation: true,
    );
    final save = DetailsSavers(
      details: (_) async => true,
      gender: (_, _) async => null,
      interestedIn: (_) async => true,
    );

    testWidgets('editor — About you rows and the Looking-for prompt', (
      tester,
    ) async {
      await _pump(
        tester,
        Brightness.dark,
        EditStoryScreen(
          photos: const [],
          answers: const [],
          questionText: (c) => c,
          onAddPhoto: () {},
          onReplacePhoto: (_) {},
          onRemovePhoto: (_) {},
          onReorderPhotos: (_) {},
          onEditAnswers: () {},
          about: const StoryAbout(
            name: 'Eli',
            bio: 'Trail, then patio.',
            gender: 'Man',
            interestCount: 3,
          ),
          onEditAbout: () {},
          onInterests: () {},
          onLookingFor: () {},
          lookingForSet: false,
          onDone: () {},
        ),
      );
      await _expectGolden(tester, 'about-you-editor-top');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await tester.pumpAndSettle();
      await _expectGolden(tester, 'about-you-editor');
    });

    testWidgets('Profile Details panel', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        ProfileDetailsScreen(view: view, save: save, onBack: () {}),
      );
      await _expectGolden(tester, 'about-you-panel');
      // "Add more about you": the optional sections, sensitive fields understated at the end.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await tester.pumpAndSettle();
      await _expectGolden(tester, 'about-you-panel-optional');
    });

    testWidgets('sheet — drinking', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        ProfileDetailsScreen(view: view, save: save, onBack: () {}),
      );
      await tester.tap(find.byKey(const ValueKey('tile-drinking')));
      await tester.pumpAndSettle();
      await _expectGolden(tester, 'about-you-sheet-drinking');
    });

    testWidgets('sheet — gender identity', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        ProfileDetailsScreen(view: view, save: save, onBack: () {}),
      );
      await tester.tap(find.byKey(const ValueKey('tile-gender')));
      await tester.pumpAndSettle();
      await _expectGolden(tester, 'about-you-sheet-gender');
      // The nested "Show that I'm trans" switch, under the identities.
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -600));
      await tester.pumpAndSettle();
      await _expectGolden(tester, 'about-you-sheet-gender-trans');
    });

    testWidgets('Discover — At a glance', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        DiscoverScreen(
          candidate: Candidate(
            id: 'g1',
            displayName: 'Eli',
            age: 31,
            effectiveCeiling: IntensityLevel.icebreaker,
            distanceBand: 'distance.under_5km',
            prompts: const [
              CandidatePrompt(question: 'Ask me about', answer: 'Sourdough.'),
            ],
            details: const {
              'gender': 'man',
              'pronouns': 'he_him',
              'intent': 'long_term',
              'relationship_style': 'monogamous',
              'smoking': 'never',
              'drinking': 'socially',
              'family_plans': 'want',
              'height_cm': 180,
              'occupation': 'Product Designer',
              'languages': ['en', 'fr'],
            },
          ),
          photos: const [
            'https://example.invalid/1',
            'https://example.invalid/2',
          ],
          onDecide: (_) {},
          onFilters: () {},
        ),
      );
      await tester.scrollUntilVisible(
        find.text('AT A GLANCE'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 60));
      await tester.pumpAndSettle();
      await _expectGolden(tester, 'about-you-at-a-glance');
    });
  });

  // CHEMISTRY THEATRE (owner's design spec, 2026-12-05): the new screens, for review.
  group('Chemistry Theatre', () {
    const req = ProfileRequirements(
      photosCounted: 3,
      photosApproved: 2,
      answers: 1,
      minPhotos: 6,
      minAnswers: 3,
      onboardingMet: false,
      discoverMet: false,
    );
    testWidgets('page 7 Build your story', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        StoryOverviewScreen(
          onStart: () {},
          requirements: req,
          step: (3, 5),
          onBack: () {},
        ),
      );
      await _expectGolden(tester, 'theatre-07-build-story');
    });
    testWidgets('page 8 Your Scenes', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        ScenesScreen(
          photos: const [
            ProfilePhoto(
              id: 'a',
              slot: 0,
              url: 'https://example.invalid/a',
              state: MediaState.approved,
            ),
            ProfilePhoto(
              id: 'b',
              slot: 1,
              url: 'https://example.invalid/b',
              state: MediaState.approved,
            ),
            ProfilePhoto(
              id: 'c',
              slot: 2,
              url: 'https://example.invalid/c',
              state: MediaState.pendingReview,
            ),
          ],
          onAdd: () {},
          onRemove: (_) {},
          onReplace: (_) {},
          onReorder: (_) {},
          onContinue: () {},
          requirements: req,
          step: (3, 5),
          onBack: () {},
        ),
      );
      await _expectGolden(tester, 'theatre-08-scenes');
    });
    testWidgets('page 13 Send a Spark?', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        Align(
          alignment: Alignment.bottomCenter,
          child: SparkSheet(
            name: 'Rae',
            preview: const SparkPreview(
              question: "A game I'd beat you at",
              answer: 'Cribbage. I learned from my grandmother.',
            ),
            onSend: () {},
            onCancel: () {},
          ),
        ),
      );
      await _expectGolden(tester, 'theatre-13-spark-sheet');
    });
    testWidgets('page 14 You both sparked', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        MatchScreen(
          counterpartyName: 'Rae',
          onPlayNow: () {},
          onKeepLooking: () {},
        ),
      );
      await tester.pumpAndSettle();
      await _expectGolden(tester, 'theatre-14-match');
    });
  });
  setUp(() {
    // Fonts declared in pubspec are loaded by the test harness, so Fraunces and
    // Instrument Sans render for real rather than as Ahem boxes.
  });

  for (final mode in Brightness.values) {
    final modeName = mode == Brightness.dark ? 'dark' : 'day';

    group('$modeName mode', () {
      testWidgets('ON-02 Welcome', (tester) async {
        await _pump(
          tester,
          mode,
          WelcomeScreen(onContinue: () {}, onSignIn: () {}),
        );
        await _expectGolden(tester, 'on-02-welcome-$modeName');
      });

      testWidgets('ON-08 Date of birth', (tester) async {
        await _pump(tester, mode, DateOfBirthScreen(onSubmit: (_, _) {}));
        await _expectGolden(tester, 'on-08-dob-$modeName');
      });

      testWidgets('ON-05 Account contact', (tester) async {
        await _pump(tester, mode, AccountContactScreen(onSend: (_) {}));
        await _expectGolden(tester, 'on-05-account-$modeName');
      });

      testWidgets('ON-06 Verification code', (tester) async {
        await _pump(
          tester,
          mode,
          AccountCodeScreen(
            contact: 'you@example.invalid',
            onConfirm: (_) {},
            onResend: () {},
          ),
        );
        await _expectGolden(tester, 'on-06-code-$modeName');
      });

      testWidgets('Evaluating — the silent check', (tester) async {
        await _pump(tester, mode, const EvaluatingScreen());
        await _expectGolden(tester, 'evaluating-$modeName');
      });

      testWidgets('ON-09 Under 18 — severity 3', (tester) async {
        await _pump(
          tester,
          mode,
          Builder(
            builder: (context) {
              final l10n = L10n.of(context);
              return BlockingInterstitial(
                severity: Severity.blocking,
                glyph: Icons.block,
                headline: l10n.under18Headline,
                body: l10n.under18Body,
                footnote: l10n.under18Footnote,
              );
            },
          ),
        );
        await _expectGolden(tester, 'on-09-under18-$modeName');
      });

      testWidgets('Additional verification required — severity 2', (
        tester,
      ) async {
        await _pump(
          tester,
          mode,
          Builder(
            builder: (context) {
              final l10n = L10n.of(context);
              return BlockingInterstitial(
                severity: Severity.actionRequired,
                glyph: Icons.lock_clock_outlined,
                headline: l10n.additionalHeadline,
                body: l10n.additionalBody,
                routes: [
                  InterstitialRoute(
                    label: l10n.additionalContinue,
                    onSelected: () {},
                  ),
                  InterstitialRoute(
                    label: l10n.additionalLater,
                    onSelected: () {},
                  ),
                ],
              );
            },
          ),
        );
        await _expectGolden(tester, 'additional-required-$modeName');
      });

      testWidgets('Verification status — the five concepts', (tester) async {
        await _pump(
          tester,
          mode,
          const AccountStatusScreen(
            status: EligibilityStatus(
              ageEligibility: AgeEligibilityState.eligible,
              accountVerified: true,
              photoVerification: Capability.unavailable(
                'not_implemented_in_mvp',
              ),
              identityVerification: Capability.unavailable(
                'not_implemented_in_mvp',
              ),
            ),
          ),
        );
        await _expectGolden(tester, 'status-five-concepts-$modeName');
      });

      testWidgets('Root shell — four tabs, eligible', (tester) async {
        await _pump(
          tester,
          mode,
          RootShell(
            play: PlayController(client: const UnavailableGameClient()),
            status: const EligibilityStatus(
              ageEligibility: AgeEligibilityState.eligible,
              accountVerified: true,
              photoVerification: Capability.unavailable(
                'not_implemented_in_mvp',
              ),
              identityVerification: Capability.unavailable(
                'not_implemented_in_mvp',
              ),
            ),
            discovery: _controller(),
            onContinueSetup: () {},
          ),
        );
        await _expectGolden(tester, 'shell-tabs-$modeName');
      });

      testWidgets('DS-01 Discover', (tester) async {
        await _pump(
          tester,
          mode,
          DiscoverScreen(candidate: _candidate, onDecide: (_) {}),
        );
        await _expectGolden(tester, 'ds-01-discover-$modeName');
      });

      testWidgets('DS-06 Discover empty', (tester) async {
        await _pump(
          tester,
          mode,
          TwinninScreen(
            surfaceClass: SurfaceClass.gallery,
            child: DiscoverEmpty(onAdjustPreferences: () {}),
          ),
        );
        await _expectGolden(tester, 'ds-06-discover-empty-$modeName');
      });

      testWidgets('The match moment', (tester) async {
        await _pump(
          tester,
          mode,
          MatchScreen(
            counterpartyName: 'Noor',
            onPlayNow: () {},
            onKeepLooking: () {},
          ),
        );
        // Past the 720 ms celebrate beat, so the settled frame is captured.
        await tester.pump(const Duration(milliseconds: 800));
        await _expectGolden(tester, 'match-moment-$modeName');
      });

      testWidgets('CN-01 Connections — matched, not connected', (tester) async {
        await _pump(
          tester,
          mode,
          TwinninScreen(
            surfaceClass: SurfaceClass.gallery,
            child: ConnectionsScreen(
              matches: _matches,
              onPlay: (_) {},
              onOpen: (_) {},
            ),
          ),
        );
        await _expectGolden(tester, 'cn-01-connections-$modeName');
      });

      testWidgets('PB-09 Preferences — with the hide-distance control', (
        tester,
      ) async {
        await _pump(
          tester,
          mode,
          PreferencesScreen(
            initial: const DiscoveryPreferences(hideDistance: true),
            onSave: (_) {},
            onBack: () {},
          ),
        );
        await _expectGolden(tester, 'pb-09-preferences-$modeName');
      });

      // ---------------------------------------------------------------- M8-B
      testWidgets('CH-01 Chat — quiet, and not a game surface', (tester) async {
        // Rule 32 / M3 2.10: the header subtitle is the originating game and
        // the carried level; one quiet centred opening line; position and tail
        // carry the speaker, never colour. No stage, no score, no game chrome.
        final controller = _chat();
        await controller.open();
        addTearDown(controller.dispose);
        await _pump(
          tester,
          mode,
          ConversationScreen(controller: controller, onBack: () {}),
        );
        await tester.pumpAndSettle();
        await _expectGolden(tester, 'ch-01-chat-$modeName');
      });

      testWidgets('CH-02 Chat — the composer closed by the server', (
        tester,
      ) async {
        // `can_send` is false and the reason is the server's collapsed
        // `unavailable`, which covers a blocked pair AND an ineligible
        // counterparty. The copy must not narrow it.
        final controller = _chat(canSend: false);
        await controller.open();
        addTearDown(controller.dispose);
        await _pump(
          tester,
          mode,
          ConversationScreen(controller: controller, onBack: () {}),
        );
        await tester.pumpAndSettle();
        await _expectGolden(tester, 'ch-02-chat-closed-$modeName');
      });

      testWidgets('KT-01 Keep Talking — the private decision', (tester) async {
        // No waiting state, no progress indicator, and the privacy of the
        // answer stated before the choice (rule 29, PL-30).
        await _pump(
          tester,
          mode,
          SessionOutcomeScreen(
            counterpartyName: 'Noor',
            outcome: null,
            onDecide: ({required bool keep}) async {},
            onOpenConnections: () {},
            onBackToPlay: () {},
          ),
        );
        await _expectGolden(tester, 'kt-01-decision-$modeName');
      });

      testWidgets('KT-02 The branded mutual outcome', (tester) async {
        // Rendered ONLY from the server's `mutual` (rule 75). The sparkle is
        // drawn brand artwork beside the sentence, never an emoji inside it
        // (CR-034), and never the sole carrier of meaning — the sentence reads
        // correctly with the mark absent. No confetti, no casino treatment.
        await _pump(
          tester,
          mode,
          SessionOutcomeScreen(
            counterpartyName: 'Noor',
            outcome: KeepTalkingOutcome.mutual,
            onDecide: ({required bool keep}) async {},
            onOpenConnections: () {},
            onBackToPlay: () {},
          ),
        );
        await _expectGolden(tester, 'kt-02-mutual-$modeName');
      });

      testWidgets('KT-03 The private non-mutual ending', (tester) async {
        // ONE surface for four realities. Playful, never punitive: no red, no
        // state.danger, no failure glyph, nothing that reads as a loss
        // (rules 24, 36) — and never "You've been buzzed off.", which would
        // say who declined.
        await _pump(
          tester,
          mode,
          SessionOutcomeScreen(
            counterpartyName: 'Noor',
            outcome: KeepTalkingOutcome.closed,
            onDecide: ({required bool keep}) async {},
            onOpenConnections: () {},
            onBackToPlay: () {},
          ),
        );
        await _expectGolden(tester, 'kt-03-closed-$modeName');
      });

      testWidgets('NT-01 Notifications — quiet hours', (tester) async {
        // M8-C. Two controls and one statement of fact: push on/off, a quiet
        // window as local wall-clock time, and WHICH ZONE it is read in —
        // someone who has travelled should not have to guess. An editorial
        // ruled list; there is no general-purpose card (rule 22).
        final c = _notifications();
        await c.load();
        await _pump(
          tester,
          mode,
          NotificationSettingsScreen(controller: c, onBack: () {}),
        );
        await tester.pumpAndSettle();
        await _expectGolden(tester, 'nt-01-notifications-$modeName');
      });

      testWidgets('AR-01 Ended conversations', (tester) async {
        // The route to a blocked pair's history (product owner, 2026-11-14). A
        // SEPARATE list from live connections — an ended relationship among
        // current ones is the interaction resurrection the decision forbids —
        // and it names the ending without naming its cause.
        await _pump(
          tester,
          mode,
          ArchiveScreen(
            conversations: [
              ArchivedConversation(
                conversationId: 'c1',
                counterpartyId: 'u1',
                displayName: 'Noor',
                endedAt: DateTime.utc(2026, 11, 12),
                messageCount: 14,
              ),
              ArchivedConversation(
                conversationId: 'c2',
                counterpartyId: 'u2',
                displayName: 'Sam',
                endedAt: DateTime.utc(2026, 11, 3),
                messageCount: 1,
              ),
            ],
            onBack: () {},
            onOpen: (_) {},
          ),
        );
        await _expectGolden(tester, 'ar-01-archive-$modeName');
      });

      testWidgets('DT-10 Date options — an editorial list', (tester) async {
        // M9-A. THE PATTERN M3 REBUILT THIS SURFACE TO AVOID (M3 2.6, AP-1):
        // three equally weighted rounded containers holding different content.
        // Structure here is typography, whitespace and hairlines, and the
        // option both people voted for carries the emphasis by being the
        // decision rather than by being first.
        //
        // The ineligible drinks option is ON SCREEN WITH ITS REASON, not
        // silently filtered (CR-010) — and the reason names the rule, never
        // which of the two is too young.
        await _pump(
          tester,
          mode,
          DateOptionsScreen(
            controller: _datesController(_datePlanFixture()),
            onBack: () {},
            onPropose: () {},
          ),
        );
        await _expectGolden(tester, 'dt-10-date-options-$modeName');
      });

      testWidgets('DT-12 Date confirmed — time first, booking separate', (
        tester,
      ) async {
        // M9-A. Time at display scale, because that is what somebody checks at
        // a glance (M3 2.7). ZERO ember fills (D-M3-12): a confirmed plan has
        // no primary action, and inventing one would be noise.
        //
        // "Not booked — walk in" is the load-bearing line: the plan is
        // confirmed and nothing is reserved, and the product never implies
        // otherwise (FDD 5.12, 7).
        await _pump(
          tester,
          mode,
          DateConfirmedScreen(
            controller: _datesController(_datePlanFixture(confirmed: true)),
            option: _datePlanFixture(confirmed: true).options.first,
            onBack: () {},
            onOpenLink: (_) {},
          ),
        );
        await _expectGolden(tester, 'dt-12-date-confirmed-$modeName');
      });

      testWidgets('DT-10 Date options — fr-CA at 180% text', (tester) async {
        // M9-A. TWO REQUIREMENTS IN ONE FRAME, because they fail together:
        // French runs 15-25% longer than English (rule 9) and the gate
        // sentence carries a number, so "Drinks here need everyone to be 19"
        // is among the longest strings on the surface. At 180% it is the one
        // most likely to truncate — and a truncated legal explanation is worse
        // than no explanation.
        await _pump(
          tester,
          mode,
          DateOptionsScreen(
            controller: _datesController(_datePlanFixture()),
            onBack: () {},
            onPropose: () {},
          ),
          locale: const Locale('fr', 'CA'),
          textScale: 1.8,
        );
        await _expectGolden(tester, 'dt-10-date-options-fr-180-$modeName');
      });

      testWidgets('DT-04 Venue picker — a long name, no hours, no photo', (
        tester,
      ) async {
        // M9-B. THE THREE ROWS THAT BREAK A CONFIDENT LAYOUT, in one frame: a
        // venue whose name is unreasonable, one that publishes no hours, and
        // one with no photo at all — which is EVERY venue today, because no
        // provider is approved and `photoRef` is null everywhere.
        //
        // "Anywhere" is the first row and the default. The product never
        // narrows by where somebody is, because it does not know (rule 43).
        await _pump(
          tester,
          mode,
          VenuePicker(
            controller: _datesController(_datePlanFixture())
              ..debugSeedVenues(_venueFixtures(), _areaFixtures()),
            dateType: DateType.custom,
            onChosen: (_) {},
            onBack: () {},
          ),
        );
        await _expectGolden(tester, 'dt-04-venue-picker-$modeName');
      });

      testWidgets('DT-04 Venue picker — empty, and unavailable', (
        tester,
      ) async {
        // TWO DIFFERENT ANSWERS THAT MUST NOT LOOK ALIKE. "Nothing here" is a
        // real result — low local density is normal outside big cities — and
        // "we could not load venues" is a failure. Collapsing them would tell
        // somebody there is nowhere to go when the truth is we could not ask.
        await _pump(
          tester,
          mode,
          VenuePicker(
            controller: _datesController(_datePlanFixture())
              ..debugSeedVenues(const [], _areaFixtures()),
            dateType: DateType.drinks,
            onChosen: (_) {},
            onBack: () {},
          ),
        );
        await _expectGolden(tester, 'dt-04-venue-empty-$modeName');
      });

      testWidgets('DT-04 Venue picker — fr-CA at 180% text', (tester) async {
        // French runs 15-25% longer (rule 9), the venue name is already
        // unreasonable, and the detail line carries hours, a price band WITH
        // its currency, and an area. If anything truncates it is here.
        await _pump(
          tester,
          mode,
          VenuePicker(
            controller: _datesController(_datePlanFixture())
              ..debugSeedVenues(_venueFixtures(), _areaFixtures()),
            dateType: DateType.custom,
            onChosen: (_) {},
            onBack: () {},
          ),
          locale: const Locale('fr', 'CA'),
          textScale: 1.8,
        );
        await _expectGolden(tester, 'dt-04-venue-fr-180-$modeName');
      });

      testWidgets('DT-04 Venue picker — Google Places, before choosing', (
        tester,
      ) async {
        // M9-B, PROVIDER MODE. No "Anywhere" row: a real search sends an area
        // NAME, and the product does not know where the person is (rule 43).
        // Nothing is searched until an area AND a kind of place are chosen,
        // and the surface says why rather than looking empty.
        await _pump(
          tester,
          mode,
          VenuePicker(
            controller: _datesController(_datePlanFixture())
              ..debugSeedVenues(
                const [],
                _areaFixtures(),
                requiresArea: true,
                categories: _providerCategories,
              ),
            dateType: DateType.custom,
            onChosen: (_) {},
            onBack: () {},
          ),
        );
        await _expectGolden(tester, 'dt-04-provider-choose-$modeName');
      });

      testWidgets('DT-04 Venue picker — Google Places results, attributed', (
        tester,
      ) async {
        // RESULTS ARE NAME AND ADDRESS ONLY — hours and price are fetched once
        // an option exists, so a search is never billed at a dearer tier for
        // lines nobody has chosen. "Google Maps" sits beneath the results it
        // attributes, untranslated, in the same column.
        await _pump(
          tester,
          mode,
          VenuePicker(
            controller: _datesController(_datePlanFixture())
              ..debugSeedVenues(
                _providerResults(),
                _areaFixtures(),
                requiresArea: true,
                categories: _providerCategories,
                areaId: _areaFixtures().first.id,
                category: 'bar',
              ),
            dateType: DateType.custom,
            onChosen: (_) {},
            onBack: () {},
          ),
        );
        await _expectGolden(tester, 'dt-04-provider-results-$modeName');
      });

      testWidgets('DT-04 Venue picker — Google, chosen, fr-CA at 180% text', (
        tester,
      ) async {
        // M9-B.1. THE CHOICES ARE MARKED, the mark grows with the text, and Google's
        // results are introduced as Google's — "Endroits", then "Google Maps", untranslated
        // and held to 16sp — in the longest locale at the largest supported size.
        await _pump(
          tester,
          mode,
          VenuePicker(
            controller: _datesController(_datePlanFixture())
              ..debugSeedVenues(
                _providerResults(),
                _areaFixtures(),
                requiresArea: true,
                categories: _providerCategories,
                areaId: _areaFixtures().first.id,
                category: 'bar',
              ),
            dateType: DateType.custom,
            onChosen: (_) {},
            onBack: () {},
          ),
          locale: const Locale('fr', 'CA'),
          textScale: 1.8,
        );
        await _expectGolden(tester, 'dt-04-provider-chosen-fr-180-$modeName');
      });

      testWidgets('DT-10 Date options — the M3 2.6 media band', (tester) async {
        // M9-B. THE EMPHASISED OPTION carries the venue's own photograph as a
        // BAND — bleed shape, no radius, no border, modest height — with the
        // photographer credited on the scrim and a quiet route to the source
        // photo on Google Maps. The option's time and details stay in type
        // below it, so the decision is the subject and the photograph its
        // setting.
        //
        // The other rows show the two remaining provider states: a place that
        // no longer resolves (STALE, said in words, still votable), and
        // details without a photograph (typographic, attributed).
        //
        // The image is SYNTHETIC — a test cannot reach Google, and a stock
        // venue photograph is exactly the stand-in the product refuses.
        await _pumpWithPhoto(
          tester,
          mode,
          DateOptionsScreen(
            controller: _providerDatesController(),
            onBack: () {},
            onPropose: () {},
            photoImage: _syntheticPhoto,
          ),
        );
        await _expectGolden(tester, 'dt-10-provider-media-band-$modeName');
      });

      testWidgets('DT-10 Date options — media band, fr-CA at 180% text', (
        tester,
      ) async {
        await _pumpWithPhoto(
          tester,
          mode,
          DateOptionsScreen(
            controller: _providerDatesController(),
            onBack: () {},
            onPropose: () {},
            photoImage: _syntheticPhoto,
          ),
          locale: const Locale('fr', 'CA'),
          textScale: 1.8,
        );
        await _expectGolden(
          tester,
          'dt-10-provider-media-band-fr-180-$modeName',
        );
      });

      testWidgets('DT-10 Date options — emphasised, NO provider photo', (
        tester,
      ) async {
        // THE APPROVED NO-PHOTO STATE. Where Google has no photograph there is
        // no band at all and the option renders its typographic treatment —
        // never a placeholder image of somewhere the person is not going.
        await _pump(
          tester,
          mode,
          DateOptionsScreen(
            controller: _providerDatesController(photo: false),
            onBack: () {},
            onPropose: () {},
          ),
        );
        await _expectGolden(tester, 'dt-10-provider-no-photo-$modeName');
      });

      testWidgets('DT-12 Date confirmed — with M9-C after-care rows', (
        tester,
      ) async {
        // M9-C. The after-care is RULED ROWS under the plan (M1 DT-13) — calendar,
        // share, check-in (on, with its time), and "How did it go?" once the date has
        // happened. Still ZERO ember fills: none of these is the screen's action.
        final safety = await _safety(
          checkin: _scheduledCheckin(),
          feedbackOpen: true,
        );
        await _pump(
          tester,
          mode,
          DateConfirmedScreen(
            controller: _datesController(_datePlanFixture(confirmed: true)),
            option: _datePlanFixture(confirmed: true).options.first,
            onBack: () {},
            onOpenLink: (_) {},
            safety: safety,
            onAddToCalendar: () {},
            onShare: () {},
            onCheckin: () {},
            onFeedback: () {},
          ),
        );
        await _expectGolden(tester, 'dt-12-confirmed-aftercare-$modeName');
      });

      testWidgets('DT-16 Share with someone you trust', (tester) async {
        // Each detail is CHOSEN, and sharing is off until one is. The preview is
        // the exact text that will leave; the other person is never in it.
        await _pump(
          tester,
          mode,
          TrustedShareScreen(
            controller: await _safety(),
            when: 'Sat., Nov. 21, 7:00 p.m.',
            place: "Harriet's Rooftop, 101 Queen St W",
            onBack: () {},
          ),
        );
        await _expectGolden(tester, 'dt-16-share-$modeName');
      });

      testWidgets('DT-17 Safety check-in — setting it up', (tester) async {
        await _pump(
          tester,
          mode,
          CheckinScreen(
            controller: await _safety(),
            planId: 'plan-1',
            dateAt: DateTime.utc(2026, 11, 22, 0),
            timeLabel: (t) => 'Sat., Nov. 21, 7:00 p.m.',
            onBack: () {},
          ),
        );
        await _expectGolden(tester, 'dt-17-checkin-form-$modeName');
      });

      testWidgets('DT-17 Safety check-in — on, reminder held by quiet hours', (
        tester,
      ) async {
        // THE SURFACE SAYS WHAT WILL HAPPEN (FDD A7 conflict, recorded): quiet hours
        // delay the reminder, and the contact is still told at the stated time.
        await _pump(
          tester,
          mode,
          CheckinScreen(
            controller: await _safety(checkin: _scheduledCheckin(held: true)),
            planId: 'plan-1',
            dateAt: DateTime.utc(2026, 11, 22, 0),
            timeLabel: (t) => 'Sat., Nov. 21, 10:00 p.m.',
            onBack: () {},
          ),
        );
        await _expectGolden(tester, 'dt-17-checkin-held-$modeName');
      });

      testWidgets('DT-17 "Are you OK?" — informational interstitial', (
        tester,
      ) async {
        // The blocking-interstitial family at its INFORMATIONAL severity (D-UX-09):
        // never ground.0 (rule 21), never alarm copy.
        await _pump(tester, mode, CheckinAsk(onOk: () {}, onLater: () {}));
        await _expectGolden(tester, 'dt-17-checkin-ask-$modeName');
      });

      testWidgets('DT-18 How did it go?', (tester) async {
        // Three neutral answers, none of them red (rule 24); Report and Block one
        // tap away. Nobody else sees the answer.
        await _pump(
          tester,
          mode,
          DateFeedbackScreen(
            controller: await _safety(feedbackOpen: true),
            onBack: () {},
            onToConnection: () {},
          ),
        );
        await _expectGolden(tester, 'dt-18-feedback-$modeName');
      });

      testWidgets('DT-17 Safety check-in — fr-CA at 180% text', (tester) async {
        await _pump(
          tester,
          mode,
          CheckinScreen(
            controller: await _safety(),
            planId: 'plan-1',
            dateAt: DateTime.utc(2026, 11, 22, 0),
            timeLabel: (t) => 'sam. 21 nov., 19 h 00',
            defaultLocale: 'fr-CA',
            onBack: () {},
          ),
          locale: const Locale('fr', 'CA'),
          textScale: 1.8,
        );
        await _expectGolden(tester, 'dt-17-checkin-form-fr-180-$modeName');
      });

      testWidgets('SF-07 Safety resources — where you live', (tester) async {
        // M9-D / M0 C10. Policy data rendered as an editorial list; the ONE accent fill is
        // calling the emergency number. Workshop, never ground.0 (rule 21).
        await _pump(
          tester,
          mode,
          SafetyResourcesScreen(controller: await _resources(), onBack: () {}),
        );
        await _expectGolden(tester, 'sf-07-resources-home-$modeName');
      });

      testWidgets('SF-07 Safety resources — a cross-border date', (
        tester,
      ) async {
        // M0 9.4: the date's jurisdiction first, with its own emergency call filled.
        await _pump(
          tester,
          mode,
          SafetyResourcesScreen(
            controller: await _resources(withDate: true),
            onBack: () {},
          ),
        );
        await _expectGolden(tester, 'sf-07-resources-crossborder-$modeName');
      });

      testWidgets('SF-07 Safety resources — offline, from the device copy', (
        tester,
      ) async {
        await _pump(
          tester,
          mode,
          SafetyResourcesScreen(
            controller: await _resources(offline: true),
            onBack: () {},
          ),
        );
        await _expectGolden(tester, 'sf-07-resources-offline-$modeName');
      });

      testWidgets('SF-07 Safety resources — fr-CA at 180% text', (
        tester,
      ) async {
        await _pump(
          tester,
          mode,
          SafetyResourcesScreen(controller: await _resources(), onBack: () {}),
          locale: const Locale('fr', 'CA'),
          textScale: 1.8,
        );
        await _expectGolden(tester, 'sf-07-resources-fr-180-$modeName');
      });

      testWidgets('DT-17 Safety check-in — contact has not agreed yet', (
        tester,
      ) async {
        // M9-D. NAMING IS NOT CONSENT: never "Sam is told" for a contact who has not agreed.
        await _pump(
          tester,
          mode,
          CheckinScreen(
            controller: await _safety(
              checkin: _scheduledCheckin(contactState: ContactState.pending),
            ),
            planId: 'plan-1',
            dateAt: DateTime.utc(2026, 11, 22, 0),
            timeLabel: (t) => 'Sat., Nov. 21, 10:00 p.m.',
            onBack: () {},
          ),
        );
        await _expectGolden(tester, 'dt-17-checkin-contact-pending-$modeName');
      });

      testWidgets('CL-01 Incoming call', (tester) async {
        // M8-D. Class A Theatre, dark regardless of the system appearance
        // (D-M2-38) — a ringing phone at noon is still a theatre surface. Two
        // controls, and the asymmetry is the point: Answer is the screen's
        // single accent fill (rule 22) and Decline carries NO negative
        // treatment — no red, no state.danger, no failure glyph (rules 24, 36).
        //
        // Captured in BOTH modes precisely because the dark one must not change.
        // A Theatre surface that responded to the system appearance would be
        // caught here rather than on somebody's phone in daylight.
        await _pump(
          tester,
          mode,
          IncomingCallScreen(
            call: IncomingCall(
              callId: 'ca11',
              connectionId: 'cn1',
              conversationId: 'cv1',
              medium: CallMedium.video,
              counterpartyId: 'u1',
              displayName: 'Noor',
            ),
            onAnswer: () {},
            onDecline: () {},
          ),
        );
        await _expectGolden(tester, 'cl-01-incoming-call-$modeName');
      });

      testWidgets('CL-02 Call ended — the collapsed reason', (tester) async {
        // THE MOST CAREFULLY WORDED SURFACE IN M8-D. `unavailable` covers a
        // block in either direction and a loss of eligibility on either side,
        // and says none of them: the blocker and the blocked user see this
        // identical frame. Naming the cause would undo work done server-side
        // specifically to prevent it (rules 64, 78).
        //
        // It is also NOT the branded disclosed-ending string, which rule 75
        // binds to a private Keep Talking result — calls_test.dart asserts that
        // for every end reason there is.
        final rig = await _endedCall(tester, CallEndReason.unavailable);
        await _pump(tester, mode, CallScreen(controller: rig));
        await _expectGolden(tester, 'cl-02-call-ended-$modeName');
        rig.dispose();
      });

      testWidgets('Root shell — gated, not yet eligible', (tester) async {
        await _pump(
          tester,
          mode,
          RootShell(
            play: PlayController(client: const UnavailableGameClient()),
            status: const EligibilityStatus.unknown(),
            discovery: _controller(),
            onContinueSetup: () {},
          ),
        );
        await _expectGolden(tester, 'shell-gated-$modeName');
      });
    });
  }

  group('fr-CA', () {
    // The review boards M3 drew in French were the consent and preferences
    // screens. Those left the standard path, so the equivalent check now falls
    // on the screens that replaced them.
    testWidgets('ON-08 Date of birth', (tester) async {
      await _pump(
        tester,
        Brightness.light,
        DateOfBirthScreen(onSubmit: (_, _) {}),
        locale: const Locale('fr', 'CA'),
      );
      await _expectGolden(tester, 'on-08-dob-frca');
    });

    testWidgets('Verification status — the five concepts', (tester) async {
      await _pump(
        tester,
        Brightness.light,
        const AccountStatusScreen(
          status: EligibilityStatus(
            ageEligibility: AgeEligibilityState.eligible,
            accountVerified: true,
            photoVerification: Capability.unavailable('not_implemented_in_mvp'),
            identityVerification: Capability.unavailable(
              'not_implemented_in_mvp',
            ),
          ),
        ),
        locale: const Locale('fr', 'CA'),
      );
      await _expectGolden(tester, 'status-five-concepts-frca');
    });

    // TWINNIN UI redesign §3.4 (2026-12-01): the You tab as grouped sections, every row wired.
    // Rule 58 (2026-12-05): the grouped-sections You tab golden was replaced by the unified profile redesign's
    // 'profile-01-you-tab' (below): the tab is now three destinations.
    // TWINNIN UI redesign §3.5 (2026-12-02): the Safety Centre, every path wired.
    testWidgets('Safety Centre', (tester) async {
      void noop() {}
      await _pump(
        tester,
        Brightness.dark,
        SafetyCentreScreen(
          onBack: noop,
          onSafetyResources: noop,
          onBlocked: noop,
          onPrivacy: noop,
          onHelp: noop,
        ),
      );
      await _expectGolden(tester, 'safety-centre-dark');
    });

    testWidgets('PB-09 Preferences', (tester) async {
      await _pump(
        tester,
        Brightness.light,
        PreferencesScreen(
          initial: const DiscoveryPreferences(hideDistance: true),
          onSave: (_) {},
          onBack: () {},
        ),
        locale: const Locale('fr', 'CA'),
      );
      await _expectGolden(tester, 'pb-09-preferences-frca');
    });

    testWidgets('CN-01 Connections', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        TwinninScreen(
          surfaceClass: SurfaceClass.gallery,
          child: ConnectionsScreen(
            matches: _matches,
            onPlay: (_) {},
            onOpen: (_) {},
          ),
        ),
        locale: const Locale('fr', 'CA'),
      );
      await _expectGolden(tester, 'cn-01-connections-frca');
    });

    testWidgets('Root shell — the tab bar at its longest labels', (
      tester,
    ) async {
      await _pump(
        tester,
        Brightness.dark,
        RootShell(
          play: PlayController(client: const UnavailableGameClient()),
          status: const EligibilityStatus(
            ageEligibility: AgeEligibilityState.eligible,
            accountVerified: true,
            photoVerification: Capability.unavailable('not_implemented_in_mvp'),
            identityVerification: Capability.unavailable(
              'not_implemented_in_mvp',
            ),
          ),
          discovery: _controller(),
          onContinueSetup: () {},
        ),
        locale: const Locale('fr', 'CA'),
      );
      await _expectGolden(tester, 'shell-tabs-frca');
    });
  });

  // The owner's Welcome artwork (2026-12-02), under the bottom-weighted scrim.
  testWidgets('ON-02 Welcome with artwork', (tester) async {
    await _pump(
      tester,
      Brightness.dark,
      WelcomeScreen(
        onContinue: () {},
        onSignIn: () {},
        backdrop: WelcomeScreen.artwork,
        logo: const Image(image: WelcomeScreen.logoAsset),
      ),
    );
    await tester.runAsync(() async {
      final element = tester.element(find.byType(WelcomeScreen));
      await precacheImage(WelcomeScreen.artwork, element);
      await precacheImage(WelcomeScreen.logoAsset, element);
    });
    await tester.pumpAndSettle();
    await _expectGolden(tester, 'on-02-welcome-artwork');
  });

  // The owner's onboarding mockups (2026-12-03): the location step and the sign-in step in the ruby-wave frame.
  Future<void> withLogo(WidgetTester tester, Widget screen) async {
    await _pump(tester, Brightness.dark, screen);
    await tester.runAsync(() async {
      final element = tester.element(find.byType(BrandLogoHeader));
      await precacheImage(BrandLogoHeader.logo, element);
      await precacheImage(
        const AssetImage('assets/images/icons/google/google_g.png'),
        element,
      );
    });
    await tester.pumpAndSettle();
  }

  testWidgets('ON-03 Location (owner mockup)', (tester) async {
    await withLogo(tester, JurisdictionScreen(onChoose: (_) {}, onBack: () {}));
    await _expectGolden(tester, 'on-03-location-brand');
  });

  testWidgets('ON-05 Sign-in (owner mockup)', (tester) async {
    // The provider button's gold glow is a BoxShadow, which flutter_test draws without blur unless shadows are
    // re-enabled; this render is the owner's review image, so it shows the glow as a device does.
    debugDisableShadows = false;
    await withLogo(
      tester,
      AccountContactScreen(
        onSend: (_) {},
        onGoogle: () {},
        onBack: () {},
        country: 'CA',
      ),
    );
    await _expectGolden(tester, 'on-05-contact-brand');
    debugDisableShadows = true;
  });

  testWidgets('PB About You (owner mockup, onboarding)', (tester) async {
    await withLogo(
      tester,
      ProfileScreen(
        onSave:
            ({
              required displayName,
              required genderIdentity,
              bio,
              selfDescribe,
            }) {},
        initialName: 'Sam',
        initialBio:
            'My perfect weekend looks like a long walk and a longer lunch.',
        step: (1, 4),
      ),
    );
    await _expectGolden(tester, 'pb-about-brand');
  });

  testWidgets('PB Interests (owner mockup frame, step 2)', (tester) async {
    debugDisableShadows = false; // the chosen tags' glow, as a device draws it
    await withLogo(
      tester,
      InterestsScreen(
        catalogue: InterestCatalogue(
          minimum: 3,
          maximum: 10,
          selected: const {'gym', 'drawing_painting', 'photography'},
          tags: [
            for (final (code, category, label) in const [
              ('martial_arts', 'Active', 'Martial arts'),
              ('climbing', 'Active', 'Rock climbing'),
              ('golf', 'Active', 'Golf'),
              ('gym', 'Active', 'Gym'),
              ('running', 'Active', 'Running'),
              ('swimming', 'Active', 'Swimming'),
              ('pilates', 'Active', 'Pilates'),
              ('team_sports', 'Active', 'Team sports'),
              ('photography', 'Creative', 'Photography'),
              ('drawing_painting', 'Creative', 'Drawing and painting'),
              ('crafts', 'Creative', 'Crafts'),
              ('singing', 'Creative', 'Singing'),
              ('design', 'Creative', 'Design'),
            ])
              InterestTag(
                code: code,
                category: category,
                label: label,
                labelLocale: 'en',
              ),
          ],
        ),
        onSave: (_) {},
        onBack: () {},
        step: (2, 4),
      ),
    );
    await tester.pumpAndSettle();
    await _expectGolden(tester, 'pb-interests-brand');
    debugDisableShadows = true;
  });

  testWidgets('PB Photos (owner mockup frame, step 3)', (tester) async {
    await withLogo(
      tester,
      PhotosScreen(
        photos: const [],
        onAdd: () {},
        onRemove: (_) {},
        onDone: () {},
        onBack: () {},
        step: (3, 4),
      ),
    );
    await _expectGolden(tester, 'pb-photos-brand');
  });

  // Owner, 2026-12-04 ("remove photo review friction"): after an upload onboarding shows the photo large with
  // "Photo added", Replace Photo and a gold Continue — no review status. (A test image cannot load, so the frame shows
  // the empty fill.)
  testWidgets('PB Photos — photo added (owner, step 3)', (tester) async {
    await withLogo(
      tester,
      PhotosScreen(
        photos: const [
          ProfilePhoto(
            id: 'a',
            slot: 0,
            url: 'https://example.invalid/a',
            state: MediaState.pendingReview,
          ),
        ],
        featuredId: 'a',
        onAdd: () {},
        onRemove: (_) {},
        onDone: () {},
        onReplace: (_) {},
        onBack: () {},
        step: (3, 5),
        // CR-075: one of six — the count shows and the action adds a photo.
        requirements: const ProfileRequirements(
          photosCounted: 1,
          photosApproved: 0,
          answers: 0,
          minPhotos: 6,
          minAnswers: 3,
          onboardingMet: false,
          discoverMet: false,
        ),
      ),
    );
    await _expectGolden(tester, 'pb-photos-added-brand');
  });

  // Owner, 2026-12-04: My Photos (You tab) as a grid — the main photo marked, small review chips, no review sentence.
  // (Test images cannot load, so the tiles show their empty fill.)
  testWidgets('AC-03 My Photos (owner redesign)', (tester) async {
    await _pump(
      tester,
      Brightness.dark,
      MyPhotosScreen(
        photos: const [
          ProfilePhoto(
            id: 'a',
            slot: 0,
            url: 'https://example.invalid/a',
            state: MediaState.approved,
          ),
          ProfilePhoto(
            id: 'b',
            slot: 1,
            url: 'https://example.invalid/b',
            state: MediaState.pendingReview,
          ),
          ProfilePhoto(
            id: 'c',
            slot: 2,
            url: 'https://example.invalid/c',
            state: MediaState.approved,
          ),
        ],
        notApproved: const [NotApprovedPhoto(id: 'r', slot: 3)],
        onAdd: () {},
        onRemove: (_) {},
        onReplace: (_) {},
        onReorder: (_) {},
        onBack: () {},
      ),
    );
    await tester.pumpAndSettle();
    await _expectGolden(tester, 'ac-03-my-photos-brand');
  });

  // Owner, 2026-12-04: the Discover profile story, for review at three scroll positions — the feed as it opens, the
  // middle of the story (their words, photos, the game passage) and its end. Synthetic person; test images cannot
  // load, so every photo shows the warm stand-in field.
  // Rule 58, CR-076 (Chemistry Theatre, 2026-12-05): Discover opens on the person's COVER; 'cover' captures it, and
  // every other position opens the story first.
  // Rule 58, CR-078 amended (owner, 2026-12-09): the cover is retired — Discover opens ON the story — so the 'cover'
  // capture and the tap that opened the story are gone; every other position is captured as before.
  for (final (name, offset) in const [
    ('top', 0.0),
    ('middle', 520.0),
    ('lower', 1500.0),
    ('photos', 2500.0),
    ('end', 6000.0),
  ]) {
    testWidgets('DS-01 Discover story — $name (owner redesign)', (
      tester,
    ) async {
      await _pump(
        tester,
        Brightness.dark,
        DiscoverScreen(
          candidate: _candidate,
          // README §3.1: four photos and three answers — the full canonical sequence.
          photos: const [
            'https://example.invalid/1',
            'https://example.invalid/2',
            'https://example.invalid/3',
            'https://example.invalid/4',
          ],
          onDecide: (_) {},
          onFilters: () {},
        ),
      );
      if (name == 'end') {
        // The list is LAZY, so its length is only known as it is built: scroll until the invitation exists.
        await tester.scrollUntilVisible(
          find.text('Spark and invite to play'),
          400,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -2000),
        );
        await tester.pumpAndSettle();
      } else if (offset > 0) {
        await tester.drag(find.byType(Scrollable).first, Offset(0, -offset));
        await tester.pumpAndSettle();
      }
      await _expectGolden(tester, 'ds-01-story-$name-brand');
    });
  }

  // Owner, 2026-12-04: the opening screen — the logo with the gold "Twinnin" beneath it, as on create-account.
  testWidgets('Launch screen (owner)', (tester) async {
    await _pump(tester, Brightness.dark, const LaunchScreen());
    await tester.runAsync(
      () => precacheImage(
        BrandLogoHeader.logo,
        tester.element(find.byType(LaunchScreen)),
      ),
    );
    await tester.pumpAndSettle();
    await _expectGolden(tester, 'launch-brand');
  });

  // Owner, 2026-12-04: the profile prompts editor (You tab), with two answers.
  testWidgets('Profile prompts editor (owner)', (tester) async {
    await withLogo(
      tester,
      ProfilePromptsScreen(
        board: const PromptBoard(
          maximum: 3,
          questions: [
            PromptQuestion(code: 'ask_me_about', text: 'Ask me about'),
            PromptQuestion(code: 'beat_you_at', text: "A game I'd beat you at"),
          ],
          answers: [
            PromptAnswer(
              question: 'ask_me_about',
              answer: 'The sourdough starter I keep alive against all odds.',
            ),
            PromptAnswer(question: 'beat_you_at', answer: 'Cribbage.'),
          ],
        ),
        onSave: (_) async => true,
        onBack: () {},
      ),
    );
    await _expectGolden(tester, 'profile-prompts-brand');
  });

  // Rule 58 (2026-12-05): the Build Your Story editor goldens (story-editor-brand, story-editor-secret-brand) were
  // replaced by the unified Edit Your Story screen's goldens (profile-02 … profile-07).
  // UNIFIED PROFILE REDESIGN (owner, 2026-12-05) — the nine screenshots the brief asks for. Network photos cannot load
  // in a widget test, so photos render as the gold-edged placeholder fill; every layout, label and state is real.
  group('Unified profile redesign', () {
    const photos = [
      ProfilePhoto(
        id: 'a',
        slot: 0,
        url: 'https://example.invalid/a',
        state: MediaState.approved,
      ),
      ProfilePhoto(
        id: 'b',
        slot: 1,
        url: 'https://example.invalid/b',
        state: MediaState.approved,
      ),
      ProfilePhoto(
        id: 'c',
        slot: 2,
        url: 'https://example.invalid/c',
        state: MediaState.pendingReview,
      ),
    ];
    const answers = [
      PromptAnswer(
        question: 'ask_me_about',
        answer: 'The sourdough starter I keep alive against all odds.',
      ),
      PromptAnswer(question: 'beat_you_at', answer: 'Cribbage.'),
    ];
    String q(String c) =>
        c == 'ask_me_about' ? 'Ask me about' : "A game I'd beat you at";

    Widget editor({int tab = 0}) => EditStoryScreen(
      // CR-075: the server's counts — below the minimums, so the counts and the Discover line show.
      requirements: ProfileRequirements(
        photosCounted: photos.length,
        photosApproved: photos
            .where((p) => p.state == MediaState.approved)
            .length,
        answers: answers.length,
        minPhotos: 6,
        minAnswers: 3,
        onboardingMet: false,
        discoverMet: false,
        onboardingCompleted: true,
      ),
      photos: photos,
      answers: answers,
      questionText: q,
      onAddPhoto: () {},
      onReplacePhoto: (_) {},
      onRemovePhoto: (_) {},
      onReorderPhotos: (_) {},
      onEditAnswers: () {},
      about: const StoryAbout(
        name: 'Alice',
        bio: 'Maps the city by its coffee.',
        gender: 'Woman',
        interestCount: 4,
      ),
      onEditAbout: () {},
      onInterests: () {},
      onPreferences: () {},
      onComfort: () {},
      secret: const SecretSparkStatus(
        state: SecretSparkState.approved,
        shares: [SecretSparkShare(connectionId: 'c1', displayName: 'Rae')],
      ),
      onSecretAdd: () {},
      onSecretRemove: () {},
      onSecretWithdraw: (_) {},
      preview: (_) => DiscoverScreen(
        candidate: const Candidate(
          id: 'preview',
          displayName: 'Alice',
          age: 0,
          bio: 'Maps the city by its coffee.',
          effectiveCeiling: IntensityLevel.icebreaker,
          interests: [
            CandidateInterest(code: 'hiking', label: 'Hiking'),
            CandidateInterest(code: 'coffee', label: 'Coffee'),
          ],
          prompts: [
            CandidatePrompt(
              question: 'Ask me about',
              answer: 'The sourdough starter I keep alive against all odds.',
            ),
            CandidatePrompt(
              question: "A game I'd beat you at",
              answer: 'Cribbage.',
            ),
          ],
          secretSpark: true,
        ),
        photos: const [
          'https://example.invalid/a',
          'https://example.invalid/b',
        ],
        preview: true,
        embedded: true,
        onDecide: (_) {},
      ),
      onBack: () {},
      onDone: () {},
      initialTab: tab,
    );

    Future<void> scrollTo(WidgetTester tester, String text) async {
      await tester.scrollUntilVisible(
        find.text(text),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('1 You tab', (tester) async {
      void noop() {}
      await _pump(
        tester,
        Brightness.dark,
        VerificationStatusScreen(
          status: const EligibilityStatus(
            ageEligibility: AgeEligibilityState.eligible,
            accountVerified: true,
            photoVerification: Capability.unavailable('not_implemented_in_mvp'),
            identityVerification: Capability.unavailable(
              'not_implemented_in_mvp',
            ),
          ),
          onEditStory: noop,
          onDatingPreferences: noop,
          onPersonalDetails: noop,
          onMembership: noop,
          onNotifications: noop,
          onLanguage: noop,
          languageLabel: 'English (Canada)',
          onRegion: noop,
          onBlocked: noop,
          onSafetyResources: noop,
          onPrivacy: noop,
          onSignOut: noop,
          onHelp: noop,
          // The Profile Dashboard's identity: a synthetic person with a Spark Line and no photo (the placeholder).
          header: YouProfileHeader(
            loadSettings: () async => const Result.ok(
              AccountSettings(
                locale: 'en-CA',
                comfort: ComfortLevel.icebreaker,
                jurisdictionCode: 'CA-ON',
                jurisdictionNameEn: 'Ontario',
                jurisdictionNameFr: 'Ontario',
                releaseState: 'dev',
                profile: OwnProfile(
                  displayName: 'Eli',
                  bio: 'My perfect weekend is a long trail, then a patio.',
                ),
              ),
            ),
            loadPhotos: () async => const Result.ok(<ProfilePhoto>[]),
            onEdit: () async {},
          ),
        ),
      );
      // The header's logo is an asset: load it here so the image never depends on which test ran first.
      await tester.runAsync(
        () => precacheImage(
          BrandLogoHeader.logo,
          tester.element(find.byType(VerificationStatusScreen)),
        ),
      );
      await tester.pumpAndSettle();
      await _expectGolden(tester, 'profile-01-you-tab');
    });

    testWidgets('2 Edit your story — photos', (tester) async {
      await _pump(tester, Brightness.dark, editor());
      await _expectGolden(tester, 'profile-02-edit-photos');
    });

    testWidgets('3 Edit your story — questions', (tester) async {
      await _pump(tester, Brightness.dark, editor());
      await scrollTo(
        tester,
        'YOUR MOMENTS',
      ); // CR-076: "Questions" is now "Your Moments"
      await _expectGolden(tester, 'profile-03-edit-questions');
    });

    testWidgets('4 Edit your story — about you', (tester) async {
      await _pump(tester, Brightness.dark, editor());
      // CR-076: About You is an expandable chapter — opened, then shown.
      await scrollTo(tester, 'ABOUT YOU');
      await tester.tap(find.text('ABOUT YOU'));
      await tester.pumpAndSettle();
      await scrollTo(tester, 'ABOUT YOU');
      await _expectGolden(tester, 'profile-04-edit-about');
    });

    testWidgets('5 Edit your story — preview', (tester) async {
      await _pump(tester, Brightness.dark, editor(tab: 1));
      await _expectGolden(tester, 'profile-05-preview');
    });

    testWidgets('6 Update your photo? dialog', (tester) async {
      await _pump(tester, Brightness.dark, editor());
      await tester.tap(find.bySemanticsLabel(RegExp(r'^Photo 3\.')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      await _expectGolden(tester, 'profile-06-photo-dialog');
    });

    testWidgets('7 Edit your story — Secret Spark', (tester) async {
      await _pump(tester, Brightness.dark, editor());
      await scrollTo(tester, 'SHARED WITH');
      await _expectGolden(tester, 'profile-07-secret-spark');
    });

    testWidgets('8 Safety & privacy', (tester) async {
      void noop() {}
      await _pump(
        tester,
        Brightness.dark,
        SafetyPrivacyScreen(
          status: const EligibilityStatus(
            ageEligibility: AgeEligibilityState.eligible,
            accountVerified: true,
            photoVerification: Capability.unavailable('not_implemented_in_mvp'),
            identityVerification: Capability.unavailable(
              'not_implemented_in_mvp',
            ),
          ),
          onBack: noop,
          onSafetyCentre: noop,
          onBlocked: noop,
          onPrivacy: noop,
        ),
      );
      await _expectGolden(tester, 'profile-08-safety-privacy');
    });

    // Profile Experience redesign (2026-12-10): the two new destinations.
    testWidgets('10 Account Settings', (tester) async {
      void noop() {}
      await _pump(
        tester,
        Brightness.dark,
        AccountSettingsScreen(
          onBack: noop,
          onPersonalDetails: noop,
          onNotifications: noop,
          onLanguage: noop,
          languageLabel: 'English (Canada)',
          onRegion: noop,
          onSafetyPrivacy: noop,
          onSignOut: noop,
        ),
      );
      await _expectGolden(tester, 'profile-10-account-settings');
    });

    testWidgets('11 Dating Preferences', (tester) async {
      void noop() {}
      await _pump(
        tester,
        Brightness.dark,
        DatingPreferencesScreen(
          onBack: noop,
          interestedIn: const ['women'],
          preferences: const DiscoveryPreferences(
            ageMin: 25,
            ageMax: 42,
            maxDistanceKm: 50,
          ),
          comfort: ComfortLevel.romantic,
          onInterestedIn: noop,
          onAgeDistance: noop,
          onComfort: noop,
        ),
      );
      await _expectGolden(tester, 'profile-11-dating-preferences');
    });

    // CR-085 (2026-12-11): video selfie verification — the consent step with training OPEN (as it would read once
    // approved), so both choices and the reward line are visible. As shipped, training reads "Not available yet".
    testWidgets('12 Photo verification — consent', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        VideoVerificationScreen(client: _GoldenVerification(), onBack: () {}),
      );
      await _expectGolden(tester, 'profile-12-verification-consent');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await tester.pumpAndSettle();
      await _expectGolden(tester, 'profile-12-verification-consent-lower');
    });

    testWidgets('9 Membership & Connect Minutes', (tester) async {
      await _pump(
        tester,
        Brightness.dark,
        MembershipScreen(
          load: () async => const Result.ok(<Entitlement>[]),
          onBack: () {},
        ),
      );
      await _expectGolden(tester, 'profile-09-membership');
    });
  });

  testWidgets('Story preview — pending photo marked (Chemistry Stories)', (
    tester,
  ) async {
    await _pump(
      tester,
      Brightness.dark,
      DiscoverScreen(
        candidate: _candidate,
        photos: const [
          'https://example.invalid/1',
          'https://example.invalid/2',
        ],
        pendingPhotos: const {1},
        preview: true,
        onDecide: (_) {},
        onBack: () {},
      ),
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    await _expectGolden(tester, 'story-preview-brand');
  });

  testWidgets('Secret Spark — authorised reveal (synthetic image)', (
    tester,
  ) async {
    await _pump(
      tester,
      Brightness.dark,
      SecretSparkViewer(
        url: 'https://example.invalid/secret',
        name: 'Rae',
        onBack: () {},
        imageForTest: MemoryImage(_syntheticGradientPng()),
      ),
    );
    await tester.runAsync(
      () => precacheImage(
        MemoryImage(_syntheticGradientPng()),
        tester.element(find.byType(SecretSparkViewer)),
      ),
    );
    await tester.pumpAndSettle();
    await _expectGolden(tester, 'secret-spark-reveal-brand');
  });

  testWidgets('Secret Spark — refused (one neutral answer)', (tester) async {
    await _pump(
      tester,
      Brightness.dark,
      SecretSparkViewer(url: null, name: 'Rae', onBack: () {}),
    );
    await _expectGolden(tester, 'secret-spark-refused-brand');
  });

  testWidgets('DS-01 story at a small phone (360x640) and 200% text', (
    tester,
  ) async {
    await _pump(
      tester,
      Brightness.dark,
      DiscoverScreen(
        candidate: _candidate,
        photos: const [
          'https://example.invalid/1',
          'https://example.invalid/2',
        ],
        onDecide: (_) {},
        onFilters: () {},
      ),
      textScale: 2.0,
    );
    tester.view.physicalSize = const Size(720, 1280);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _expectGolden(tester, 'ds-01-story-small-200-brand');
  });

  testWidgets('PL Location (owner mockup frame, step 4)', (tester) async {
    await withLogo(
      tester,
      LocationScreen(
        onShare: () {},
        onSkip: () {},
        onBack: () {},
        step: (4, 4),
      ),
    );
    await _expectGolden(tester, 'pl-location-brand');
  });

  group('accessibility', () {
    testWidgets('ON-02 Welcome at 200% text', (tester) async {
      // Added after a real device run at 200% showed the placeholder label
      // overflowing its box and colliding with the headline. The golden suite
      // had only covered ON-08 at 200%, so the composition most sensitive to
      // scaling — a headline inside an image — was untested.
      await _pump(
        tester,
        Brightness.dark,
        WelcomeScreen(onContinue: () {}, onSignIn: () {}),
        textScale: 2.0,
      );
      await _expectGolden(tester, 'on-02-welcome-text200');
    });

    testWidgets('ON-08 at 200% text — display steps down, nothing truncates', (
      tester,
    ) async {
      await _pump(
        tester,
        Brightness.light,
        DateOfBirthScreen(onSubmit: (_, _) {}),
        textScale: 2.0,
      );
      await _expectGolden(tester, 'on-08-dob-text200');
    });
  });
}

/// A call controller already in its ENDED phase, for the golden.
///
/// Built from a one-shot client rather than from the real one: a golden must not
/// depend on a poll interval, and a surface test should not be the place where a
/// timer is discovered to be still pending. The reason is handed in, because the
/// reason is the whole subject of the frame.
Future<CallController> _endedCall(
  WidgetTester tester,
  CallEndReason reason,
) async {
  final controller = CallController(
    client: _GoldenCalls(reason),
    mediaFactory: _GoldenMedia.new,
  );
  // ON THE REAL EVENT LOOP. A widget test runs in a fake-async zone where the
  // clock only moves when the tester pumps, and the controller's teardown awaits
  // a subscription cancel and a stream close — neither of which completes on
  // microtasks alone. Awaited directly here, `hangUp()` never returns and the
  // golden does not fail, it stops. Found exactly that way.
  await tester.runAsync(() async {
    await controller.place(connectionId: 'cn1', medium: CallMedium.voice);
    await controller.hangUp();
  });
  return controller;
}

class _GoldenCalls implements CallsClient {
  _GoldenCalls(this.reason);

  final CallEndReason reason;

  @override
  Future<Result<CallHandle>> start({
    required String connectionId,
    required CallMedium medium,
  }) async => Result.ok(
    CallHandle(
      callId: 'ca11',
      state: CallState.ringing,
      medium: medium,
      isInitiator: true,
      join: const JoinGrant(
        url: 'ws://media.invalid',
        token: 't',
        expiresIn: Duration(seconds: 300),
        e2eeKey: 'k',
      ),
      counterpartyId: 'u1',
    ),
  );

  @override
  Future<Result<CallStatus>> end({
    required String callId,
    bool decline = false,
  }) async => Result.ok(
    CallStatus(
      callId: callId,
      state: CallState.ended,
      medium: CallMedium.voice,
      isInitiator: true,
      endReason: reason,
      displayName: 'Noor',
    ),
  );

  @override
  Future<Result<IncomingCall?>> incoming() async => const Result.ok(null);
  @override
  Future<Result<CallHandle>> accept({required String callId}) =>
      throw UnimplementedError();
  @override
  Future<Result<CallStatus>> status({required String callId}) =>
      throw UnimplementedError();
  @override
  Future<Result<JoinGrant>> token({required String callId}) =>
      throw UnimplementedError();
}

class _GoldenMedia implements CallMedia {
  @override
  Stream<CallMediaEvent> get events => const Stream<CallMediaEvent>.empty();
  @override
  CallMediaState get state => CallMediaState.connected;
  @override
  bool get remoteJoined => false;
  @override
  bool get micEnabled => true;
  @override
  bool get cameraEnabled => false;
  @override
  bool? get speakerOn => true;
  @override
  Future<void> connect({
    required String url,
    required String token,
    required String? e2eeKey,
    required bool video,
  }) async {}
  @override
  Future<void> setMicEnabled(bool enabled) async {}
  @override
  Future<void> setCameraEnabled(bool enabled) async {}
  @override
  Future<void> switchCamera() async {}
  @override
  Future<void> setSpeakerOn(bool on) async {}
  @override
  Widget? localVideo() => null;
  @override
  Widget? remoteVideo() => null;
  @override
  Future<void> disconnect() async {}
  @override
  Future<void> dispose() async {}
}

/// M11-D BILINGUAL QA MODE. Off by default, so the goldens above are untouched.
///
///   flutter test --update-goldens --dart-define=TWINNIN_QA_LOCALE=fr_CA ///     --dart-define=TWINNIN_QA_TEXT_SCALE=2.0 test/screens_golden_test.dart
///
/// renders EVERY screen in this file in the QA locale (and at least the QA text
/// scale), so a French string that overflows its layout fails the run as a
/// RenderFlex overflow — the 15-25% planning figure is badly wrong for short
/// strings (M3-Bilingual-And-Platform §1.1, measured to +163%). The frames are
/// written under `goldens/qa/<locale>-<scale>/`, never over an approved golden,
/// and are the in-context screens the fr-CA reviewer reads the strings in.
const _qaLocale = String.fromEnvironment('TWINNIN_QA_LOCALE');
const _qaTextScale = String.fromEnvironment('TWINNIN_QA_TEXT_SCALE');
bool get _qa => _qaLocale.isNotEmpty;

Locale _qaLocaleValue() {
  final parts = _qaLocale.split('_');
  return Locale(parts.first, parts.length > 1 ? parts[1] : null);
}

double get _qaScale => double.tryParse(_qaTextScale) ?? 1.0;

Future<void> _pump(
  WidgetTester tester,
  Brightness mode,
  Widget screen, {
  Locale locale = const Locale('en', 'CA'),
  double textScale = 1.0,
}) async {
  if (_qa) {
    locale = _qaLocaleValue();
    if (_qaScale > textScale) textScale = _qaScale;
  }
  // Captured at 2x. At 3x the test surface produced a duplicated strip at the
  // top of every screen that carried a bottom action, which the widget tree did
  // not contain — a capture artifact, not a layout bug. 2x is crisp enough to
  // review typography and leaves the images honest.
  tester.view.physicalSize = _phone * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: TwinninTheme.of(mode),
      locale: locale,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          platformBrightness: mode,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: screen,
    ),
  );
  // Settle the entrance beat without waiting on the 2,400 ms light breath, which
  // repeats forever and would never settle.
  await tester.pump(const Duration(milliseconds: 400));
}

/// A candidate with a band key, never a distance (rule 43).
const _candidate = Candidate(
  id: 'f1000000-0000-4000-8000-000000000001',
  displayName: 'Rae',
  age: 29,
  bio: 'Maps the city by its coffee. Will lose at cards gracefully.',
  distanceBand: 'distance.under_5km',
  effectiveCeiling: IntensityLevel.flirty,
  // Synthetic interests (2026-12-04 story redesign); the first is one the viewer shares.
  interests: [
    CandidateInterest(code: 'hiking', label: 'Hiking', shared: true),
    CandidateInterest(code: 'coffee', label: 'Coffee'),
    CandidateInterest(code: 'board_games', label: 'Board games'),
    CandidateInterest(code: 'live_music', label: 'Live music'),
  ],
  // Synthetic prompt answers (0126), as the DEV test accounts carry.
  prompts: [
    CandidatePrompt(
      question: 'Ask me about',
      answer: 'The sourdough starter I keep alive against all odds.',
    ),
    CandidatePrompt(
      question: "A game I'd beat you at",
      answer:
          'Cribbage. I learned from my grandmother and she did not go easy.',
    ),
    CandidatePrompt(
      question: 'My ideal Sunday looks like',
      answer: 'Late breakfast, a long walk, then a board game with friends.',
    ),
  ],
  // 0127: an approved Secret Spark exists — the story shows only a locked teaser.
  secretSpark: true,
);

/// Two matched rows and no connections — the state every M6 row is in (CN-03).
/// The second has a null band, which is how a candidate who hid their distance
/// renders (D-M5-10); it must look identical to "unknown".
final _matches = [
  MatchSummary(
    id: 'm1',
    counterpartyId: 'f1000000-0000-4000-8000-000000000002',
    displayName: 'Noor',
    matchedAt: DateTime.utc(2026, 10, 31, 9),
    distanceBand: 'distance.5_10km',
    effectiveCeiling: IntensityLevel.romantic,
    connected: false,
  ),
  MatchSummary(
    id: 'm2',
    counterpartyId: 'f1000000-0000-4000-8000-000000000004',
    displayName: 'Sam',
    matchedAt: DateTime.utc(2026, 10, 30, 18),
    distanceBand: null,
    effectiveCeiling: IntensityLevel.flirty,
    connected: false,
  ),
];

/// A chat client with a fixed conversation, for the goldens.
///
/// Scripted rather than fixtured from a server: a golden has to render the same
/// pixels every run, and a timestamp or an id that moved would make every image
/// differ for no reason anybody cares about.
class _GoldenChat implements ChatClient {
  _GoldenChat({required this.canSend});

  final bool canSend;

  @override
  Future<domain_result.Result<ConversationHeader>> header({
    required String conversationId,
  }) async => domain_result.Result.ok(
    ConversationHeader(
      conversationId: conversationId,
      canSend: canSend,
      closed: false,
      counterpartyId: 'f1000000-0000-4000-8000-000000000002',
      displayName: 'Noor',
      carriedLevel: 'romantic',
      originGameType: 'would_you_rather',
      refusal: canSend ? null : SendRefusal.unavailable,
      latestSeq: 3,
    ),
  );

  @override
  Future<domain_result.Result<MessagePage>> messages({
    required String conversationId,
    int? beforeSeq,
    int? afterSeq,
    int? limit,
  }) async {
    if (afterSeq != null) {
      return const domain_result.Result.ok(
        MessagePage(messages: [], hasMore: false),
      );
    }
    // Newest first, as the server returns a backward page.
    return domain_result.Result.ok(
      MessagePage(
        messages: [
          _m(3, 'me', 'Tomorrow works. Somewhere with a patio?'),
          _m(
            2,
            'f1000000-0000-4000-8000-000000000002',
            'Ha — same. I would have guessed the other one for you.',
          ),
          _m(1, 'me', 'I did not expect us to agree on that one.'),
        ],
        hasMore: false,
      ),
    );
  }

  // M8-C. The goldens render a live conversation; an archive is its own
  // surface and is not part of these frames.
  @override
  Future<domain_result.Result<List<ArchivedConversation>>> archive() async =>
      const domain_result.Result.ok([]);

  @override
  Future<domain_result.Result<SendOutcome>> send({
    required String conversationId,
    required String body,
    required String clientToken,
  }) async => domain_result.Result.ok(
    SendOutcome(
      id: 'sent',
      seq: 4,
      createdAt: DateTime.utc(2026, 11, 14, 12),
      deduped: false,
    ),
  );

  static ChatMessage _m(int seq, String sender, String body) => ChatMessage(
    id: 'm$seq',
    seq: seq,
    senderId: sender,
    body: body,
    createdAt: DateTime.utc(2026, 11, 14, 11, seq),
  );
}

ChatController _chat({bool canSend = true}) => ChatController(
  client: _GoldenChat(canSend: canSend),
  analytics: const ConsoleAnalytics(),
  conversationId: 'c0000000-0000-4000-8000-000000000001',
  pollInterval: const Duration(hours: 1),
);

/// Notification preferences with a window and a zone, for the goldens.
class _GoldenNotifications implements NotificationsClient {
  const _GoldenNotifications();

  @override
  Future<domain_result.Result<NotificationPreferences>> preferences() async =>
      const domain_result.Result.ok(
        NotificationPreferences(
          pushEnabled: true,
          timezone: 'America/Toronto',
          quietHours: QuietHours(start: '22:00', end: '07:00'),
        ),
      );

  @override
  Future<domain_result.Result<NotificationPreferences>> updatePreferences({
    String? timezone,
    String? quietStart,
    String? quietEnd,
    bool? pushEnabled,
    bool clearQuietHours = false,
  }) => preferences();

  @override
  Future<domain_result.Result<void>> registerDevice({
    required String token,
    required String platform,
  }) async => const domain_result.Result.ok(null);

  @override
  Future<domain_result.Result<int>> revokeDevice({String? token}) async =>
      const domain_result.Result.ok(0);
}

NotificationsController _notifications() => NotificationsController(
  client: const _GoldenNotifications(),
  analytics: const ConsoleAnalytics(),
);

DiscoveryController _controller() => DiscoveryController(
  client: FixtureDiscoveryClient(),
  analytics: const ConsoleAnalytics(),
);

/// QA mode also REPORTS every paragraph that hit its line limit. A `maxLines`
/// row never throws — it truncates in silence, which is how "Jouez pour
/// commencer à" lost its last word on CN-01 at 100% text — so the reviewer gets
/// a list of strings too long for their place, one `TRUNCATED` line each.
void _reportTruncation(WidgetTester tester, String name) {
  void visit(RenderObject node) {
    if (node is RenderParagraph && node.didExceedMaxLines) {
      // ignore: avoid_print
      print('TRUNCATED [$name] ${node.text.toPlainText()}');
    }
    node.visitChildren(visit);
  }

  final root = tester.binding.renderViews.first;
  visit(root);
}

Future<void> _expectGolden(WidgetTester tester, String name) async {
  if (_qa) _reportTruncation(tester, name);
  await _expectGoldenFile(tester, name);
}

Future<void> _expectGoldenFile(WidgetTester tester, String name) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile(
    _qa
        ? 'goldens/qa/$_qaLocale-${_qaScale.toStringAsFixed(1)}/$name.png'
        : 'goldens/$name.png',
  ),
);

/// M9-A. A plan with the three states worth looking at in one frame: an option
/// both people voted for, one nobody has voted for, and one the drinking-age
/// gate refused with its reason attached.
DatePlan _datePlanFixture({bool confirmed = false}) => DatePlan(
  id: 'plan-1',
  state: confirmed ? DatePlanState.confirmed : DatePlanState.open,
  selectedOptionId: confirmed ? 'opt-1' : null,
  options: [
    DateOption(
      id: 'opt-1',
      venue: const DateVenue(
        name: 'Dark Horse Espresso',
        address: '215 Spadina Ave, Toronto',
        hours: 'Mon-Sun 07:00-19:00',
        currency: 'CAD',
        jurisdiction: 'CA-ON',
      ),
      dateType: DateType.coffee,
      when: DateTime(2026, 12, 5, 11),
      note: 'Quiet enough to actually talk.',
      proposedByMe: true,
      eligible: true,
      alcoholInvolved: false,
      alcoholSource: AlcoholSource.none,
      gateReason: GateReason.ok,
      minimumAge: null,
      requiresCrossBorder: false,
      iAcknowledged: false,
      theyAcknowledged: false,
      myVote: true,
      theirVote: true,
    ),
    DateOption(
      id: 'opt-2',
      venue: const DateVenue(
        name: 'Trinity Bellwoods Park',
        address: '790 Queen St W, Toronto',
        // A venue that publishes NO hours — a real case, rendered honestly.
        hours: null,
        currency: 'CAD',
        jurisdiction: 'CA-ON',
      ),
      dateType: DateType.outdoors,
      when: DateTime(2026, 12, 6, 14),
      note: null,
      proposedByMe: false,
      eligible: true,
      alcoholInvolved: false,
      alcoholSource: AlcoholSource.none,
      gateReason: GateReason.ok,
      minimumAge: null,
      requiresCrossBorder: false,
      iAcknowledged: false,
      theyAcknowledged: false,
      myVote: false,
      theirVote: false,
    ),
    DateOption(
      id: 'opt-3',
      venue: const DateVenue(
        name: 'Bar Raval',
        address: '505 College St, Toronto',
        hours: 'Tue-Sun 18:00-02:00',
        currency: 'CAD',
        jurisdiction: 'CA-ON',
      ),
      dateType: DateType.drinks,
      when: DateTime(2026, 12, 7, 20),
      note: null,
      proposedByMe: false,
      eligible: false,
      alcoholInvolved: true,
      alcoholSource: AlcoholSource.dateType,
      gateReason: GateReason.underMinimumAge,
      minimumAge: 19,
      requiresCrossBorder: false,
      iAcknowledged: false,
      theyAcknowledged: false,
      myVote: false,
      theirVote: false,
    ),
  ],
);

DatesController _datesController(DatePlan plan) =>
    DatesController(client: _StaticDates(plan))..debugSeed(plan);

class _StaticDates implements DatesClient {
  _StaticDates(this.plan);
  final DatePlan plan;

  @override
  Future<Result<DatePlan?>> current({required String conversationId}) async =>
      Result.ok(plan);
  @override
  Future<Result<DatePlan>> open({required String conversationId}) async =>
      Result.ok(plan);
  @override
  Future<Result<DatePlan>> view({required String planId}) async =>
      Result.ok(plan);
  @override
  Future<Result<DateOption>> propose({
    required String planId,
    required String venueId,
    required DateType dateType,
    required DateTime when,
    String? note,
    bool? involvesAlcohol,
    VenueSource source = VenueSource.devFixture,
    String? areaId,
  }) async => Result.ok(plan.options.first);
  @override
  Future<Result<DatePlan>> vote({
    required String planId,
    required String optionId,
    bool withdraw = false,
  }) async => Result.ok(plan);
  @override
  Future<Result<DatePlan>> acknowledge({
    required String planId,
    required String optionId,
  }) async => Result.ok(plan);
  @override
  Future<Result<void>> cancel({required String planId}) async =>
      const Result.ok(null);
  @override
  Future<Result<List<VenueChoice>>> venues({
    String? areaId,
    DateType? dateType,
    String? category,
  }) async => const Result.ok([]);

  @override
  Future<Result<VenueAreas>> areas() async =>
      const Result.ok(VenueAreas(areas: []));

  @override
  Future<Result<VenueDetailsResult>> venueDetails({
    required String optionId,
    bool includePhoto = false,
  }) async => const Result.ok(VenueDetailsResult(VenueDetailsStatus.none));

  @override
  Future<Result<BookingStatus>> booking({required String planId}) async =>
      const Result.ok(
        BookingStatus(
          state: BookingState.none,
          provider: null,
          hasProviderReference: false,
          bookingUrl: null,
          websiteUrl: null,
        ),
      );

  @override
  Future<Result<BookingStatus>> startHandoff({
    required String planId,
    required String optionId,
  }) async => booking(planId: planId);
}

/// M9-B venue fixtures: the rows a confident layout gets wrong.
List<VenueChoice> _venueFixtures() => const [
  VenueChoice(
    id: 'v1',
    name: 'Dark Horse Espresso',
    address: '215 Spadina Ave, Toronto',
    hours: 'Mon-Sun 07:00-19:00',
    currency: 'CAD',
    jurisdiction: 'CA-ON',
    servesAlcohol: false,
    category: 'cafe',
    area: 'Toronto — Downtown',
    priceBand: 1,
    websiteUrl: 'https://darkhorseespresso.com',
    bookingUrl: null,
    // NULL EVERYWHERE TODAY: no provider is approved, so no venue has a photo
    // reference and the surface renders its typographic treatment.
    photoRef: null,
  ),
  VenueChoice(
    id: 'v2',
    name: 'Trinity Bellwoods Park',
    address: '790 Queen St W, Toronto',
    // A venue that publishes NO hours — a real case, not missing data.
    hours: null,
    currency: 'CAD',
    jurisdiction: 'CA-ON',
    servesAlcohol: false,
    category: 'outdoors',
    area: 'Toronto — West End',
    priceBand: null,
    websiteUrl: null,
    bookingUrl: null,
    photoRef: null,
  ),
  VenueChoice(
    id: 'v3',
    name:
        'The Extraordinarily Long And Quite Unreasonably Named '
        'Neighbourhood Bistro & Wine Room',
    address: '1 Long Name Lane, Toronto',
    hours: null,
    currency: 'USD',
    jurisdiction: 'US-NY',
    servesAlcohol: true,
    category: 'restaurant',
    area: 'New York — Manhattan',
    // A US price band, shown WITH its currency and never converted (FDD A5).
    priceBand: 4,
    websiteUrl: null,
    bookingUrl: null,
    photoRef: null,
  ),
];

List<SearchArea> _areaFixtures() => const [
  SearchArea(id: 'a1', name: 'Toronto — Downtown', jurisdiction: 'CA-ON'),
  SearchArea(id: 'a2', name: 'New York — Manhattan', jurisdiction: 'US-NY'),
];

// ------------------------------------------------------------------ M9-B provider fixtures
const _providerCategories = [
  'restaurant',
  'cafe',
  'bar',
  'cinema',
  'activity',
  'outdoors',
];

/// A SYNTHETIC image, generated for the goldens: two warm light pools on a gradient. Not a
/// photograph of anywhere.
final _syntheticPhoto = MemoryImage(
  File('test/fixtures/venue_photo_synthetic.png').readAsBytesSync(),
);

/// Pumps, then lets the image decode outside the fake clock so the golden shows it.
Future<void> _pumpWithPhoto(
  WidgetTester tester,
  Brightness mode,
  Widget screen, {
  Locale locale = const Locale('en', 'CA'),
  double textScale = 1.0,
}) async {
  await _pump(tester, mode, screen, locale: locale, textScale: textScale);
  await tester.runAsync(() async {
    final element = tester.element(find.byType(DateOptionsScreen));
    await precacheImage(_syntheticPhoto, element);
  });
  await tester.pumpAndSettle();
}

List<VenueChoice> _providerResults() => const [
  VenueChoice(
    id: 'ChIJ_bar_raval',
    source: VenueSource.googlePlaces,
    name: 'Bar Raval',
    address: '505 College St, Toronto, ON M6G 1A4, Canada',
    hours: null,
    currency: 'CAD',
    jurisdiction: 'CA-ON',
    servesAlcohol: true,
    category: 'bar',
    area: null,
    priceBand: null,
    websiteUrl: null,
    bookingUrl: null,
    photoRef: null,
  ),
  VenueChoice(
    id: 'ChIJ_long_name',
    source: VenueSource.googlePlaces,
    name:
        'The Extraordinarily Long And Quite Unreasonably Named Neighbourhood Bistro & Wine Room',
    address: '1 Long Name Lane, Toronto, ON, Canada',
    hours: null,
    currency: 'CAD',
    jurisdiction: 'CA-ON',
    servesAlcohol: true,
    category: 'bar',
    area: null,
    priceBand: null,
    websiteUrl: null,
    bookingUrl: null,
    photoRef: null,
  ),
];

/// The M9-A plan with its venues from Google: the emphasised option has details AND a
/// photograph, the second is STALE, the third has details and no photograph.
DatesController _providerDatesController({bool photo = true}) {
  final base = _datePlanFixture();
  DateOption provider(DateOption o) => DateOption(
    id: o.id,
    venue: const DateVenue(
      name: '',
      address: null,
      hours: null,
      currency: 'CAD',
      jurisdiction: 'CA-ON',
      source: VenueSource.googlePlaces,
    ),
    dateType: o.dateType,
    when: o.when,
    note: o.note,
    proposedByMe: o.proposedByMe,
    eligible: o.eligible,
    alcoholInvolved: o.alcoholInvolved,
    alcoholSource: o.alcoholSource,
    gateReason: o.gateReason,
    minimumAge: o.minimumAge,
    requiresCrossBorder: o.requiresCrossBorder,
    iAcknowledged: o.iAcknowledged,
    theyAcknowledged: o.theyAcknowledged,
    myVote: o.myVote,
    theirVote: o.theirVote,
  );
  final plan = DatePlan(
    id: base.id,
    state: base.state,
    selectedOptionId: base.selectedOptionId,
    options: base.options.map(provider).toList(),
  );
  const week = [
    'Monday: 7:00 AM – 7:00 PM',
    'Tuesday: 7:00 AM – 7:00 PM',
    'Wednesday: 7:00 AM – 7:00 PM',
    'Thursday: 7:00 AM – 7:00 PM',
    'Friday: 7:00 AM – 7:00 PM',
    'Saturday: 8:00 AM – 6:00 PM',
    'Sunday: 8:00 AM – 6:00 PM',
  ];
  return _datesController(plan)
    ..debugSeedDetails(
      'opt-1',
      VenueDetailsResult(
        VenueDetailsStatus.ok,
        VenueDetails(
          name: 'Dark Horse Espresso',
          address: '215 Spadina Ave, Toronto, ON M5T 2C7, Canada',
          weekdayHours: week,
          priceBand: 1,
          currency: 'CAD',
          websiteUrl: 'https://darkhorseespresso.com',
          googleMapsUri: 'https://maps.google.com/?cid=1',
          photo: photo
              ? const VenuePhoto(
                  uri: 'https://lh3.googleusercontent.com/p/synthetic',
                  authors: [
                    PhotoAuthor(
                      name: 'A. Photographer',
                      uri: 'https://maps.google.com/maps/contrib/1',
                    ),
                  ],
                  googleMapsUri: 'https://www.google.com/maps/photo',
                )
              : null,
        ),
      ),
    )
    ..debugSeedDetails(
      'opt-2',
      const VenueDetailsResult(VenueDetailsStatus.stale),
    )
    ..debugSeedDetails(
      'opt-3',
      const VenueDetailsResult(
        VenueDetailsStatus.ok,
        VenueDetails(
          name: 'Bar Raval',
          address: '505 College St, Toronto, ON M6G 1A4, Canada',
          weekdayHours: null,
          priceBand: 3,
          currency: 'CAD',
          websiteUrl: 'https://barraval.com',
          googleMapsUri: 'https://maps.google.com/?cid=3',
          photo: null,
        ),
      ),
    );
}

/// M9-C. The after-care state, seeded through the controller's own `load()` from a
/// client that answers as the server would.
Future<DateSafetyController> _safety({
  DateCheckin? checkin,
  bool feedbackOpen = false,
}) async {
  final c = DateSafetyController(client: _SafetyFixture(checkin, feedbackOpen));
  await c.load('plan-1');
  return c;
}

DateCheckin _scheduledCheckin({bool held = false, ContactState? contactState}) {
  final due = DateTime.utc(2026, 11, 22, 3);
  return DateCheckin(
    id: 'c1',
    state: CheckinState.scheduled,
    dueAt: due,
    alertAt: due.add(const Duration(minutes: 30)),
    reminderAt: held ? due.add(const Duration(hours: 9)) : due,
    graceMinutes: 30,
    contactName: 'Sam',
    contactHint: '•••23',
    shareTime: true,
    shareVenue: true,
    notifiedAt: null,
    resolutionPending: false,
    contactState: contactState,
  );
}

class _SafetyFixture implements DateSafetyClient {
  _SafetyFixture(this.held, this.feedbackOpen);

  final DateCheckin? held;
  final bool feedbackOpen;

  // The approved rows (0071, 0072), as the server serves them.
  @override
  Future<domain_result.Result<CheckinSettings>> settings() async =>
      domain_result.Result.ok(
        const CheckinSettings(
          graceDefault: 30,
          graceChoices: [15, 30, 60, 120],
          dueDefaultAfterDate: Duration(minutes: 180),
        ),
      );
  @override
  Future<domain_result.Result<DateCheckin?>> checkin({
    required String planId,
  }) async => domain_result.Result.ok(held);

  @override
  Future<domain_result.Result<DateFeedback>> feedback({
    required String planId,
  }) async => domain_result.Result.ok(
    DateFeedback(eligible: feedbackOpen, intent: null),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// M9-D. The resources as the server serves them (0073's seed rows), loaded through the
/// controller — and, offline, from a device copy.
Future<SafetyResourcesController> _resources({
  bool withDate = false,
  bool offline = false,
}) async {
  final served = SafetyResources.fromJson({
    'home': {
      'jurisdiction': 'CA-ON',
      'name_en': 'Ontario',
      'name_fr': 'Ontario',
      'resources': [
        {
          'key': 'ca-emergency',
          'version': 1,
          'type': 'emergency',
          'name_en': '9-1-1',
          'name_fr': '9-1-1',
          'phone': '911',
          'sms': null,
          'url': null,
        },
        {
          'key': 'ca-988',
          'version': 1,
          'type': 'crisis',
          'name_en': '9-8-8: Suicide Crisis Helpline',
          'name_fr': null,
          'phone': '988',
          'sms': '988',
          'url': 'https://988.ca/',
        },
      ],
    },
    'date': withDate
        ? {
            'jurisdiction': 'US-NY',
            'name_en': 'New York',
            'name_fr': 'New York',
            'resources': [
              {
                'key': 'us-emergency',
                'version': 1,
                'type': 'emergency',
                'name_en': '911',
                'name_fr': null,
                'phone': '911',
                'sms': null,
                'url': null,
              },
              {
                'key': 'us-988',
                'version': 1,
                'type': 'crisis',
                'name_en': '988 Suicide & Crisis Lifeline',
                'name_fr': null,
                'phone': '988',
                'sms': '988',
                'url': 'https://988lifeline.org/',
              },
            ],
          }
        : null,
  });
  final store = _ResourceStoreFixture();
  if (offline) store.copy = SavedResources(served, DateTime(2026, 11, 17));
  final c = SafetyResourcesController(
    client: _ResourcesFixture(offline ? null : served),
    store: store,
    launcher: _NoLauncher(),
  );
  await c.load(planId: withDate ? 'plan-1' : null);
  return c;
}

class _ResourcesFixture implements SafetyResourcesClient {
  _ResourcesFixture(this.served);
  final SafetyResources? served;

  @override
  Future<domain_result.Result<SafetyResources>> load({String? planId}) async =>
      served == null
      ? const domain_result.Result.failure(
          domain_result.DomainFailure(
            kind: domain_result.FailureKind.offline,
            code: 'offline',
          ),
        )
      : domain_result.Result.ok(served!);
}

class _ResourceStoreFixture implements ResourceStore {
  SavedResources? copy;

  @override
  Future<SavedResources?> read(String scope) async => copy;

  @override
  Future<void> write(
    String scope,
    SafetyResources resources,
    DateTime at,
  ) async {}
}

class _NoLauncher implements ResourceLauncher {
  @override
  Future<bool> dial(String digits) async => false;
  @override
  Future<bool> text(String digits) async => false;
  @override
  Future<bool> open(ExternalLink link) async => false;
}

/// A synthetic image for the reveal golden: a warm gradient, a photograph of nobody (rule 59).
Uint8List _syntheticGradientPng() {
  const w = 120, h = 160;
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    for (var x = 0; x < w; x++) {
      raw.add([120 + x ~/ 2, 40 + y ~/ 4, 50 + (x + y) ~/ 6]);
    }
  }
  List<int> chunk(String type, List<int> data) {
    final t = type.codeUnits;
    final crc = _crc32([...t, ...data]);
    return [..._be32(data.length), ...t, ...data, ..._be32(crc)];
  }

  final ihdr = [..._be32(w), ..._be32(h), 8, 2, 0, 0, 0];
  final idat = ZLibCodec().encode(raw.toBytes());
  return Uint8List.fromList([
    137,
    80,
    78,
    71,
    13,
    10,
    26,
    10,
    ...chunk('IHDR', ihdr),
    ...chunk('IDAT', idat),
    ...chunk('IEND', const []),
  ]);
}

List<int> _be32(int v) => [
  (v >> 24) & 255,
  (v >> 16) & 255,
  (v >> 8) & 255,
  v & 255,
];

int _crc32(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c ^= b;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
  }
  return c ^ 0xFFFFFFFF;
}

/// CR-085: a fixed status for the verification goldens — training and the reward OPEN, nothing consented yet.
class _GoldenVerification implements VerificationClient {
  @override
  Future<Result<VerificationStatus>> status() async => const Result.ok(
    VerificationStatus(
      videoAvailable: true,
      trainingOffered: true,
      trainingAvailable: true,
      rewardAvailable: true,
      photoVerified: false,
      state: VerificationState.none,
      videoConsent: false,
      trainingConsent: false,
      captureSeconds: 6,
      videoNoticeVersion: 1,
      trainingNoticeVersion: 1,
    ),
  );
  @override
  Future<Result<void>> consent(
    VerificationConsent kind,
    int noticeVersion,
  ) async => const Result.ok(null);
  @override
  Future<Result<void>> withdraw(VerificationConsent kind) async =>
      const Result.ok(null);
  @override
  Future<Result<VerificationAttempt>> start() async => const Result.ok(
    VerificationAttempt(
      id: 'a',
      prompts: ['centre', 'left', 'up', 'right', 'down'],
      captureSeconds: 6,
    ),
  );
  @override
  Future<Result<void>> submit(
    String attemptId,
    VerificationParts parts,
  ) async => const Result.ok(null);
  @override
  Future<Result<DateTime>> redeemReward() async => Result.ok(DateTime(2027));
  @override
  Future<Result<void>> devErase() async => const Result.ok(null);
}
