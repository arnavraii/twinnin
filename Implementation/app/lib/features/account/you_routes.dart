/// Functional completion (2026-11-25): the routes the You tab opens (M1 AC-02 to AC-10, AC-14, SF-05,
/// sign-out). Each opens an existing approved composition where one exists — the onboarding profile,
/// interests and photos screens, and Discover's preferences screen — rather than a second copy of it
/// (rule 71: reuse the composition, never flatten it into a generic form).
library;

import 'about_you.dart';
import 'edit_story_screen.dart';
import '../discovery/discover_screen.dart';
import '../../domain/secret_spark.dart';
import '../../domain/discovery.dart';
import '../../domain/profile.dart';
import '../../domain/profile_details.dart';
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
import '../onboarding/profile_screen.dart' show ProfileScreen, identityLabel;
import 'account_screens.dart';
import 'dating_preferences_screen.dart';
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
            // CR-075: fewer than this many answers is explained, never silently accepted as complete.
            minimum: profile.requirements?.minAnswers,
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

Future<void> openComfort(BuildContext context, AccountClient account) =>
    Navigator.of(context).push<void>(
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

/// EDIT YOUR STORY (owner's unified profile redesign, 2026-12-05) — the ONE editor, from You and (in step mode) from
/// onboarding. It drives the existing controllers and endpoints only: photos through [ProfileController] (the server
/// swaps, orders and decides visibility), answers through the existing question editor, About-you rows through their
/// existing screens, and the Secret Spark through its own controller. The Preview tab is the real Discover story.
Widget storyEditorFor(
  BuildContext context,
  ProfileController profile, {
  required String name,
  String? bio,
  StoryAbout? about,
  VoidCallback? onEditAbout,
  VoidCallback? onInterests,
  VoidCallback? onPreferences,
  VoidCallback? onComfort,
  VoidCallback? onLookingFor,
  bool? lookingForSet,
  VoidCallback? onBack,
  VoidCallback? onDone,
  VoidCallback? onContinue,
  (int, int)? step,
  int initialTab = 0,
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
      return EditStoryScreen(
        photos: profile.photos,
        notApproved: profile.notApproved,
        answers: board?.answers ?? const [],
        questionText: (code) => questions[code] ?? code,
        busy: profile.busy,
        failure: profile.failure == null || profile.failure == 'stale_edit'
            ? null
            : L10n.of(context).profileFlowFailed,
        replaceFailed: profile.replaceFailed,
        orderFailed: profile.orderFailed,
        onAddPhoto: profile.addPhoto,
        onReplacePhoto: profile.replacePhoto,
        onRemovePhoto: profile.removePhoto,
        onReorderPhotos: profile.reorderPhotos,
        onEditAnswers: () => openPrompts(context, profile),
        about: about,
        onEditAbout: onEditAbout,
        onInterests: onInterests,
        onPreferences: onPreferences,
        onComfort: onComfort,
        onLookingFor: onLookingFor,
        lookingForSet: lookingForSet,
        secret: secret?.status,
        secretBusy: secret?.busy ?? false,
        secretFailed: secret?.failure != null,
        onSecretAdd: secret?.addOrReplace,
        onSecretRemove: secret?.remove,
        onSecretWithdraw: secret?.withdraw,
        preview: (context) => storyPreview(profile, name: name, bio: bio),
        onBack: onBack,
        onDone: onDone,
        onContinue: onContinue,
        // CR-075: the server's minimums and counts; Continue waits for its answer.
        requirements: profile.requirements,
        canContinue: profile.canFinishStory,
        step: step,
        initialTab: initialTab,
      );
    },
  );
}

/// The person's own About-you state for PROFILE DETAILS and the story editor: the server's settings and details,
/// re-read after every save so the screens always show what is stored, never what a picker assumed (CR-079).
class _OwnAbout {
  _OwnAbout._(this.account, this.profile, this.state);

  final AccountClient account;
  final ProfileController profile;
  final ValueNotifier<(OwnProfile?, OwnDetails?)> state;
  final message = ValueNotifier<String?>(null);

  static Future<_OwnAbout> load(
    AccountClient account,
    ProfileController profile,
  ) async {
    final r = await account.settings();
    final d = await account.profileDetails();
    return _OwnAbout._(
      account,
      profile,
      ValueNotifier((
        r is Ok<AccountSettings> ? r.value.profile : null,
        d is Ok<OwnDetails> ? d.value : null,
      )),
    );
  }

  Future<void> reload() async {
    final s2 = await account.settings();
    final d2 = await account.profileDetails();
    state.value = (
      s2 is Ok<AccountSettings> ? s2.value.profile : state.value.$1,
      d2 is Ok<OwnDetails> ? d2.value : state.value.$2,
    );
    await profile
        .refresh(); // "Looking for" may change whether the profile can appear in Discover
  }

  Future<bool> saveDetails(ProfileDetails next) async {
    final ok = await account.saveProfileDetails(next) is Ok;
    if (ok) await reload();
    return ok;
  }

  DetailsView view() => DetailsView(
    own: state.value.$2,
    genderIdentity: state.value.$1?.genderIdentity,
    genderSelfDescribe: state.value.$1?.genderSelfDescribe,
    displayName: state.value.$1?.displayName,
    // The server's fact that a location cell is on file (never the cell).
    hasLocation: profile.readiness?.hasLocation,
    server: profile.readiness?.essentials,
  );

  // Gender identity goes through the existing profile endpoint (M0 10.4's 90-day limit is the server's); its refusal
  // code comes back to the sheet.
  Future<String?> saveGender(String identity, String? selfDescribe) async {
    final own = state.value.$1;
    if (own == null) return 'save_failed';
    await profile.saveAbout(
      displayName: own.displayName,
      genderIdentity: identity,
      bio: own.bio,
      selfDescribe: selfDescribe,
    );
    final refused = profile.failure;
    await reload();
    return refused;
  }

  Future<bool> saveInterestedIn(List<String> categories) async {
    final ok = await account.saveInterestedIn(categories) is Ok;
    if (ok) await reload();
    return ok;
  }

  DetailsSavers get savers => DetailsSavers(
    details: saveDetails,
    gender: saveGender,
    interestedIn: saveInterestedIn,
  );

  void dispose() {
    state.dispose();
    message.dispose();
  }
}

/// DATING PREFERENCES (Profile Experience redesign, 2026-12-10): from the dashboard's filter icon and card. Reads the
/// person's STORED "Interested in", age range, distance and comfort level, and re-reads after every editor returns, so
/// each row always shows what is stored. Each row opens the EXISTING editor with its own save behaviour;
/// [onAgeDistance] is the existing Preferences screen (explicit Save), supplied by the shell that owns discovery.
Future<void> openDatingPreferences(
  BuildContext context,
  AccountClient account,
  ProfileController profile, {
  required Future<void> Function(BuildContext context) onAgeDistance,
}) async {
  final navigator = Navigator.of(context);
  final own = await _OwnAbout.load(account, profile);
  final comfort = ValueNotifier<ComfortLevel?>(null);
  Future<void> readComfort() async {
    final s = await account.settings();
    comfort.value = s is Ok<AccountSettings> ? s.value.comfort : null;
  }

  await readComfort();
  if (!context.mounted) {
    own.dispose();
    comfort.dispose();
    return;
  }
  await navigator
      .push(
        _route(
          (c) => ListenableBuilder(
            listenable: Listenable.merge([own.state, comfort]),
            builder: (context, _) {
              final d = own.state.value.$2;
              return DatingPreferencesScreen(
                interestedIn: d?.interestedIn,
                preferences: d?.preferences,
                comfort: comfort.value,
                onInterestedIn: d == null
                    ? null
                    : () => openInterestedInSheet(
                        c,
                        d.interestedIn,
                        own.saveInterestedIn,
                      ),
                onAgeDistance: () async {
                  await onAgeDistance(c);
                  await own.reload();
                },
                onComfort: () async {
                  await openComfort(c, account);
                  await readComfort();
                },
                onBack: () => _back(c),
              );
            },
          ),
        ),
      )
      .whenComplete(() {
        own.dispose();
        comfort.dispose();
      });
}

/// You → EDIT PROFILE (owner, 2026-12-10): straight to the PROFILE DETAILS panel — gender, "Interested in", "Looking
/// for" and the structured details. Also where the CR-080 essentials gate sends someone ("Complete my profile"),
/// because every essential the person can add is on this panel. The story (photos, answers, words) is [openStory].
Future<void> openProfileDetails(
  BuildContext context,
  AccountClient account,
  ProfileController profile,
) async {
  final navigator = Navigator.of(context);
  final own = await _OwnAbout.load(account, profile);
  await profile.refresh(); // the server's essentials and location fact
  if (!context.mounted) {
    own.dispose();
    return;
  }
  await navigator
      .push(
        _route(
          (c) => ListenableBuilder(
            listenable: Listenable.merge([own.state, own.message, profile]),
            builder: (context, _) => ProfileDetailsScreen(
              view: own.view(),
              save: own.savers,
              message: own.message.value,
              onMessage: (m) => own.message.value = m,
              onBack: () => _back(c),
            ),
          ),
        ),
      )
      .whenComplete(own.dispose);
}

/// You → Edit your story. Loads the person's own story and About-you facts first, so both tabs open complete.
///
/// CR-079: the About You groups read the person's own details from the server, and every picker saves to the server
/// and then READS BACK — the rows always show what is stored, never what the picker assumed.
Future<void> openStory(
  BuildContext context,
  AccountClient account,
  ProfileController profile, {
  VoidCallback? onPreferences,
  VoidCallback? onComfort,
  int initialTab = 0,
}) async {
  final navigator = Navigator.of(context);
  final own = await _OwnAbout.load(account, profile);
  await profile.loadStory();
  await profile.loadInterests();
  await profile
      .refresh(); // the server's current counts toward the minimums (CR-075)
  if (!context.mounted) {
    own.dispose();
    return;
  }
  final state = own.state;

  await navigator
      .push(
        _route(
          (routeContext) => ListenableBuilder(
            listenable: Listenable.merge([profile, state]),
            builder: (context, _) {
              final l10n = L10n.of(context);
              final me = state.value.$1;
              return storyEditorFor(
                routeContext,
                profile,
                name: me?.displayName ?? '',
                bio: me?.bio,
                about: StoryAbout(
                  name: me?.displayName,
                  bio: me?.bio,
                  gender: me?.genderIdentity == null
                      ? null
                      : identityLabel(l10n, me!.genderIdentity!),
                  interestCount: profile.catalogue?.selected.length,
                ),
                onEditAbout: () async {
                  await openEditProfile(routeContext, account, profile);
                  await own.reload();
                },
                onInterests: () => openInterests(routeContext, profile),
                onPreferences: onPreferences,
                onComfort: onComfort,
                lookingForSet: state.value.$2?.details.intentSet,
                // "Looking for" is prompted, never blocking: the prompt opens its sheet right here.
                onLookingFor: () => openDetailSheet(
                  routeContext,
                  spec: specFor('intent'),
                  details: own.view().details,
                  save: own.saveDetails,
                ),
                onBack: () => _back(routeContext),
                onDone: () => _back(routeContext),
                initialTab: initialTab,
              );
            },
          ),
        ),
      )
      .whenComplete(own.dispose);
}

/// The person's OWN story as another eligible person would see it: the real Discover story, nothing can be sparked,
/// and ONLY photos others can actually be shown (approved). Waiting and not-approved photos never appear here as if
/// they were public; the editor says how many are waiting. Built from the person's own data only.
Widget storyPreview(
  ProfileController profile, {
  required String name,
  String? bio,
}) {
  final board = profile.prompts;
  final catalogue = profile.catalogue;
  final questions = {
    for (final q in board?.questions ?? const <PromptQuestion>[])
      q.code: q.text,
  };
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
    // A teaser only ever says that an APPROVED one exists — never an image.
    secretSpark: profile.secret?.status?.state == SecretSparkState.approved,
  );
  return DiscoverScreen(
    candidate: me,
    photos: [
      for (final p in profile.photos)
        if (p.state == MediaState.approved) p.url,
    ],
    preview: true,
    embedded: true,
    onDecide: (_) {},
  );
}
