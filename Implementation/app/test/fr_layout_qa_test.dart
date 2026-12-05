/// M11-D final bilingual QA: the screens OUTSIDE the golden suite, in fr-CA, on the APPROVED French.
///
/// `screens_golden_test.dart`'s QA mode covers the 103 golden cases; these are the screen classes it
/// never renders — onboarding, Help, the restriction and report surfaces, the connection, the Play tab
/// and the five game stages. Each is rendered at a 390 x 844 phone at 100% and at 200% text:
///
/// * a layout overflow fails the test (Flutter reports it as an exception);
/// * a paragraph that hits its line limit is collected, and any truncation of APPROVED COPY fails —
///   fixture data (names, bios, prompts) is not copy and is listed separately.
///
/// Real, long approved French is used where content length matters (interest labels from the
/// approved set), because a short fixture would hide exactly the expansion this test exists for.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/support_controller.dart';
import 'package:twinnin/design/components/screen.dart';
import 'package:twinnin/design/surface.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/connections.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/restriction.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/domain/support.dart';
import 'package:twinnin/features/account/help_screen.dart';
import 'package:twinnin/features/connections/connection_screen.dart';
import 'package:twinnin/features/connections/report_screen.dart';
import 'package:twinnin/features/onboarding/interests_screen.dart';
import 'package:twinnin/features/onboarding/jurisdiction_screen.dart';
import 'package:twinnin/features/onboarding/location_screen.dart';
import 'package:twinnin/features/onboarding/photos_screen.dart';
import 'package:twinnin/features/onboarding/profile_screen.dart';
import 'package:twinnin/features/play/answer_commit.dart';
import 'package:twinnin/features/play/chemistry_cards/chemistry_cards_stage.dart';
import 'package:twinnin/features/play/guess_me/guess_me_stage.dart';
import 'package:twinnin/features/play/play_controller.dart';
import 'package:twinnin/features/play/play_tab.dart';
import 'package:twinnin/features/play/red_green_flag/red_green_flag_stage.dart';
import 'package:twinnin/features/play/who_is_more_likely/who_is_more_likely_stage.dart';
import 'package:twinnin/features/play/would_you_rather/would_you_rather_stage.dart';
import 'package:twinnin/features/safety/region_unavailable_screen.dart';
import 'package:twinnin/features/safety/restriction_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

// fr-CA by default; `--dart-define=TWINNIN_QA_LOCALE=en_CA` runs the same screens in English as the
// control, to tell a French problem from a layout problem.
const _qaLocale = String.fromEnvironment(
  'TWINNIN_QA_LOCALE',
  defaultValue: 'fr_CA',
);
final _fr = Locale(_qaLocale.split('_').first, _qaLocale.split('_').last);

/// Fixture CONTENT (not copy): a truncation inside one of these is a property of the data.
const _fixtureContent = {
  'Montagnes ou mer?',
  'Qui est le plus susceptible d\'écrire en premier?',
};

final _truncatedCopy = <String>[];
final _truncatedFixture = <String>[];

Future<void> _show(
  WidgetTester t,
  String name,
  Widget screen,
  double scale, {
  bool workshop = false,
}) async {
  t.view.physicalSize = const Size(390 * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: TwinninTheme.of(Brightness.light),
      locale: _fr,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: workshop
          ? TwinninScreen(surfaceClass: SurfaceClass.workshop, child: screen)
          : screen,
    ),
  );
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
  void visit(RenderObject node) {
    if (node is RenderParagraph && node.didExceedMaxLines) {
      final text = node.text.toPlainText();
      (_fixtureContent.contains(text) ? _truncatedFixture : _truncatedCopy).add(
        '[$name @ $scale] $text',
      );
    }
    node.visitChildren(visit);
  }

  visit(t.binding.renderViews.first);
  await t.pumpWidget(const SizedBox.shrink());
}

const _prompt = RoundPrompt(
  roundIndex: 0,
  sourceId: 's',
  sourceVersion: 1,
  locale: 'fr-CA',
  promptText: 'Montagnes ou mer?',
  options: [
    PromptOption(key: 'a', label: 'Montagnes'),
    PromptOption(key: 'b', label: 'Mer'),
  ],
);
const _who = RoundPrompt(
  roundIndex: 0,
  sourceId: 's',
  sourceVersion: 1,
  locale: 'fr-CA',
  promptText: 'Qui est le plus susceptible d\'écrire en premier?',
  options: [],
);

/// Long approved interest labels, so the picker meets real French length.
const _labels = [
  'Casse-têtes et mots croisés',
  'Événements communautaires',
  'Quiz et jeux-questionnaires',
  'Moments en tête-à-tête',
  'Bière de microbrasserie',
  'Escalade de bloc',
  'Ski et planche à neige',
  'Émissions culinaires',
  'Spectacles d\'humour',
  'Réalisation de films',
  'Régions viticoles',
  'Bénévolat',
];

class _Support implements SupportClient {
  @override
  Future<Result<List<SupportCaseSummary>>> mine() async => const Result.ok([]);
  @override
  Future<Result<SupportThread>> thread(String caseId) async => Result.ok(
    SupportThread(
      status: SupportStatus.resolved,
      category: SupportCategory.technical,
      messages: [
        SupportMessage(
          fromSupport: false,
          body: "L'application plante",
          at: DateTime(2026, 11, 18, 10),
        ),
        SupportMessage(
          fromSupport: true,
          body: 'C\'est corrigé',
          at: DateTime(2026, 11, 18, 11),
        ),
      ],
    ),
  );
  @override
  Future<Result<String>> open(SupportCategory category, String body) async =>
      const Result.ok('new');
  @override
  Future<Result<void>> reply(String caseId, String body) async =>
      const Result.ok(null);
}

class _Restrictions implements RestrictionClient {
  @override
  final Listenable refusals = ValueNotifier<int>(0);
  @override
  Future<Result<void>> appeal(String body) async => const Result.ok(null);
  @override
  Future<Result<Restriction?>> status() async => const Result.ok(null);
}

class _Lobby extends UnavailableGameClient {
  const _Lobby();
  @override
  Future<Result<PlayState>> state() async => const Result.ok(
    PlayState(
      invitations: [
        PendingInvitation(
          id: 'i',
          game: 'who_is_more_likely',
          isInvitee: true,
          counterpartyName: 'Gabrielle',
        ),
      ],
      sessions: [],
    ),
  );
}

Map<String, Widget Function()> _screens() => {
  'jurisdiction': () => JurisdictionScreen(onChoose: (_) {}),
  'jurisdiction-closed': () => JurisdictionScreen(
    onChoose: (_) {},
    closedPlace: 'Île-du-Prince-Édouard',
  ),
  'profile': () => ProfileScreen(
    onSave:
        ({
          required String displayName,
          required String genderIdentity,
          String? bio,
          String? selfDescribe,
        }) {},
  ),
  'interests': () => InterestsScreen(
    catalogue: InterestCatalogue(
      minimum: 3,
      maximum: 10,
      selected: const {},
      tags: [
        for (var i = 0; i < _labels.length; i++)
          InterestTag(
            code: 't$i',
            category: i < 6 ? 'Sorties' : 'Plein air',
            label: _labels[i],
            labelLocale: 'fr-CA',
          ),
      ],
    ),
    onSave: (_) {},
  ),
  'photos': () => PhotosScreen(
    photos: const [
      ProfilePhoto(
        id: 'a',
        slot: 0,
        url: 'https://example.invalid/a',
        state: MediaState.pendingReview,
      ),
      ProfilePhoto(
        id: 'b',
        slot: 1,
        url: 'https://example.invalid/b',
        state: MediaState.rejected,
      ),
    ],
    onAdd: () {},
    onRemove: (_) {},
    onDone: () {},
  ),
  'location': () => LocationScreen(onShare: () {}, onSkip: () {}),
  'restriction': () => RestrictionScreen(
    restriction: const Restriction(
      kind: RestrictionKind.temporary,
      category: 'harassment',
      until: null,
      appeal: AppealState.none,
    ),
    onAppeal: () {},
    onContinue: () {},
  ),
  'restriction-appeal': () => RestrictionAppealScreen(
    client: _Restrictions(),
    onBack: () {},
    onSent: () {},
  ),
  'region-unavailable': () => RegionUnavailableScreen(
    onContinue: () {},
    onHelp: () {},
    onSafetyResources: () {},
  ),
  'help': () => HelpScreen(
    controller: SupportController(client: _Support()),
    onBack: () {},
    onSafetyResources: () {},
  ),
  'help-compose': () => HelpComposeScreen(
    controller: SupportController(client: _Support()),
    onBack: () {},
    onSent: () {},
    onSafetyResources: () {},
  ),
  'help-thread': () => HelpThreadScreen(
    caseId: 'c1',
    controller: SupportController(client: _Support()),
    onBack: () {},
  ),
  'report': () => ReportScreen(
    displayName: 'Gabrielle',
    onBack: () {},
    onSubmit:
        ({
          required ReportReason reason,
          String? narrative,
          required bool alsoBlock,
        }) async => true,
  ),
  'connection': () => ConnectionScreen(
    connection: ConnectionSummary(
      id: 'c1',
      counterpartyId: 'u2',
      displayName: 'Gabrielle',
      connectedAt: DateTime.utc(2026, 11, 14),
      conversationId: 'v1',
      carriedLevel: 'icebreaker',
      originGameType: 'who_is_more_likely',
    ),
    onBack: () {},
    onBlock: () {},
    onReport: () {},
  ),
};

Map<String, Widget Function()> _stages() => {
  'chemistry-cards': () => ChemistryCardsStage(
    level: IntensityLevel.icebreaker,
    prompt: _prompt,
    roundLabel: 'Manche 1',
    levelLabel: 'Brise-glace',
    counterpartyName: 'Gabrielle',
    remainingInDeck: 4,
    onAnswer: (_) async => AnswerCommit.committed,
    reveal: () async => null,
    onNextRound: () {},
    onLeave: () {},
    onSafety: () {},
  ),
  'would-you-rather': () => WouldYouRatherStage(
    level: IntensityLevel.icebreaker,
    prompt: _prompt,
    roundLabel: 'Manche 1',
    levelLabel: 'Brise-glace',
    counterpartyName: 'Gabrielle',
    onAnswer: (_) async => AnswerCommit.committed,
    reveal: () async => null,
    onNextRound: () {},
    onLeave: () {},
    onSafety: () {},
  ),
  'who-is-more-likely': () => WhoIsMoreLikelyStage(
    level: IntensityLevel.icebreaker,
    prompt: _who,
    roundLabel: 'Manche 1',
    levelLabel: 'Brise-glace',
    counterpartyName: 'Gabrielle',
    onAnswer: (_) async => AnswerCommit.committed,
    reveal: () async => null,
    onNextRound: () {},
    onLeave: () {},
    onSafety: () {},
  ),
  'guess-me-predictor': () => GuessMeStage(
    level: IntensityLevel.icebreaker,
    prompt: const RoundPrompt(
      roundIndex: 0,
      sourceId: 's',
      sourceVersion: 1,
      locale: 'fr-CA',
      promptText: 'Montagnes ou mer?',
      options: [
        PromptOption(key: 'a', label: 'Montagnes'),
        PromptOption(key: 'b', label: 'Mer'),
      ],
      role: RoundRole.predictor,
    ),
    roundLabel: 'Manche 1',
    levelLabel: 'Brise-glace',
    counterpartyName: 'Gabrielle',
    onAnswer: (_) async => AnswerCommit.committed,
    reveal: () async => null,
    onNextRound: () {},
    onLeave: () {},
    onSafety: () {},
  ),
  'guess-me-subject': () => GuessMeStage(
    level: IntensityLevel.icebreaker,
    prompt: const RoundPrompt(
      roundIndex: 0,
      sourceId: 's',
      sourceVersion: 1,
      locale: 'fr-CA',
      promptText: 'Montagnes ou mer?',
      options: [
        PromptOption(key: 'a', label: 'Montagnes'),
        PromptOption(key: 'b', label: 'Mer'),
      ],
      role: RoundRole.subject,
    ),
    roundLabel: 'Manche 1',
    levelLabel: 'Brise-glace',
    counterpartyName: 'Gabrielle',
    onAnswer: (_) async => AnswerCommit.committed,
    reveal: () async => null,
    onNextRound: () {},
    onLeave: () {},
    onSafety: () {},
  ),
  'red-green-flag': () => RedGreenFlagStage(
    level: IntensityLevel.icebreaker,
    prompt: const RoundPrompt(
      roundIndex: 0,
      sourceId: 's',
      sourceVersion: 1,
      locale: 'fr-CA',
      promptText: 'Montagnes ou mer?',
      options: [
        PromptOption(key: 'red', label: 'Drapeau rouge'),
        PromptOption(key: 'green', label: 'Drapeau vert'),
      ],
    ),
    roundLabel: 'Manche 1',
    levelLabel: 'Brise-glace',
    counterpartyName: 'Gabrielle',
    onAnswer: (_) async => AnswerCommit.committed,
    reveal: () async => null,
    onNextRound: () {},
    onLeave: () {},
    onSafety: () {},
  ),
};

void main() {
  for (final scale in [1.0, 2.0]) {
    group('fr-CA at ${(scale * 100).round()}%', () {
      for (final e in _screens().entries) {
        testWidgets(e.key, (t) => _show(t, e.key, e.value(), scale));
      }
      for (final e in _stages().entries) {
        testWidgets(e.key, (t) => _show(t, e.key, e.value(), scale));
      }
      testWidgets('play-tab', (t) async {
        final controller = PlayController(client: const _Lobby());
        await controller.refresh();
        await _show(
          t,
          'play-tab',
          PlayTab(
            controller: controller,
            matches: () async => const Result.ok(<MatchSummary>[]),
          ),
          scale,
          workshop: true,
        );
      });
    });
  }

  tearDownAll(() {
    for (final line in _truncatedFixture) {
      // ignore: avoid_print
      print('TRUNCATED (fixture content) $line');
    }
    for (final line in _truncatedCopy) {
      // ignore: avoid_print
      print('TRUNCATED (approved copy) $line');
    }
  });

  test('no APPROVED COPY is truncated on any of these screens', () {
    expect(_truncatedCopy, isEmpty, reason: _truncatedCopy.join('\n'));
  });
}
