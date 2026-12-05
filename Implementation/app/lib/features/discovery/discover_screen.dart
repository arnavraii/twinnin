/// DS-01 Discover — CHEMISTRY STORIES (TWINNIN_CHEMISTRY_STORIES_README §3, owner 2026-12-04).
///
/// ONE PROFILE, ONE CONTINUOUS VERTICAL STORY, in the canonical order (`domain/story.dart`):
///
///     First Impression  — Photo 1 (hero) · name, age, distance band, interests · Question 1
///     Beyond the Photo  — Photo 2 · Question 2 · Question 3 · Photo 3 · Photo 4 (· further photos)
///     Let's Connect     — the locked Secret Spark teaser (only THAT one exists) · the Chemistry Invitation
///
/// Missing items are skipped and the rest reflow — nothing stands in for them. A thin gold line under the top bar shows
/// progress through the story. Nothing is drawn over a photograph or an answer: every SPARK control sits beside what it
/// sparks, and the bottom bar sits below the story, never over it.
///
/// SPARK = the existing Like (`discovery-decide`): an expression of interest, never a chat unlock, never a game
/// bypass. The Chemistry Invitation is the existing invite-to-play decision (also a like; a match still needs both
/// people). Chat opens only after a match, a game and a private mutual Keep Talking (rules 16, 78).
///
/// REAL FIELDS ONLY: server-computed age, band key, beyond-preference, interests (`shared`), the person's own bio and
/// answers, APPROVED photos, and a yes/no Secret Spark flag. No verification badge (none exists to show; rule 64 forbids
/// a rolled-up one), no compatibility number, no activity status, no precise location.
///
/// PREVIEW (`preview: true`): the owner's own story as others will see it once approved — photos still waiting are
/// marked so, and nothing can be sparked.
library;

import 'package:flutter/material.dart'
    show Icons, Material, MaterialType, showModalBottomSheet;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/theatre.dart';
import '../../design/components/media.dart';
import '../../design/components/pill.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/motion.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/discovery.dart';
import '../../domain/story.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/distance_band.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({
    required this.candidate,
    required this.onDecide,
    this.photos,
    this.onBack,
    this.onFilters,
    this.upNextPhoto,
    this.busy = false,
    this.preview = false,
    this.pendingPhotos = const {},
    this.embedded = false,
    super.key,
  });

  final Candidate candidate;
  final void Function(DiscoveryDecision decision) onDecide;

  /// Short-lived signed links to the candidate's approved photos, in their order. Null while loading.
  final List<String>? photos;

  /// A back control, only where the screen was reached from somewhere (the preview).
  final VoidCallback? onBack;

  /// Opens the existing preferences. Null draws no Filters control.
  final VoidCallback? onFilters;

  /// The NEXT person's hero link, warmed in memory so the next story opens at once. Never written to disk (rule 47).
  final String? upNextPhoto;

  final bool busy;

  /// The owner previewing their own story: nothing can be sparked; photos still waiting are marked.
  final bool preview;

  /// PREVIEW ONLY: indexes (into [photos]) of photos still waiting for review — visible to their owner, nobody else.
  final Set<int> pendingPhotos;

  /// Inside the Edit Your Story PREVIEW tab (2026-12-05): the editor's own header and tabs replace the top bar.
  final bool embedded;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  String? _warmed;
  final _progress = ValueNotifier<double>(0);

  /// CHEMISTRY THEATRE (2026-12-05): a person's story opens from its COVER (page 11). The owner's preview opens
  /// straight into the story.
  late bool _opened = widget.preview;

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _warm();
  }

  @override
  void didUpdateWidget(DiscoverScreen old) {
    super.didUpdateWidget(old);
    if (old.candidate.id != widget.candidate.id) {
      _progress.value = 0;
      _opened = widget.preview;
    }
    _warm();
  }

  void _warm() {
    final next = widget.upNextPhoto;
    if (next == null || next == _warmed) return;
    _warmed = next;
    // Best effort and in memory only: a link that fails is simply fetched again when that story opens.
    precacheImage(
      ResizeImage(
        NetworkImage(next),
        width: 1080,
        policy: ResizeImagePolicy.fit,
      ),
      context,
      onError: (_, _) {},
    );
  }

  bool _track(ScrollMetrics m) {
    final max = m.maxScrollExtent;
    _progress.value = max <= 0 ? 1 : (m.pixels / max).clamp(0.0, 1.0);
    return false;
  }

  /// SEND A SPARK? (page 13): a Spark is confirmed on an opaque sheet that says what it does — and what it does not
  /// (it never unlocks chat). Only "Send Spark" sends the existing profile-level like.
  Future<void> _confirmSpark(SparkPreview preview) async {
    final decide = widget.onDecide;
    final send = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0x00000000),
      barrierColor: BrandGold.veil,
      isScrollControlled: true,
      builder: (sheet) => SparkSheet(
        name: widget.candidate.displayName,
        preview: preview,
        onSend: () => Navigator.of(sheet).pop(true),
        onCancel: () => Navigator.of(sheet).pop(false),
      ),
    );
    if (send == true && mounted) decide(DiscoveryDecision.like);
  }

  @override
  Widget build(BuildContext context) {
    final motion = MotionPolicy.of(context);
    final decide = widget.busy || widget.preview ? null : widget.onDecide;
    final sparkWith = decide == null ? null : _confirmSpark;
    final hero = widget.photos?.isNotEmpty == true
        ? widget.photos!.first
        : null;

    return SurfaceScope(
      surface: Surface.resolve(
        surfaceClass: SurfaceClass.gallery,
        systemBrightness: Brightness.dark,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ColoredBox(
          color: BrandGold.black,
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.embedded)
                  _TopBar(
                    onBack: widget.onBack,
                    onFilters: widget.preview ? null : widget.onFilters,
                    title: widget.preview
                        ? L10n.of(context).storyPreviewTitle
                        : null,
                  ),
                if (_opened) _ProgressLine(progress: _progress),
                if (!_opened)
                  Expanded(
                    child: _Cover(
                      key: ValueKey('cover-${widget.candidate.id}'),
                      candidate: widget.candidate,
                      photo: hero,
                      loading: widget.photos == null,
                      onOpen: () => setState(() => _opened = true),
                      onPass: decide == null
                          ? null
                          : () => decide(DiscoveryDecision.pass),
                      onSpark: sparkWith == null
                          ? null
                          : () => sparkWith(SparkPreview(photoUrl: hero)),
                    ),
                  )
                else
                  Expanded(
                    child: NotificationListener<ScrollMetricsNotification>(
                      onNotification: (n) => _track(n.metrics),
                      child: NotificationListener<ScrollUpdateNotification>(
                        onNotification: (n) => _track(n.metrics),
                        // THE NEXT PROFILE: a short cross-fade, keyed by person, so each story starts at its top.
                        child: AnimatedSwitcher(
                          duration: motion.duration(
                            MotionDuration.transition,
                            isMovement: false,
                          ),
                          switchInCurve: motion.curve(Easings.standard),
                          child: _Story(
                            key: ValueKey(widget.candidate.id),
                            candidate: widget.candidate,
                            photos: widget.photos,
                            onDecide: decide,
                            onSparkWith: sparkWith,
                            pendingPhotos: widget.pendingPhotos,
                          ),
                        ),
                      ),
                    ),
                  ),
                // ONE compact, always-reachable bar BELOW the story (never over it): Pass and Spark. The game
                // invitation lives once, at the end of the story.
                // The cover carries its own Pass and Spark; inside the story, the compact bar.
                if (!widget.preview && _opened)
                  PillAccentScope(
                    screenName: 'DS-01 Discover',
                    child: DiscoverActions(
                      name: widget.candidate.displayName,
                      onDecide: decide == null
                          ? null
                          : (d) => d == DiscoveryDecision.like
                                ? _confirmSpark(SparkPreview(photoUrl: hero))
                                : decide(d),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact: the screen's name (or the preview's), a back control where there is somewhere to go, and Filters.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack, required this.onFilters, this.title});

  final VoidCallback? onBack;
  final VoidCallback? onFilters;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        onBack == null ? Layout.gutter : Space.s2,
        Space.s2,
        Layout.gutter,
        Space.s2,
      ),
      child: Row(
        children: [
          if (onBack != null) ...[
            BrandBack(onBack: onBack!),
            const SizedBox(width: Space.s2),
          ],
          Expanded(
            child: BrandText(
              title ?? l10n.tabDiscover,
              TypeScale.displayM,
              BrandGold.light,
              isDisplay: true,
              header: true,
            ),
          ),
          if (onFilters != null)
            Semantics(
              container: true,
              button: true,
              label: l10n.discoverFilters,
              excludeSemantics: true,
              child: BrandTap(
                radius: const BorderRadius.all(Radius.circular(24)),
                onTap: onFilters,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: Space.s3),
                  decoration: const ShapeDecoration(
                    shape: StadiumBorder(
                      side: BorderSide(color: BrandGold.ring),
                    ),
                    color: BrandGold.card,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.tune, size: 18, color: BrandGold.light),
                      const SizedBox(width: Space.s1),
                      BrandText(
                        l10n.discoverFilters,
                        TypeScale.label,
                        BrandGold.textPrimary,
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
}

/// The restrained metallic-gold reading line: how far through this story the reader is.
class _ProgressLine extends StatelessWidget {
  const _ProgressLine({required this.progress});

  final ValueNotifier<double> progress;

  @override
  Widget build(BuildContext context) => Semantics(
    label: L10n.of(context).storyProgress,
    excludeSemantics: true,
    child: SizedBox(
      height: 8,
      child: ValueListenableBuilder<double>(
        valueListenable: progress,
        builder: (context, v, _) => LayoutBuilder(
          builder: (context, box) {
            final x = box.maxWidth * v.clamp(0.02, 1.0);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox(
                  width: x,
                  height: 2,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(gradient: BrandGold.sheen),
                  ),
                ),
                // The small crystal that travels through the chapters (page 12): a gold diamond at the line's end.
                Positioned(
                  left: (x - 4).clamp(0, box.maxWidth - 8),
                  top: -3,
                  child: Transform.rotate(
                    angle: 0.785398,
                    child: Container(
                      width: 8,
                      height: 8,
                      color: BrandGold.brightGold,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

/// One person's Chemistry Story, as a LAZY list: each passage is built only as it scrolls near.
class _Story extends StatelessWidget {
  const _Story({
    required this.candidate,
    required this.photos,
    required this.onDecide,
    required this.pendingPhotos,
    this.onSparkWith,
    super.key,
  });

  final Candidate candidate;
  final List<String>? photos;
  final void Function(DiscoveryDecision decision)? onDecide;
  final Set<int> pendingPhotos;

  /// A Spark on one moment, confirmed on the sheet with that moment as its preview.
  final void Function(SparkPreview preview)? onSparkWith;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = candidate;
    final shots = photos ?? const <String>[];
    final bio = c.bio?.trim() ?? '';
    VoidCallback? sparkOn(SparkPreview p) =>
        onSparkWith == null ? null : () => onSparkWith!(p);
    final sparkLabel = l10n.sparkSendTo(c.displayName);

    final order = storyOrder<String, CandidatePrompt>(shots, c.prompts);
    // "Beyond the Photo" starts at the first item after Question 1: Photo 2, or — without one — Question 2.
    final beyondAt = order.indexWhere(
      (i) => switch (i) {
        StoryPhoto(:final index) => index >= 1,
        StoryAnswer(:final index) => index >= 1,
      },
    );

    Widget item(StoryItem<String, CandidatePrompt> i) => switch (i) {
      StoryPhoto(:final photo, :final index) when index == 0 => _Hero(
        url: photo,
        total: shots.length,
        pending: pendingPhotos.contains(0),
      ),
      StoryPhoto(:final photo, :final index) => _StoryPhoto(
        url: photo,
        position: index + 1,
        total: shots.length,
        pending: pendingPhotos.contains(index),
        onSpark: sparkOn(SparkPreview(photoUrl: photo)),
        sparkLabel: sparkLabel,
      ),
      StoryAnswer(:final answer, :final index) => _AnswerCard(
        prompt: answer,
        variant: index,
        onSpark: sparkOn(
          SparkPreview(question: answer.question, answer: answer.answer),
        ),
        sparkLabel: sparkLabel,
      ),
    };

    // Scenes 3-4 and 5-6 sit side by side as a two-frame composition (page 12), each still sparkable.
    bool pairs(int k) =>
        k + 1 < order.length &&
        order[k] is StoryPhoto<String, CandidatePrompt> &&
        order[k + 1] is StoryPhoto<String, CandidatePrompt> &&
        (order[k] as StoryPhoto<String, CandidatePrompt>).index >= 2 &&
        (order[k] as StoryPhoto<String, CandidatePrompt>).index.isEven;

    final identity = <Widget>[
      _Identity(candidate: c),
      if (c.interests.isNotEmpty) _Interests(interests: c.interests),
      if (bio.isNotEmpty) _About(name: c.displayName, bio: bio),
    ];
    final heroFirst = order.isNotEmpty && order.first is StoryPhoto;

    final passages = <Widget>[
      _Chapter(1, l10n.storyChapterFirst),
      // While the photos are still LOADING a quiet frame holds the hero's place; once loaded, nothing stands in for a
      // photo that does not exist.
      if (photos == null) const _Hero(url: null, total: 0, pending: false),
      if (!heroFirst) ...identity,
      for (var k = 0; k < order.length; k++)
        if (!(k > 0 && pairs(k - 1))) ...[
          if (k == beyondAt) _Chapter(2, l10n.storyChapterBeyond),
          if (pairs(k))
            _PhotoPair(
              left: order[k] as StoryPhoto<String, CandidatePrompt>,
              right: order[k + 1] as StoryPhoto<String, CandidatePrompt>,
              total: shots.length,
              onSpark: (p) => sparkOn(SparkPreview(photoUrl: p)),
              sparkLabel: sparkLabel,
            )
          else
            item(order[k]),
          // The identity sits UNDER the hero, never over it.
          if (k == 0 && heroFirst) ...identity,
        ],
      _Chapter(3, l10n.storyChapterConnect),
      if (c.secretSpark) _SecretTeaser(name: c.displayName),
      _Invitation(
        name: c.displayName,
        onInvite: onDecide == null
            ? null
            : () => onDecide!(DiscoveryDecision.inviteToPlay),
      ),
    ];

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        Layout.gutter,
        Space.s3,
        Layout.gutter,
        Space.s8,
      ),
      itemCount: passages.length,
      itemBuilder: (context, i) => Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : Space.s4),
        child: passages[i],
      ),
    );
  }
}

/// A chapter marker: a short gold rule and "01 / 03 — FIRST IMPRESSION", read as a heading.
class _Chapter extends StatelessWidget {
  const _Chapter(this.index, this.name);

  final int index;
  final String name;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.s2),
    child: Semantics(
      header: true,
      child: Row(
        children: [
          Container(
            width: 18,
            height: 1.4,
            decoration: const BoxDecoration(gradient: BrandGold.sheen),
          ),
          const SizedBox(width: Space.s2),
          Flexible(
            child: TheatreChapterMarker(index: index, total: 3, label: name),
          ),
        ],
      ),
    ),
  );
}

/// The large portrait hero. Rounded, with a quiet gold edge; nothing drawn over it.
class _Hero extends StatelessWidget {
  const _Hero({required this.url, required this.total, required this.pending});

  final String? url;
  final int total;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            // Portrait, and never taller than most of the window, so the name is always just below it.
            final height = (box.maxWidth * 5 / 4).clamp(
              0.0,
              MediaQuery.sizeOf(context).height * 0.62,
            );
            return _Framed(
              height: height,
              child: url == null
                  ? const PlaceholderMedia(label: false)
                  : Semantics(
                      image: true,
                      label: L10n.of(context).discoverPhotoPosition(1, total),
                      child: PersonPhoto(url: url),
                    ),
            );
          },
        ),
        if (pending) const _PendingNote(),
      ],
    );
  }
}

/// A photo in the story, with its Spark BELOW it (never over the photo).
class _StoryPhoto extends StatelessWidget {
  const _StoryPhoto({
    required this.url,
    required this.position,
    required this.total,
    required this.pending,
    required this.onSpark,
    required this.sparkLabel,
  });

  final String url;
  final int position;
  final int total;
  final bool pending;
  final VoidCallback? onSpark;
  final String sparkLabel;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LayoutBuilder(
        builder: (context, box) => _Framed(
          height: box.maxWidth * 5 / 4,
          child: Semantics(
            image: true,
            label: L10n.of(context).discoverPhotoPosition(position, total),
            child: PersonPhoto(url: url),
          ),
        ),
      ),
      Row(
        children: [
          if (pending)
            const Expanded(child: _PendingNote())
          else
            const Spacer(),
          _SparkMoment(onSpark: onSpark, label: sparkLabel),
        ],
      ),
    ],
  );
}

/// PREVIEW ONLY: a photo still waiting for review is visible to its owner and nobody else — and says so.
class _PendingNote extends StatelessWidget {
  const _PendingNote();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.s2),
    child: Row(
      children: [
        const ExcludeSemantics(
          child: Icon(Icons.schedule, size: 16, color: BrandGold.light),
        ),
        const SizedBox(width: Space.s1),
        Flexible(
          child: BrandText(
            L10n.of(context).storyPreviewPending,
            TypeScale.caption,
            BrandGold.textSecondary,
          ),
        ),
      ],
    ),
  );
}

/// The rounded frame every photo sits in: `radius.object` and a hairline of gold.
class _Framed extends StatelessWidget {
  const _Framed({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: const EdgeInsets.all(1),
    decoration: BoxDecoration(
      color: BrandGold.cardEdge,
      borderRadius: BorderRadius.circular(Radii.object + 1),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(Radii.object),
      child: SizedBox.expand(child: child),
    ),
  );
}

/// Name and age, distance band, beyond-your-distance — under the hero, never on it.
class _Identity extends StatelessWidget {
  const _Identity({required this.candidate});

  final Candidate candidate;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = candidate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The age is the SERVER's whole years; the owner's preview has none to show, so the name stands alone.
        if (c.age > 0)
          BrandTwoToneTitle(
            '${c.displayName}, ${c.age}',
            goldWords: 1,
            align: TextAlign.start,
          )
        else
          BrandText(
            c.displayName,
            TypeScale.displayL,
            BrandGold.textPrimary,
            isDisplay: true,
            header: true,
          ),
        if (c.distanceBand != null) ...[
          const SizedBox(height: Space.s2),
          _Fact(
            icon: Icons.place_outlined,
            text: l10n.distanceBand(c.distanceBand!),
          ),
        ],
        // WIDENED, AND SAID SO (CR-040) — shown even when the band is hidden.
        if (c.beyondPreference) ...[
          const SizedBox(height: Space.s1),
          _Fact(
            icon: Icons.explore_outlined,
            text: l10n.discoverBeyondPreference,
          ),
        ],
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ExcludeSemantics(child: Icon(icon, size: 18, color: BrandGold.light)),
      const SizedBox(width: Space.s2),
      Expanded(child: BrandText(text, TypeScale.body, BrandGold.textSecondary)),
    ],
  );
}

/// Compact interest tags. One the viewer also chose carries the gold edge and a check — a fact, never a score.
class _Interests extends StatelessWidget {
  const _Interests({required this.interests});

  final List<CandidateInterest> interests;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Wrap(
      spacing: Space.s2,
      runSpacing: Space.s2,
      children: [
        for (final i in interests)
          Semantics(
            container: true,
            label: i.shared ? l10n.discoverInCommon(i.label) : i.label,
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s3,
                vertical: 6,
              ),
              decoration: ShapeDecoration(
                color: BrandGold.card,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: i.shared ? BrandGold.light : BrandGold.cardEdge,
                    width: i.shared ? 1.2 : 1,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (i.shared) ...[
                    const Icon(Icons.check, size: 14, color: BrandGold.light),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: BrandText(
                      i.label,
                      TypeScale.label,
                      i.shared ? BrandGold.light : BrandGold.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Their bio, quietly, inside First Impression.
class _About extends StatelessWidget {
  const _About({required this.name, required this.bio});

  final String name;
  final String bio;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      BrandText(
        L10n.of(context).discoverAboutTitle(name),
        TypeScale.label.copyWith(fontWeight: FontWeight.w600),
        BrandGold.light,
      ),
      const SizedBox(height: Space.s1),
      BrandText(bio, TypeScale.bodyL, BrandGold.textPrimary),
    ],
  );
}

/// A question and the person's own answer. Three variants rotate so a story never reads as identical boxes: a quote
/// card, an open passage held by a gold rule, and a warm framed card with the question above a hairline.
class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.prompt,
    required this.variant,
    required this.onSpark,
    required this.sparkLabel,
  });

  final CandidatePrompt prompt;
  final int variant;
  final VoidCallback? onSpark;
  final String sparkLabel;

  @override
  Widget build(BuildContext context) {
    final answerStyle = TypeScale.title.copyWith(
      fontWeight: FontWeight.w400,
      height: 1.45,
    );
    final question = Semantics(
      header: true,
      child: BrandText(
        prompt.question,
        TypeScale.bodyL.copyWith(fontWeight: FontWeight.w600),
        BrandGold.light,
      ),
    );
    final answer = BrandText(prompt.answer, answerStyle, BrandGold.textPrimary);
    final spark = Align(
      alignment: Alignment.centerRight,
      child: _SparkMoment(onSpark: onSpark, label: sparkLabel),
    );
    return switch (variant % 3) {
      0 => Container(
        padding: const EdgeInsets.fromLTRB(
          Space.s4,
          Space.s4,
          Space.s2,
          Space.s1,
        ),
        decoration: BoxDecoration(
          color: BrandGold.card,
          borderRadius: BorderRadius.circular(Radii.object),
          border: Border.all(color: BrandGold.cardEdge),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            question,
            const SizedBox(height: Space.s1),
            const Align(
              alignment: Alignment.centerLeft,
              child: ExcludeSemantics(
                child: Icon(
                  Icons.format_quote_rounded,
                  size: 28,
                  color: BrandGold.mid,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: Space.s2),
              child: answer,
            ),
            spark,
          ],
        ),
      ),
      1 => Container(
        padding: const EdgeInsets.only(left: Space.s4),
        decoration: const BoxDecoration(
          border: Border(left: BorderSide(color: BrandGold.mid, width: 2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            question,
            const SizedBox(height: Space.s2),
            answer,
            spark,
          ],
        ),
      ),
      _ => Container(
        padding: const EdgeInsets.fromLTRB(
          Space.s4,
          Space.s4,
          Space.s2,
          Space.s1,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1C150D), Color(0xFF120E09)],
          ),
          borderRadius: BorderRadius.circular(Radii.object),
          border: Border.all(color: BrandGold.ring),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            question,
            const SizedBox(height: Space.s2),
            Container(height: 1, color: BrandGold.cardEdge),
            const SizedBox(height: Space.s3),
            Padding(
              padding: const EdgeInsets.only(right: Space.s2),
              child: answer,
            ),
            spark,
          ],
        ),
      ),
    };
  }
}

/// The locked Secret Spark teaser: a lock, a name and one sentence. NO image, thumbnail, blur, colour or metadata
/// derived from the photo — the feed carries only a yes/no flag.
class _SecretTeaser extends StatelessWidget {
  const _SecretTeaser({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(Space.s4),
        decoration: BoxDecoration(
          color: BrandGold.card,
          borderRadius: BorderRadius.circular(Radii.object),
          border: Border.all(color: BrandGold.cardEdge),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: BrandGold.ring),
                color: BrandGold.black,
              ),
              child: const ExcludeSemantics(
                child: Icon(
                  Icons.lock_outline,
                  size: 22,
                  color: BrandGold.light,
                ),
              ),
            ),
            const SizedBox(width: Space.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BrandText(
                    l10n.secretTeaserTitle,
                    TypeScale.bodyL.copyWith(fontWeight: FontWeight.w600),
                    BrandGold.light,
                    header: true,
                  ),
                  const SizedBox(height: Space.s1),
                  // CHEMISTRY THEATRE (page 20): a private sealed invitation, not a public tease — no image at all.
                  BrandText(
                    l10n.secretTeaserHeadline,
                    TypeScale.title,
                    BrandGold.textPrimary,
                  ),
                  const SizedBox(height: Space.s1),
                  BrandText(
                    l10n.secretTeaserBody(name),
                    TypeScale.body,
                    BrandGold.textSecondary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The Chemistry Invitation: game-led, once, at the end of the story. The existing invite-to-play decision.
class _Invitation extends StatelessWidget {
  const _Invitation({required this.name, required this.onInvite});

  final String name;
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Container(
      padding: const EdgeInsets.all(Space.s5),
      decoration: BoxDecoration(
        gradient: const RadialGradient(
          center: Alignment(-0.8, -1),
          radius: 1.6,
          colors: [Color(0xFF2A1E0E), Color(0xFF120D08)],
        ),
        borderRadius: BorderRadius.circular(Radii.object),
        border: Border.all(color: BrandGold.ring, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ExcludeSemantics(
            child: Row(
              children: [
                Icon(
                  Icons.sports_esports_outlined,
                  size: 28,
                  color: BrandGold.light,
                ),
                SizedBox(width: Space.s2),
                Icon(Icons.auto_awesome, size: 20, color: BrandGold.mid),
              ],
            ),
          ),
          const SizedBox(height: Space.s3),
          BrandText(
            l10n.sparkInviteTitle(name),
            TypeScale.displayM,
            BrandGold.textPrimary,
            isDisplay: true,
            header: true,
          ),
          const SizedBox(height: Space.s2),
          BrandText(
            l10n.sparkInviteBody,
            TypeScale.body,
            BrandGold.textSecondary,
          ),
          const SizedBox(height: Space.s5),
          // Its own accessibility node (it would otherwise merge with the passage's text).
          Semantics(
            container: true,
            child: BrandButton(
              label: l10n.sparkInviteAction,
              leading: const Icon(
                Icons.auto_awesome,
                size: 22,
                color: BrandGold.onGold,
              ),
              onPressed: onInvite,
            ),
          ),
        ],
      ),
    );
  }
}

/// A SPARK MOMENT: a small gold control beside a photo or an answer. It sends the existing profile-level Like.
class _SparkMoment extends StatelessWidget {
  const _SparkMoment({required this.onSpark, required this.label});

  final VoidCallback? onSpark;
  final String label;

  @override
  Widget build(BuildContext context) {
    if (onSpark == null) return const SizedBox(height: Space.s2);
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: BrandTap(
        radius: BorderRadius.circular(24),
        onTap: onSpark,
        // Never wider than itself (a Container with an alignment would stretch to the row and centre the pill): a
        // 48 dp target hugging the pill, placed by its parent.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s2,
              vertical: 6,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s3,
                vertical: 6,
              ),
              decoration: const ShapeDecoration(
                shape: StadiumBorder(side: BorderSide(color: BrandGold.ring)),
                color: BrandGold.card,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.auto_awesome,
                    size: 16,
                    color: BrandGold.light,
                  ),
                  const SizedBox(width: 4),
                  BrandText(
                    L10n.of(context).sparkSend,
                    TypeScale.label,
                    BrandGold.light,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A person's photo. A signed link that has expired or fails shows the stand-in field, never a broken glyph. Decoded
/// near its display size rather than at the photo's full resolution.
class PersonPhoto extends StatelessWidget {
  const PersonPhoto({required this.url, this.fit = BoxFit.cover, super.key});

  final String url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => Image(
    image: ResizeImage(
      NetworkImage(url),
      width: 1080,
      policy: ResizeImagePolicy.fit,
    ),
    fit: fit,
    excludeFromSemantics: true,
    gaplessPlayback: true,
    errorBuilder: (context, _, _) => const PlaceholderMedia(label: false),
    frameBuilder: (context, child, frame, sync) =>
        sync || frame != null ? child : const PlaceholderMedia(label: false),
  );
}

/// Pass and Spark — compact, always reachable, BELOW the story. Pass carries no negative treatment (rule 24's
/// reasoning: declining someone is content, not failure).
class DiscoverActions extends StatelessWidget {
  const DiscoverActions({
    required this.name,
    required this.onDecide,
    super.key,
  });

  final String name;

  /// Null while a decision is in flight. The controls dim rather than vanishing.
  final void Function(DiscoveryDecision decision)? onDecide;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: BrandGold.black,
        border: Border(top: BorderSide(color: BrandGold.cardEdge)),
      ),
      padding: const EdgeInsets.fromLTRB(
        Layout.gutter,
        Space.s2,
        Layout.gutter,
        Space.s2,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _CircleAction(
            glyph: Icons.close,
            label: l10n.sparkPass,
            onPressed: onDecide == null
                ? null
                : () => onDecide!(DiscoveryDecision.pass),
          ),
          const SizedBox(width: Space.s8),
          _CircleAction(
            glyph: Icons.auto_awesome,
            label: l10n.sparkSendTo(name),
            gold: true,
            onPressed: onDecide == null
                ? null
                : () => onDecide!(DiscoveryDecision.like),
          ),
        ],
      ),
    );
  }
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.glyph,
    required this.label,
    required this.onPressed,
    this.gold = false,
  });

  final IconData glyph;
  final String label;
  final VoidCallback? onPressed;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final motion = MotionPolicy.of(context);
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: AnimatedOpacity(
          opacity: onPressed == null ? 0.5 : 1.0,
          duration: motion.duration(MotionDuration.instant, isMovement: false),
          child: Container(
            width: 60,
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: gold ? BrandGold.sheen : null,
              color: gold ? null : BrandGold.card,
              border: gold ? null : Border.all(color: BrandGold.ring),
            ),
            child: Icon(
              glyph,
              size: 26,
              color: gold ? BrandGold.onGold : BrandGold.light,
            ),
          ),
        ),
      ),
    );
  }
}

/// DS-06 / DS-07 / DS-11 — the empty states.
///
/// Same full-bleed ground with no photo: `ground.1`, a single soft light pool at
/// centre, a display headline and the onward routes as pills. **A quiet room,
/// not a broken screen** (M2-Surface-Language §1).
class DiscoverEmpty extends StatelessWidget {
  const DiscoverEmpty({required this.onAdjustPreferences, super.key});

  final VoidCallback onAdjustPreferences;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return PillAccentScope(
      screenName: 'DS-06 Discover empty',
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Layout.gutter),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TwinninText.displayL(
                l10n.discoverEmptyHeadline,
                align: TextAlign.center,
              ),
              const SizedBox(height: Space.s4),
              TwinninText.bodyL(
                l10n.discoverEmptyBody,
                ink: InkLevel.mid,
                align: TextAlign.center,
              ),
              const SizedBox(height: Space.s10),
              Pill(
                label: l10n.discoverAdjustPreferences,
                onPressed: onAdjustPreferences,
                emphasis: PillEmphasis.filled,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ================================================================ CHEMISTRY THEATRE (owner's design spec, 2026-12-05)

/// What a Spark was sent ON: a photo, or a question and its answer. Only for the confirmation's preview; the server
/// still receives the existing profile-level like and nothing about the moment.
class SparkPreview {
  const SparkPreview({this.photoUrl, this.question, this.answer});

  final String? photoUrl;
  final String? question;
  final String? answer;
}

/// DISCOVER COVER (page 11): open someone's story. The full-bleed hero, a scrim beneath the words (rule 26), a faint
/// rose and teal frame of light, the chapter marker, name and age, the distance BAND, at most three interests (more on
/// request), and ONE filled action — Open Story. Pass and Spark are secondary. No stacked cards, no swipe.
class _Cover extends StatefulWidget {
  const _Cover({
    required this.candidate,
    required this.photo,
    required this.loading,
    required this.onOpen,
    required this.onPass,
    required this.onSpark,
    super.key,
  });

  final Candidate candidate;
  final String? photo;
  final bool loading;
  final VoidCallback onOpen;
  final VoidCallback? onPass;
  final VoidCallback? onSpark;

  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  bool _allInterests = false;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = widget.candidate;
    final shown = _allInterests ? c.interests : c.interests.take(3).toList();
    final more = c.interests.length - shown.length;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.photo != null)
          Semantics(
            image: true,
            label: l10n.discoverPhotoPosition(1, 1),
            child: PersonPhoto(url: widget.photo!),
          )
        else
          PlaceholderMedia(label: !widget.loading),
        // Faint rose and teal framing light along the two edges: two people, never a state colour.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0x33B42A68),
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0x3318A0A3),
                ],
                stops: [0, 0.12, 0.88, 1],
              ),
            ),
          ),
        ),
        // The scrim the words sit on, darkest at the bottom.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.45, 0.75, 1],
                colors: [
                  Color(0x00070708),
                  Color(0x33070708),
                  Color(0xCC070708),
                  Color(0xF5070708),
                ],
              ),
            ),
          ),
        ),
        // Anchored to the bottom, and scrollable when large text needs more room than the cover has.
        Positioned.fill(
          child: SingleChildScrollView(
            reverse: true,
            padding: const EdgeInsets.fromLTRB(
              Layout.gutter,
              Space.s4,
              Layout.gutter,
              Space.s4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TheatreChapterMarker(
                  index: 1,
                  total: 3,
                  label: l10n.storyChapterFirst,
                ),
                const SizedBox(height: Space.s2),
                _Identity(candidate: c),
                if (shown.isNotEmpty) ...[
                  const SizedBox(height: Space.s3),
                  _Interests(interests: shown),
                  if (more > 0) ...[
                    const SizedBox(height: Space.s2),
                    Semantics(
                      button: true,
                      child: BrandTap(
                        radius: BorderRadius.circular(16),
                        onTap: () => setState(() => _allInterests = true),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: Space.s2,
                          ),
                          child: BrandText(
                            l10n.coverMoreInterests(more),
                            TypeScale.label,
                            BrandGold.champagneSolid,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: Space.s5),
                SizedBox(
                  width: double.infinity,
                  child: BrandButton(
                    key: const ValueKey('discover-open-story'),
                    label: l10n.coverOpenStory,
                    trailing: const Icon(
                      Icons.arrow_forward,
                      size: 22,
                      color: BrandGold.onGold,
                    ),
                    onPressed: widget.onOpen,
                  ),
                ),
                const SizedBox(height: Space.s3),
                Row(
                  children: [
                    Expanded(
                      child: BrandButton(
                        label: l10n.sparkPass,
                        kind: BrandButtonKind.outline,
                        onPressed: widget.onPass,
                      ),
                    ),
                    const SizedBox(width: Space.s3),
                    Expanded(
                      child: BrandButton(
                        label: l10n.sparkSend,
                        kind: BrandButtonKind.outline,
                        leading: const Icon(
                          Icons.auto_awesome,
                          size: 18,
                          color: BrandGold.light,
                        ),
                        onPressed: widget.onSpark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Scenes 3-4 (and 5-6): a two-frame cinematic composition, each frame keeping its own Spark.
class _PhotoPair extends StatelessWidget {
  const _PhotoPair({
    required this.left,
    required this.right,
    required this.total,
    required this.onSpark,
    required this.sparkLabel,
  });

  final StoryPhoto<String, CandidatePrompt> left;
  final StoryPhoto<String, CandidatePrompt> right;
  final int total;
  final VoidCallback? Function(String url) onSpark;
  final String sparkLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    Widget frame(StoryPhoto<String, CandidatePrompt> p) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) => _Framed(
              height: box.maxWidth * 3 / 2,
              child: Semantics(
                image: true,
                label: l10n.discoverPhotoPosition(p.index + 1, total),
                child: PersonPhoto(url: p.photo),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: _SparkMoment(onSpark: onSpark(p.photo), label: sparkLabel),
          ),
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        frame(left),
        const SizedBox(width: Space.s3),
        frame(right),
      ],
    );
  }
}

/// SEND A SPARK? (page 13). OPAQUE charcoal with a thin gold edge — never translucent behind body text (rule 27). A
/// small preview of the moment, what a Spark means and does NOT do, "Send Spark" and Cancel. No heart.
class SparkSheet extends StatelessWidget {
  const SparkSheet({
    required this.name,
    required this.preview,
    required this.onSend,
    required this.onCancel,
    super.key,
  });

  final String name;
  final SparkPreview preview;
  final VoidCallback onSend;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final p = preview;
    return Container(
      decoration: const BoxDecoration(
        color: BrandGold.charcoal,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: BrandGold.ring)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Layout.gutter,
            Space.s5,
            Layout.gutter,
            Space.s4,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (p.photoUrl != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 64,
                        height: 80,
                        child: PersonPhoto(url: p.photoUrl!),
                      ),
                    )
                  else
                    const Icon(
                      Icons.format_quote,
                      size: 32,
                      color: BrandGold.mid,
                    ),
                  const SizedBox(width: Space.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (p.question != null)
                          BrandText(
                            p.question!,
                            TypeScale.label,
                            BrandGold.light,
                          ),
                        if (p.answer != null)
                          BrandText(
                            p.answer!,
                            TypeScale.body,
                            BrandGold.textPrimary,
                          ),
                        if (p.question == null && p.answer == null)
                          BrandText(
                            name,
                            TypeScale.title,
                            BrandGold.textPrimary,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.s5),
              BrandText(
                l10n.sparkSheetTitle,
                TypeScale.displayM,
                BrandGold.headlineIvory,
                isDisplay: true,
                header: true,
              ),
              const SizedBox(height: Space.s2),
              BrandText(
                l10n.sparkSheetBody(name),
                TypeScale.body,
                BrandGold.textSecondary,
              ),
              const SizedBox(height: Space.s5),
              BrandButton(
                label: l10n.sparkSheetSend,
                leading: const Icon(
                  Icons.auto_awesome,
                  size: 20,
                  color: BrandGold.onGold,
                ),
                onPressed: onSend,
              ),
              const SizedBox(height: Space.s2),
              BrandButton(
                label: l10n.sparkSheetCancel,
                kind: BrandButtonKind.outline,
                onPressed: onCancel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
