/// Functional completion (2026-11-25): the routes the You tab opens (M1 AC-02 to AC-10, AC-14, SF-05,
/// sign-out). Each opens an existing approved composition where one exists — the onboarding profile,
/// interests and photos screens, and Discover's preferences screen — rather than a second copy of it
/// (rule 71: reuse the composition, never flatten it into a generic form).
library;

import 'story_editor_screen.dart';
import '../discovery/discover_screen.dart';
import '../../domain/secret_spark.dart';
import '../../domain/discovery.dart';
import '../../domain/profile.dart';
import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../app/account_scope.dart';
import '../../app/support_controller.dart';
import '../../domain/account.dart';
import '../../domain/result.dart';
import '../../domain/support.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/interests_screen.dart';
import 'my_photos_screen.dart';
import 'profile_prompts_screen.dart';
import '../onboarding/profile_controller.dart';
import '../onboarding/profile_screen.dart';
import 'account_screens.dart';
import 'help_screen.dart';

PageRouteBuilder<void> _route(
  Widget Function(BuildContext routeContext) build,
) => PageRouteBuilder<void>(
  pageBuilder: (routeContext, _, _) => build(routeContext),
);

void _back(BuildContext routeContext) => Navigator.of(routeContext).maybePop();

/// A row whose content could not be read opens THIS, never nothing (states audit, 2026-11-26: Edit profile and
/// Interests did nothing at all on a failed read). The sentence and a way to try again; Back leaves.
void _loadFailed(NavigatorState navigator, Future<void> Function() retry) {
  unawaited(
    navigator.push(
      _route(
        (routeContext) => LoadFailedScreen(
          onBack: () => _back(routeContext),
          onRetry: () {
            _back(routeContext);
            unawaited(retry());
          },
        ),
      ),
    ),
  );
}

/// AC-02. Prefilled from the server's copy of the person's own profile; a failed read opens the
/// screen empty only if the server says there is no profile, never because the read failed.
Future<void> openEditProfile(
  BuildContext context,
  AccountClient account,
  ProfileController profile,
) async {
  final navigator = Navigator.of(context);
  final r = await account.settings();
  if (r is! Ok<AccountSettings>) {
    _loadFailed(navigator, () async {
      if (context.mounted) await openEditProfile(context, account, profile);
    });
    return;
  }
  final p = r.value.profile;
  unawaited(
    navigator.push(
      _route(
        (routeContext) => ListenableBuilder(
          listenable: profile,
          builder: (context, _) => ProfileScreen(
            busy: profile.busy,
            failure: profile.failure == null
                ? null
                : L10n.of(context).profileFlowFailed,
            initialName: p?.displayName,
            initialBio: p?.bio,
            initialIdentity: p?.genderIdentity,
            onBack: () => _back(routeContext),
            // README §4.7: You → Edit Profile → Edit Story.
            onEditStory: () => openStory(routeContext, account, profile),
            onSave:
                ({
                  required displayName,
                  required genderIdentity,
                  bio,
                  selfDescribe,
                }) async {
                  await profile.saveAbout(
                    displayName: displayName,
                    genderIdentity: genderIdentity,
                    bio: bio,
                    selfDescribe: selfDescribe,
                  );
                  if (profile.failure == null && routeContext.mounted) {
                    _back(routeContext);
                  }
                },
          ),
        ),
      ),
    ),
  );
}

/// AC-02, interests. The catalogue carries the person's current selection.
Future<void> openInterests(
  BuildContext context,
  ProfileController profile,
) async {
  final navigator = Navigator.of(context);
  await profile.loadInterests();
  final catalogue = profile.catalogue;
  if (catalogue == null) {
    _loadFailed(navigator, () async {
      if (context.mounted) await openInterests(context, profile);
    });
    return;
  }
  unawaited(
    navigator.push(
      _route(
        (routeContext) => ListenableBuilder(
          listenable: profile,
          builder: (context, _) => InterestsScreen(
            catalogue: profile.catalogue ?? catalogue,
            busy: profile.busy,
            failure: profile.failure == null
                ? null
                : L10n.of(context).profileFlowFailed,
            onBack: () => _back(routeContext),
            onSave: (tags) async {
              await profile.saveInterests(tags);
              if (profile.failure == null && routeContext.mounted) {
                _back(routeContext);
              }
            },
          ),
        ),
      ),
    ),
  );
}

/// Profile prompts (owner, 2026-12-04; 0126): up to three questions, answered in the person's own words.
Future<void> openPrompts(
  BuildContext context,
  ProfileController profile,
) async {
  final navigator = Navigator.of(context);
  await profile.loadPrompts();
  final board = profile.prompts;
  if (board == null) {
    _loadFailed(navigator, () async {
      if (context.mounted) await openPrompts(context, profile);
    });
    return;
  }
  unawaited(
    navigator.push(
      _route(
        (routeContext) => ListenableBuilder(
          listenable: profile,
          builder: (context, _) => ProfilePromptsScreen(
            board: board,
            busy: profile.busy,
            onSave: profile.savePrompts,
            stale: profile.failure == 'stale_edit',
            onBack: () => _back(routeContext),
          ),
        ),
      ),
    ),
  );
}

/// AC-03. The same photo surface as onboarding. Removing below the minimum makes the profile not
/// ready, and the router then returns the person to the profile flow to repair it: the server
/// decides readiness, not this screen.
Future<void> openPhotos(BuildContext context, ProfileController profile) async {
  final navigator = Navigator.of(context);
  await profile.loadPhotos();
  unawaited(
    navigator.push(
      _route(
        (routeContext) => ListenableBuilder(
          listenable: profile,
          // Owner, 2026-12-04: the redesigned My Photos (grid, main photo, reorder). Onboarding keeps PhotosScreen.
          builder: (context, _) => MyPhotosScreen(
            photos: profile.photos,
            notApproved: profile.notApproved,
            busy: profile.busy,
            failure: profile.failure == null
                ? null
                : L10n.of(context).profileFlowFailed,
            onAdd: profile.addPhoto,
            heldPhoto: profile.heldPhoto?.bytes,
            onChooseAnother: profile.chooseAnotherPhoto,
            onUseHeld: profile.useHeldPhoto,
            onRemove: profile.removePhoto,
            onReplace: profile.replacePhoto,
            onReorder: profile.reorderPhotos,
            replaceFailed: profile.replaceFailed,
            orderFailed: profile.orderFailed,
            onBack: () => _back(routeContext),
          ),
        ),
      ),
    ),
  );
}

void openComfort(BuildContext context, AccountClient account) =>
    Navigator.of(context).push(
      _route(
        (routeContext) =>
            ComfortScreen(client: account, onBack: () => _back(routeContext)),
      ),
    );

void openLanguage(
  BuildContext context,
  AccountClient account,
  LocaleChoice choice,
) => Navigator.of(context).push(
  _route(
    (routeContext) => ValueListenableBuilder(
      valueListenable: choice,
      builder: (_, _, _) => LanguageScreen(
        client: account,
        choice: choice,
        onBack: () => _back(routeContext),
      ),
    ),
  ),
);

void openRegion(
  BuildContext context,
  AccountClient account, {
  SupportClient? support,
}) => Navigator.of(context).push(
  _route(
    (routeContext) => RegionScreen(
      client: account,
      onBack: () => _back(routeContext),
      onHelp: support == null
          ? null
          : () => openHelpRequest(
              routeContext,
              support,
              SupportCategory.accountAccess,
              null,
            ),
    ),
  ),
);

void openBlocked(BuildContext context, AccountClient account) =>
    Navigator.of(context).push(
      _route(
        (routeContext) => BlockedAccountsScreen(
          client: account,
          onBack: () => _back(routeContext),
        ),
      ),
    );

/// AC-08 / AC-14: a data-rights REQUEST through Help (a `data_rights` case), preselected and with
/// an editable first line in the person's language. The person reads it and sends it; nothing is
/// sent on their behalf.
void openPrivacy(BuildContext context, SupportClient support) =>
    Navigator.of(context).push(
      _route(
        (routeContext) => PrivacyDataScreen(
          onBack: () => _back(routeContext),
          onRequest: (request) {
            final l10n = L10n.of(routeContext);
            openHelpRequest(
              routeContext,
              support,
              SupportCategory.dataRights,
              switch (request) {
                DataRequest.export => l10n.privacyExportDraft,
                DataRequest.deletion => l10n.privacyDeleteDraft,
              },
            );
          },
        ),
      ),
    );

/// A new Help request, opened directly at the compose step.
void openHelpRequest(
  BuildContext context,
  SupportClient support,
  SupportCategory category,
  String? draft,
) {
  final c = SupportController(client: support);
  Navigator.of(context).push(
    _route(
      (routeContext) => HelpComposeScreen(
        controller: c,
        initialCategory: category,
        initialBody: draft,
        onBack: () => _back(routeContext),
        onSent: () => _back(routeContext),
      ),
    ),
  );
}

/// BUILD YOUR STORY / EDIT STORY (README §4) — You → Edit Profile → Edit Story, and the onboarding step's own screen.
/// Photos and answers open their own editors (which save server-side); the preview shows the story as others will see
/// it once approved; the Secret Spark is managed here, separately from the public photos.
Widget storyEditorFor(
  BuildContext context,
  ProfileController profile, {
  required String name,
  String? bio,
  VoidCallback? onBack,
  VoidCallback? onContinue,
  (int, int)? step,
}) {
  final secret = profile.secret;
  return ListenableBuilder(
    listenable: Listenable.merge([profile, ?secret]),
    builder: (context, _) {
      final board = profile.prompts;
      final questions = {
        for (final q in board?.questions ?? const <PromptQuestion>[])
          q.code: q.text,
      };
      return StoryEditorScreen(
        photos: profile.photos,
        answers: board?.answers ?? const [],
        questionText: (code) => questions[code] ?? code,
        onEditPhotos: () => openPhotos(context, profile),
        onEditAnswers: () => openPrompts(context, profile),
        onPreview: () =>
            openStoryPreview(context, profile, name: name, bio: bio),
        secret: secret?.status,
        secretHeld: secret?.held?.bytes,
        secretBusy: secret?.busy ?? false,
        secretFailed: secret?.failure != null,
        onSecretAdd: secret?.addOrReplace,
        onSecretRemove: secret?.remove,
        onSecretUseHeld: secret?.useHeld,
        onSecretChooseAnother: secret?.chooseAnother,
        onSecretWithdraw: secret?.withdraw,
        onBack: onBack,
        onContinue: onContinue,
        step: step,
      );
    },
  );
}

/// You → Edit Story.
Future<void> openStory(
  BuildContext context,
  AccountClient account,
  ProfileController profile,
) async {
  final navigator = Navigator.of(context);
  final r = await account.settings();
  await profile.loadStory();
  if (!context.mounted) return;
  final own = r is Ok<AccountSettings> ? r.value.profile : null;
  unawaited(
    navigator.push(
      _route(
        (routeContext) => storyEditorFor(
          routeContext,
          profile,
          name: own?.displayName ?? '',
          bio: own?.bio,
          onBack: () => _back(routeContext),
        ),
      ),
    ),
  );
}

/// The person's OWN story as others will see it once approved: the same Discover story, nothing can be sparked, and
/// photos still waiting are marked "only you can see this". Built from their own data only.
Future<void> openStoryPreview(
  BuildContext context,
  ProfileController profile, {
  required String name,
  String? bio,
}) async {
  final navigator = Navigator.of(context);
  await profile.loadPhotos();
  await profile.loadInterests();
  await profile.loadPrompts();
  final board = profile.prompts;
  final catalogue = profile.catalogue;
  final questions = {
    for (final q in board?.questions ?? const <PromptQuestion>[])
      q.code: q.text,
  };
  final photos = profile.photos;
  final me = Candidate(
    id: 'preview',
    displayName: name,
    // The age is the SERVER's to compute and is not held here; the preview shows the name alone.
    age: 0,
    bio: bio,
    effectiveCeiling: IntensityLevel.icebreaker,
    interests: [
      for (final t in catalogue?.tags ?? const <InterestTag>[])
        if (catalogue!.selected.contains(t.code))
          CandidateInterest(
            code: t.code,
            label: t.label,
            labelLocale: t.labelLocale,
          ),
    ],
    prompts: [
      for (final a in board?.answers ?? const <PromptAnswer>[])
        CandidatePrompt(
          question: questions[a.question] ?? a.question,
          answer: a.answer,
        ),
    ],
    secretSpark: profile.secret?.status?.state == SecretSparkState.approved,
  );
  unawaited(
    navigator.push(
      _route(
        (routeContext) => DiscoverScreen(
          candidate: me,
          photos: [for (final p in photos) p.url],
          pendingPhotos: {
            for (var i = 0; i < photos.length; i++)
              if (photos[i].state != MediaState.approved) i,
          },
          preview: true,
          onDecide: (_) {},
          onBack: () => _back(routeContext),
        ),
      ),
    ),
  );
}
