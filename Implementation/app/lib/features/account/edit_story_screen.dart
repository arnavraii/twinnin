/// EDIT YOUR STORY — the unified profile editor (owner's "Unified Profile Experience Redesign", 2026-12-05).
///
/// One place, reached from You (and, in step mode, from onboarding), with two tabs:
///   * EDIT — public photos (the shared [PhotoGridEditor]: add, replace, remove, reorder, main photo), the person's
///     answers (black cards; the existing question editor owns select / write / edit / replace / reorder / remove),
///     About you (only the fields the server actually stores, each saying whether it is shown or private) and the
///     separate, optional SECRET SPARK;
///   * PREVIEW — the real Discover story (the same widget), built from photos others can actually be shown.
///
/// CR-075 (product owner, 2026-12-05): six public photos and three answers are REQUIRED. The minimums and the counts
/// are the SERVER's ([ProfileRequirements]); this screen shows "Photos: X/6" and "Questions: X/3" and, in onboarding,
/// holds Continue until the server says they are met. Nothing here decides anything: every save goes through the
/// existing server endpoints, and the server decides what anybody else sees and who appears in Discover.
library;

import 'package:flutter/material.dart' show Icons, Material, MaterialType;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/brand_step.dart';
import '../../design/surface.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/profile.dart';
import '../../domain/secret_spark.dart';
import '../../l10n/app_localizations.dart';
import 'my_photos_screen.dart';

/// The About-you facts the editor shows. Every field is one the server stores; a null value reads "Not set".
class StoryAbout {
  const StoryAbout({
    this.name,
    this.bio,
    this.gender,
    this.interestCount,
  });

  final String? name;
  final String? bio;

  /// Already in the person's words or a localized label.
  final String? gender;
  final int? interestCount;
}

class EditStoryScreen extends StatefulWidget {
  const EditStoryScreen({
    required this.photos,
    required this.answers,
    required this.questionText,
    required this.onAddPhoto,
    required this.onReplacePhoto,
    required this.onRemovePhoto,
    required this.onReorderPhotos,
    required this.onEditAnswers,
    this.notApproved = const [],
    this.busy = false,
    this.failure,
    this.replaceFailed = false,
    this.orderFailed = false,
    this.about,
    this.onEditAbout,
    this.onInterests,
    this.onPreferences,
    this.onComfort,
    this.onLookingFor,
    this.lookingForSet,
    this.secret,
    this.secretBusy = false,
    this.secretFailed = false,
    this.onSecretAdd,
    this.onSecretRemove,
    this.onSecretWithdraw,
    this.preview,
    this.onBack,
    this.onDone,
    this.onContinue,
    this.step,
    this.initialTab = 0,
    this.requirements,
    this.canContinue = false,
    super.key,
  });

  final List<ProfilePhoto> photos;
  final List<NotApprovedPhoto> notApproved;
  final List<PromptAnswer> answers;
  final String Function(String code) questionText;

  final VoidCallback onAddPhoto;
  final void Function(String mediaId) onReplacePhoto;
  final void Function(String mediaId) onRemovePhoto;
  final void Function(List<String> order) onReorderPhotos;
  final VoidCallback onEditAnswers;

  final bool busy;
  final String? failure;
  final bool replaceFailed;
  final bool orderFailed;

  /// About you. Null (with no callbacks) in onboarding, where those steps have their own screens.
  final StoryAbout? about;
  final VoidCallback? onEditAbout;
  final VoidCallback? onInterests;
  final VoidCallback? onPreferences;
  final VoidCallback? onComfort;

  /// Opens the "Looking for" sheet straight from the prompt (prompted, never blocking).
  final VoidCallback? onLookingFor;

  /// Whether the SERVER holds a "Looking for" value. Null until read — the prompt then stays away rather than guess.
  /// Here and in onboarding's Build Your Story step alike, so a new profile is asked for it during setup.
  final bool? lookingForSet;

  /// Secret Spark; null where there is no server (the section is then absent).
  final SecretSparkStatus? secret;
  final bool secretBusy;
  final bool secretFailed;
  final VoidCallback? onSecretAdd;
  final VoidCallback? onSecretRemove;
  final void Function(String connectionId)? onSecretWithdraw;

  /// The Preview tab's content: the real Discover story. Null hides the tab.
  final WidgetBuilder? preview;

  final VoidCallback? onBack;

  /// Leaves the editor. Every change is already saved by the time it is shown, so Done is the same as Back.
  final VoidCallback? onDone;

  /// ONBOARDING: moves on (the step is optional) and shows the step bar.
  final VoidCallback? onContinue;
  final (int, int)? step;

  /// 0 = Edit, 1 = Preview.
  final int initialTab;

  /// CR-075: the server's minimums and this person's counts. Null until read — then nothing counts as met.
  final ProfileRequirements? requirements;

  /// ONBOARDING: whether the server says the minimums are met, so Continue may move on.
  final bool canContinue;

  @override
  State<EditStoryScreen> createState() => _EditStoryScreenState();
}

class _EditStoryScreenState extends State<EditStoryScreen> {
  late int _tab = widget.preview == null ? 0 : widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final w = widget;
    final waiting = w.photos
        .where((p) => p.state != MediaState.approved)
        .length;

    return SurfaceScope(
      surface: Surface.resolve(
        surfaceClass: SurfaceClass.workshop,
        systemBrightness: Brightness.dark,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: BrandFrame(
          // CHEMISTRY THEATRE: one place to shape how people discover you — the gold trail.
          scene: TheatreScene.filmstrip,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // HEADER: Back · title · Done. Nothing reaches the screen edge.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s2,
                  Space.s2,
                  Layout.gutter,
                  0,
                ),
                child: Row(
                  children: [
                    if (w.onBack != null) ...[
                      BrandBack(onBack: w.onBack!),
                      const SizedBox(width: Space.s2),
                    ] else
                      const SizedBox(width: Layout.gutter - Space.s2),
                    Expanded(
                      child: BrandTwoToneTitle(
                        l10n.editStoryTitle,
                        goldWords: 1,
                        align: TextAlign.start,
                      ),
                    ),
                    if (w.onDone != null)
                      Semantics(
                        button: true,
                        child: BrandTap(
                          radius: BorderRadius.circular(24),
                          onTap: w.onDone,
                          child: Container(
                            constraints: const BoxConstraints(
                              minHeight: 48,
                              minWidth: 48,
                            ),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.s2,
                            ),
                            child: BrandText(
                              l10n.editStoryDone,
                              TypeScale.label.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              BrandGold.light,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Layout.gutter,
                  Space.s2,
                  Layout.gutter,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (w.step != null) ...[
                      BrandStepProgress(step: w.step!.$1, total: w.step!.$2),
                      const SizedBox(height: Space.s3),
                    ],
                    _Requirements(
                      requirements: w.requirements,
                      onboarding: w.onContinue != null,
                    ),
                    // "Looking for" is PROMPTED, never blocking: one compact gold callout while it is unset, gone
                    // once it is set. Only once the server's details are read — never a guess.
                    if (w.onLookingFor != null && w.lookingForSet == false) ...[
                      const SizedBox(height: Space.s3),
                      _LookingForPrompt(onTap: w.onLookingFor!),
                    ],
                    if (w.preview != null) ...[
                      const SizedBox(height: Space.s4),
                      _Tabs(
                        selected: _tab,
                        labels: [
                          l10n.editStoryTabEdit,
                          l10n.editStoryTabPreview,
                        ],
                        onSelect: (i) => setState(() => _tab = i),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: Space.s2),
              Expanded(
                child: _tab == 1 && w.preview != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (waiting > 0)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                Layout.gutter,
                                Space.s2,
                                Layout.gutter,
                                Space.s2,
                              ),
                              child: BrandText(
                                l10n.editStoryPreviewWaiting(waiting),
                                TypeScale.caption,
                                BrandGold.textSecondary,
                              ),
                            ),
                          Expanded(
                            child: MediaQuery.removePadding(
                              context: context,
                              removeTop: true,
                              child: w.preview!(context),
                            ),
                          ),
                        ],
                      )
                    : _EditTab(screen: w),
              ),
              if (w.onContinue != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Layout.gutter,
                    Space.s2,
                    Layout.gutter,
                    Space.s4,
                  ),
                  child: BrandButton(
                    label: l10n.storyContinue,
                    trailing: const Icon(
                      Icons.arrow_forward,
                      size: 24,
                      color: BrandGold.onGold,
                    ),
                    // CR-075: held until the SERVER says six photos and three answers are in.
                    onPressed: w.canContinue && !w.busy ? w.onContinue : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// CR-075: "Photos: X/6" and "Questions: X/3" — the SERVER's counts against the SERVER's minimums — and one line
/// saying where the person stands. Never red, never a percentage. Without the server's answer it says it is checking
/// and counts nothing as met.
class _Requirements extends StatelessWidget {
  const _Requirements({required this.requirements, required this.onboarding});

  final ProfileRequirements? requirements;

  /// In onboarding the line says what finishing needs; afterwards, what Discover needs.
  final bool onboarding;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final r = requirements;
    if (r == null) {
      return BrandText(
        l10n.requirementsChecking,
        TypeScale.caption,
        BrandGold.textSecondary,
      );
    }
    final status = r.onlyIntentMissing
        ? l10n.requirementsIntent
        : r.discoverReady
        ? l10n.requirementsComplete
        : r.onboardingMet
        ? l10n.requirementsWaiting(r.minPhotos)
        : onboarding
        ? l10n.requirementsNeeded(r.minPhotos, r.minAnswers)
        : l10n.requirementsHidden(r.minPhotos, r.minAnswers);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Count(
          label: l10n.requirementsPhotos(r.photosCounted, r.minPhotos),
          done: r.photosCounted,
          total: r.minPhotos,
        ),
        const SizedBox(height: Space.s2),
        _Count(
          label: l10n.requirementsQuestions(r.answers, r.minAnswers),
          done: r.answers,
          total: r.minAnswers,
        ),
        const SizedBox(height: Space.s2),
        Semantics(
          liveRegion: true,
          child: BrandText(status, TypeScale.caption, BrandGold.textSecondary),
        ),
      ],
    );
  }
}

/// One count: a thin gold bar and its label ("Photos: 4/6").
class _Count extends StatelessWidget {
  const _Count({required this.label, required this.done, required this.total});

  final String label;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    excludeSemantics: true,
    child: Row(
      children: [
        SizedBox(
          width: 112,
          child: BrandText(label, TypeScale.label, BrandGold.textPrimary),
        ),
        const SizedBox(width: Space.s3),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              height: 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: BrandGold.cardEdge),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: total <= 0 ? 0 : (done / total).clamp(0, 1),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(gradient: BrandGold.sheen),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Edit | Preview: two labels, the selected one gold with a gold rule beneath it.
class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.selected,
    required this.labels,
    required this.onSelect,
  });

  final int selected;
  final List<String> labels;
  final void Function(int) onSelect;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < labels.length; i++)
        Expanded(
          child: Semantics(
            button: true,
            selected: i == selected,
            child: BrandTap(
              radius: BorderRadius.circular(8),
              onTap: () => onSelect(i),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: i == selected
                          ? BrandGold.light
                          : BrandGold.cardEdge,
                      width: i == selected ? 2 : 1,
                    ),
                  ),
                ),
                child: BrandText(
                  labels[i],
                  TypeScale.label.copyWith(fontWeight: FontWeight.w600),
                  i == selected ? BrandGold.light : BrandGold.textSecondary,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _EditTab extends StatelessWidget {
  const _EditTab({required this.screen});

  final EditStoryScreen screen;

  /// ABOUT YOU on the editor: the story's own words (name, about me, interests). The structured fields (gender,
  /// "Interested in", "Looking for" and the rest) live on PROFILE DETAILS, reached from You → Edit profile — never here
  /// (owner, 2026-12-10).
  List<Widget> _aboutYou(
    BuildContext context,
    EditStoryScreen w,
    StoryAbout about,
  ) {
    final l10n = L10n.of(context);
    return [
      _AboutRow(
        label: l10n.editStoryRowName,
        value: about.name ?? l10n.editStoryNotSet,
        visibility: l10n.editStoryShown,
        onTap: w.onEditAbout,
      ),
      _AboutRow(
        label: l10n.editStoryRowBio,
        value: (about.bio ?? '').trim().isEmpty
            ? l10n.editStoryNotSet
            : about.bio,
        visibility: l10n.editStoryShown,
        onTap: w.onEditAbout,
      ),
      if (w.onInterests != null)
        _AboutRow(
          label: l10n.editStoryRowInterests,
          value: about.interestCount == null
              ? null
              : l10n.editStoryInterestsCount(about.interestCount!),
          visibility: l10n.editStoryShown,
          onTap: w.onInterests,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final w = screen;
    final about = w.about;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        Layout.gutter,
        Space.s4,
        Layout.gutter,
        Space.s8,
      ),
      children: [
        // ---------------------------------------------------------------- photos
        _Heading(l10n.editStoryPhotosTitle),
        const SizedBox(height: Space.s1),
        BrandText(
          l10n.editStoryPhotosHint,
          TypeScale.caption,
          BrandGold.textSecondary,
        ),
        const SizedBox(height: Space.s3),
        PhotoGridEditor(
          photos: w.photos,
          notApproved: w.notApproved,
          busy: w.busy,
          failure: w.failure,
          replaceFailed: w.replaceFailed,
          orderFailed: w.orderFailed,
          onAdd: w.onAddPhoto,
          onRemove: w.onRemovePhoto,
          onReplace: w.onReplacePhoto,
          onReorder: w.onReorderPhotos,
          minPhotos: w.requirements?.minPhotos,
        ),

        // ---------------------------------------------------------------- questions
        const SizedBox(height: Space.s8),
        _Heading(l10n.editStoryQuestionsTitle),
        const SizedBox(height: Space.s1),
        BrandText(
          l10n.editStoryQuestionsHint,
          TypeScale.caption,
          BrandGold.textSecondary,
        ),
        const SizedBox(height: Space.s3),
        for (final a in w.answers)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s3),
            child: _AnswerCard(
              question: w.questionText(a.question),
              answer: a.answer,
              onTap: w.busy ? null : w.onEditAnswers,
            ),
          ),
        BrandButton(
          label: w.answers.isEmpty
              ? l10n.editStoryAddAnswer
              : l10n.editStoryEditAnswers,
          kind: BrandButtonKind.outline,
          leading: Icon(
            w.answers.isEmpty ? Icons.add : Icons.edit_outlined,
            size: 20,
            color: BrandGold.light,
          ),
          onPressed: w.busy ? null : w.onEditAnswers,
        ),

        // ---------------------------------------------------------------- ABOUT YOU (CR-079): words + Profile Details
        if (about != null) ...[
          const SizedBox(height: Space.s8),
          _Heading(l10n.editStoryAboutTitle),
          const SizedBox(height: Space.s2),
          ..._aboutYou(context, w, about),
          // ---------------------------------------------------------------- what you're looking for
          if (w.onPreferences != null || w.onComfort != null) ...[
            const SizedBox(height: Space.s4),
            _Chapter(
              title: l10n.editStoryLookingTitle,
              summary: l10n.editStoryLookingSummary,
              children: [
                if (w.onPreferences != null)
                  _AboutRow(
                    label: l10n.editStoryRowPreferences,
                    value: null,
                    visibility: l10n.editStoryPrivate,
                    onTap: w.onPreferences,
                  ),
                if (w.onComfort != null)
                  _AboutRow(
                    label: l10n.editStoryRowComfort,
                    value: null,
                    visibility: l10n.editStoryPrivate,
                    onTap: w.onComfort,
                  ),
                if (w.onPreferences != null)
                  _AboutRow(
                    label: l10n.editStoryRowDistance,
                    value: null,
                    visibility: l10n.editStoryDistanceVisibility,
                    onTap: w.onPreferences,
                  ),
              ],
            ),
          ],
        ],

        // ---------------------------------------------------------------- Secret Spark (separate, optional)
        if (w.secret != null) ...[
          const SizedBox(height: Space.s8),
          _SecretSection(
            status: w.secret!,
            busy: w.secretBusy,
            failed: w.secretFailed,
            onAdd: w.onSecretAdd,
            onRemove: w.onSecretRemove,
            onWithdraw: w.onSecretWithdraw,
          ),
        ],

        // ---------------------------------------------------------------- story order (how the story unfolds)
        const SizedBox(height: Space.s8),
        _Chapter(
          title: l10n.editStoryOrderTitle,
          summary: l10n.editStoryOrderSummary,
          children: [
            const SizedBox(height: Space.s2),
            BrandText(
              l10n.editStoryOrderBody,
              TypeScale.body,
              BrandGold.textSecondary,
            ),
          ],
        ),
      ],
    );
  }
}

/// CHEMISTRY THEATRE: an expandable editorial chapter — its title, a concise summary, and its rows when open. Not a
/// card: a hairline, the serif title and a quiet chevron.
class _Chapter extends StatefulWidget {
  const _Chapter({
    required this.title,
    required this.summary,
    required this.children,
  });

  final String title;
  final String summary;
  final List<Widget> children;

  @override
  State<_Chapter> createState() => _ChapterState();
}

class _ChapterState extends State<_Chapter> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        button: true,
        expanded: _open,
        child: BrandTap(
          radius: BorderRadius.circular(12),
          onTap: () => setState(() => _open = !_open),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: BrandGold.cardEdge)),
            ),
            padding: const EdgeInsets.symmetric(vertical: Space.s2),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Heading(widget.title),
                      const SizedBox(height: Space.s1),
                      BrandText(
                        widget.summary,
                        TypeScale.caption,
                        BrandGold.textSecondary,
                      ),
                    ],
                  ),
                ),
                Icon(
                  _open ? Icons.expand_less : Icons.expand_more,
                  color: BrandGold.mid,
                ),
              ],
            ),
          ),
        ),
      ),
      if (_open) ...widget.children,
    ],
  );
}

/// One editable fact: its name, its value, whether it is shown or private, and a chevron where it can be edited.
/// Ruled, never boxed (rule 22: grouping is proximity and a hairline where a real edge exists).
class _AboutRow extends StatelessWidget {
  const _AboutRow({
    required this.label,
    required this.value,
    required this.visibility,
    this.onTap,
  });

  final String label;
  final String? value;

  /// Whether it is shown or private — null where that does not apply (a value not set yet).
  final String? visibility;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(vertical: Space.s3),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: BrandGold.cardEdge)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrandText(label, TypeScale.bodyL, BrandGold.textPrimary),
                if (value != null) ...[
                  const SizedBox(height: 2),
                  BrandText(
                    value!,
                    TypeScale.body,
                    BrandGold.textSecondary,
                    maxLines: 2,
                  ),
                ],
                if (visibility != null) ...[
                  const SizedBox(height: 2),
                  BrandText(visibility!, TypeScale.caption, BrandGold.mid),
                ],
              ],
            ),
          ),
          if (onTap != null)
            const ExcludeSemantics(
              child: Icon(
                Icons.chevron_right,
                size: 22,
                color: BrandGold.light,
              ),
            ),
        ],
      ),
    );
    if (onTap == null) return Semantics(container: true, child: row);
    return Semantics(
      button: true,
      container: true,
      child: BrandTap(radius: BorderRadius.zero, onTap: onTap, child: row),
    );
  }
}

/// One answer: the question in gold, the person's own words beneath — a black card with a restrained gold edge.
class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.question,
    required this.answer,
    required this.onTap,
  });

  final String question;
  final String answer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    container: true,
    child: BrandTap(
      radius: BorderRadius.circular(Radii.object),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(Space.s4),
        decoration: BoxDecoration(
          color: BrandGold.black,
          borderRadius: BorderRadius.circular(Radii.object),
          border: Border.all(color: BrandGold.cardEdge),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ExcludeSemantics(
              child: Icon(
                Icons.format_quote_rounded,
                size: 22,
                color: BrandGold.mid,
              ),
            ),
            const SizedBox(width: Space.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BrandText(
                    question,
                    TypeScale.caption.copyWith(fontWeight: FontWeight.w600),
                    BrandGold.light,
                  ),
                  const SizedBox(height: Space.s1),
                  BrandText(answer, TypeScale.bodyL, BrandGold.textPrimary),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: BrandText(
      text.toUpperCase(),
      TypeScale.label.copyWith(letterSpacing: 1.4, fontWeight: FontWeight.w600),
      BrandGold.light,
    ),
  );
}

/// SECRET SPARK — visibly separate from the public story: its own frame, a lock, the rules, the state, the image (the
/// owner's own), who can see it with "Stop sharing", and the honest limits.
class _SecretSection extends StatelessWidget {
  const _SecretSection({
    required this.status,
    required this.busy,
    required this.failed,
    required this.onAdd,
    required this.onRemove,
    required this.onWithdraw,
  });

  final SecretSparkStatus status;
  final bool busy;
  final bool failed;
  final VoidCallback? onAdd;
  final VoidCallback? onRemove;
  final void Function(String connectionId)? onWithdraw;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final has = status.state != SecretSparkState.none;
    final stateText = switch (status.state) {
      SecretSparkState.pendingReview => l10n.secretStatePending,
      SecretSparkState.approved => l10n.secretStateApproved,
      SecretSparkState.rejected => l10n.secretStateRejected,
      SecretSparkState.none => null,
    };
    final url = status.ownUrl;
    return Container(
      padding: const EdgeInsets.all(Space.s4),
      decoration: BoxDecoration(
        color: const Color(0xFF100C09),
        borderRadius: BorderRadius.circular(Radii.object),
        border: Border.all(color: BrandGold.ring),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ExcludeSemantics(
                child: Icon(
                  Icons.lock_outline,
                  size: 22,
                  color: BrandGold.light,
                ),
              ),
              const SizedBox(width: Space.s2),
              Expanded(
                child: BrandText(
                  l10n.secretTitle,
                  TypeScale.title,
                  BrandGold.textPrimary,
                  header: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s2),
          BrandText(l10n.secretIntro, TypeScale.body, BrandGold.textSecondary),
          const SizedBox(height: Space.s2),
          BrandText(
            l10n.secretRules,
            TypeScale.caption,
            BrandGold.textSecondary,
          ),
          const SizedBox(height: Space.s4),
          if (has) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The OWNER's own image (waiting or approved); a rejected one was deleted, so a lock stands there.
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 72,
                    height: 96,
                    child: url == null
                        ? const ColoredBox(
                            color: BrandGold.black,
                            child: Icon(
                              Icons.lock_outline,
                              size: 24,
                              color: BrandGold.textSecondary,
                            ),
                          )
                        : Image.network(
                            url,
                            fit: BoxFit.cover,
                            cacheWidth: 200,
                            excludeFromSemantics: true,
                            errorBuilder: (context, _, _) =>
                                const ColoredBox(color: BrandGold.black),
                          ),
                  ),
                ),
                const SizedBox(width: Space.s3),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: BrandText(
                      stateText ?? '',
                      TypeScale.bodyL,
                      BrandGold.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s4),
          ],
          if (failed) ...[
            BrandText(
              l10n.secretShareFailed,
              TypeScale.body,
              BrandGold.textPrimary,
            ),
            const SizedBox(height: Space.s3),
          ],
          Row(
            children: [
              Expanded(
                child: BrandButton(
                  label: has ? l10n.secretReplace : l10n.secretAdd,
                  kind: BrandButtonKind.outline,
                  leading: Icon(
                    has ? Icons.autorenew : Icons.add,
                    size: 20,
                    color: BrandGold.light,
                  ),
                  onPressed: busy ? null : onAdd,
                ),
              ),
              if (has) ...[
                const SizedBox(width: Space.s3),
                Expanded(
                  child: BrandButton(
                    label: l10n.secretRemove,
                    kind: BrandButtonKind.outline,
                    leading: const Icon(
                      Icons.delete_outline,
                      size: 20,
                      color: BrandGold.light,
                    ),
                    onPressed: busy ? null : onRemove,
                  ),
                ),
              ],
            ],
          ),
          if (has) ...[
            const SizedBox(height: Space.s5),
            _Heading(l10n.secretSharedWith),
            const SizedBox(height: Space.s2),
            if (status.shares.isEmpty)
              BrandText(
                l10n.secretNotShared,
                TypeScale.body,
                BrandGold.textSecondary,
              )
            else
              for (final s in status.shares)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.s2),
                  child: Row(
                    children: [
                      Expanded(
                        child: BrandText(
                          s.displayName,
                          TypeScale.bodyL,
                          BrandGold.textPrimary,
                        ),
                      ),
                      if (s.connectionId != null)
                        Semantics(
                          container: true,
                          button: true,
                          label: '${l10n.secretStopSharing}: ${s.displayName}',
                          excludeSemantics: true,
                          child: BrandTap(
                            radius: BorderRadius.circular(24),
                            onTap: busy || onWithdraw == null
                                ? null
                                : () => onWithdraw!(s.connectionId!),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 48),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: Space.s3,
                              ),
                              child: BrandText(
                                l10n.secretStopSharing,
                                TypeScale.label,
                                BrandGold.light,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            const SizedBox(height: Space.s2),
            BrandText(
              status.state == SecretSparkState.approved
                  ? l10n.secretShareRowDetail
                  : l10n.secretShareNeedsApproval,
              TypeScale.caption,
              BrandGold.textSecondary,
            ),
          ],
          const SizedBox(height: Space.s3),
          BrandText(
            l10n.secretLimits,
            TypeScale.caption,
            BrandGold.textSecondary,
          ),
        ],
      ),
    );
  }
}

/// "Looking for" is prompted, never blocking: one compact gold callout that opens its sheet.
class _LookingForPrompt extends StatelessWidget {
  const _LookingForPrompt({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Semantics(
      button: true,
      container: true,
      child: BrandTap(
        key: const ValueKey('looking-for-prompt'),
        radius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s3,
            vertical: Space.s2,
          ),
          decoration: BoxDecoration(
            color: BrandGold.charcoal,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: BrandGold.ring),
          ),
          child: Row(
            children: [
              const ExcludeSemantics(
                child: Icon(
                  Icons.auto_awesome,
                  size: 18,
                  color: BrandGold.brightGold,
                ),
              ),
              const SizedBox(width: Space.s2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrandText(
                      l10n.completeProfileTitle,
                      TypeScale.body.copyWith(fontWeight: FontWeight.w600),
                      BrandGold.light,
                    ),
                    BrandText(
                      l10n.completeProfileIntent,
                      TypeScale.caption,
                      BrandGold.textPrimary,
                    ),
                  ],
                ),
              ),
              const ExcludeSemantics(
                child: Icon(
                  Icons.chevron_right,
                  size: 22,
                  color: BrandGold.light,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
