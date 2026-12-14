/// The profile-building flow: about → interests → photos → location.
///
/// **Routed from the server's readiness, not from a step counter.** Somebody who
/// closes the app halfway through and returns lands where they actually are. The
/// one local override is leaving the photo step while a review is outstanding —
/// the wait is ours, not theirs.
library;

import 'package:flutter/widgets.dart';

import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../l10n/app_localizations.dart';
import '../../app/account_scope.dart';
import '../../domain/account.dart';
import '../../domain/profile_details.dart';
import '../../domain/result.dart';
import '../account/about_you.dart' show openDetailSheet;
import '../account/you_routes.dart' show storyEditorFor;
import 'interests_screen.dart';
import 'location_screen.dart';
import 'scenes_screen.dart';
import 'profile_controller.dart';
import 'profile_screen.dart';

class ProfileFlow extends StatefulWidget {
  const ProfileFlow({
    required this.controller,
    required this.onDone,
    super.key,
  });

  final ProfileController controller;

  /// Called once the profile is enough to be shown to somebody. The ROOT
  /// decides what happens next; this flow does not navigate anywhere itself.
  final VoidCallback onDone;

  @override
  State<ProfileFlow> createState() => _ProfileFlowState();
}

class _ProfileFlowState extends State<ProfileFlow> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await widget.controller.refresh();
      if (!mounted) return;
      if (widget.controller.step == ProfileStep.interests) {
        await widget.controller.loadInterests();
      } else if (widget.controller.step == ProfileStep.photos) {
        await widget.controller.loadPhotos();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final l10n = L10n.of(context);

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => PopScope(
        // The system Back (gesture or button) does what the on-screen Back does: the previous step, never out of
        // the app mid-profile. On the first step it is left to the system.
        // Never popped mid-profile, even while a step is saving (Back then simply waits).
        canPop: ProfileController.sequence.indexOf(c.step) <= 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) c.back();
        },
        child: _step(context, c, l10n),
      ),
    );
  }

  Widget _step(BuildContext context, ProfileController c, L10n l10n) {
    final VoidCallback? back = c.canGoBack ? c.back : null;
    switch (c.step) {
      case ProfileStep.done:
        WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone());
        return _Waiting(message: l10n.profileFlowReady);

      case ProfileStep.loading:
        return _Waiting(message: l10n.profileFlowLoading);

      case ProfileStep.about:
        final about = c.about;
        return ProfileScreen(
          busy: c.busy,
          onSave: c.saveAbout,
          step: c.position,
          initialName: about?.name,
          initialIdentity: about?.identity,
          initialBio: about?.bio,
          initialSelfDescribe: about?.selfDescribe,
        );

      case ProfileStep.interests:
        final catalogue = c.catalogue;
        if (catalogue == null) {
          return _Waiting(message: l10n.profileFlowLoading);
        }
        return InterestsScreen(
          catalogue: catalogue,
          busy: c.busy,
          onSave: c.saveInterests,
          step: c.position,
          onBack: back,
        );

      case ProfileStep.story:
        // BUILD YOUR STORY (README §4). CR-075: Continue waits for six photos and three answers (the server's count).
        return _StoryStep(controller: c, onBack: back);

      case ProfileStep.location:
        return LocationScreen(
          busy: c.busy,
          outcome: c.locationOutcome,
          onShare: c.shareLocation,
          onSkip: c.skipLocation,
          step: c.position,
          onBack: back,
        );

      case ProfileStep.photos:
        // CHEMISTRY THEATRE (2026-12-05): "Build your story." once, before any photo exists; then Your Scenes.
        if (!c.overviewSeen && c.photos.isEmpty) {
          return StoryOverviewScreen(
            onStart: c.startBuilding,
            requirements: c.requirements,
            step: c.position,
            onBack: back,
          );
        }
        return ScenesScreen(
          photos: c.photos,
          notApproved: c.notApproved,
          busy: c.busy,
          failure: c.failure == null ? null : l10n.profileFlowFailed,
          replaceFailed: c.replaceFailed,
          orderFailed: c.orderFailed,
          onAdd: c.addPhoto,
          onRemove: c.removePhoto,
          onReplace: c.replacePhoto,
          onReorder: c.reorderPhotos,
          onContinue: c.finishPhotos,
          requirements: c.requirements,
          step: c.position,
          onBack: back,
        );
    }
  }
}

/// A quiet wait. No progress indicator: the duration is not known and a bar
/// that invents one is a lie (rule 29 is about a counterparty, and the same
/// honesty applies here).
class _Waiting extends StatelessWidget {
  const _Waiting({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => TwinninScreen(
    surfaceClass: SurfaceClass.workshop,
    child: Center(child: TwinninText.body(message)),
  );
}

/// BUILD YOUR STORY in onboarding — the Edit Your Story editor, plus the "Looking for" prompt (owner, 2026-12-10: new
/// profiles are ASKED for it during setup). Prompted, NEVER blocking: Continue waits only for the CR-075 minimums, and
/// nothing is defaulted. The prompt appears only once the server's details are read.
class _StoryStep extends StatefulWidget {
  const _StoryStep({required this.controller, required this.onBack});

  final ProfileController controller;
  final VoidCallback? onBack;

  @override
  State<_StoryStep> createState() => _StoryStepState();
}

class _StoryStepState extends State<_StoryStep> {
  OwnDetails? _own;
  AccountClient? _account;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final account = AccountScope.maybeOf(context)?.client;
    if (account != null && account != _account) {
      _account = account;
      _load();
    }
  }

  Future<void> _load() async {
    final r = await _account?.profileDetails();
    if (mounted && r is Ok<OwnDetails>) setState(() => _own = r.value);
  }

  Future<bool> _save(ProfileDetails next) async {
    final ok = await _account?.saveProfileDetails(next) is Ok;
    if (ok) await _load();
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final own = _own;
    return storyEditorFor(
      context,
      c,
      name: c.about?.name ?? '',
      bio: c.about?.bio,
      onBack: widget.onBack,
      onContinue: c.finishStory,
      step: c.position,
      onLookingFor: own == null
          ? null
          : () => openDetailSheet(
              context,
              spec: specFor('intent'),
              details: own.details,
              save: _save,
            ),
      lookingForSet: own?.details.intentSet,
    );
  }
}
