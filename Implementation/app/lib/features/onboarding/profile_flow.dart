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
        return storyEditorFor(
          context,
          c,
          name: c.about?.name ?? '',
          bio: c.about?.bio,
          onBack: back,
          onContinue: c.finishStory,
          step: c.position,
        );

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
