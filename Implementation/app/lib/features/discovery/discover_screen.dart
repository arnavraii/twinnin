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
import '../../design/components/media.dart';
import '../../design/components/pill.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/motion.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/discovery.dart';
import '../../domain/result.dart';
import '../../domain/story.dart';
import '../account/about_you.dart' show detailLabel, heightLabel, optionLabel;
import '../onboarding/profile_screen.dart' show identityLabel;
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
    this.requestGate,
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

  /// 0137: set while the SERVER says this person may not send a request yet (their profile essentials are not
  /// complete). A Spark or an invitation then explains what is missing instead of sending; a Pass is untouched. The
  /// server refuses on its own either way — this only says so before anyone taps into a refusal.
  final RequestGate? requestGate;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  String? _warmed;
  final _progress = ValueNotifier<double>(0);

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

  /// One person's story, keyed by them, reporting its scroll only while it is the person on screen.
  Widget _tracked(String id, Widget story) => KeyedSubtree(
    key: ValueKey(id),
    child: NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => id == widget.candidate.id && _track(n.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => id == widget.candidate.id && _track(n.metrics),
        child: story,
      ),
    ),
  );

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

  /// The profile essentials are not complete: say what a request needs, and offer to finish the profile.
  Future<void> _explainGate(RequestGate gate) async {
    final complete = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0x00000000),
      barrierColor: BrandGold.veil,
      isScrollControlled: true,
      builder: (sheet) => EssentialsGateSheet(
        missing: gate.missing,
        onComplete: () => Navigator.of(sheet).pop(true),
        onLater: () => Navigator.of(sheet).pop(false),
      ),
    );
    if (complete == true && mounted) gate.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final motion = MotionPolicy.of(context);
    final gate = widget.requestGate;
    final open = widget.busy || widget.preview ? null : widget.onDecide;
    // A REQUEST (Spark, invitation) waits for the essentials; a Pass never does.
    final void Function(DiscoveryDecision)? decide = open == null
        ? null
        : gate == null
        ? open
        : (d) => d == DiscoveryDecision.pass ? open(d) : _explainGate(gate);
    final void Function(SparkPreview)? sparkWith = decide == null
        ? null
        : gate == null
        ? _confirmSpark
        : (_) => _explainGate(gate);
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
          // CHEMISTRY FIELD (2026-12-06): the Discover aurora, behind the story — the photograph and the words always
          // sit above it, and its two fields lean a little closer as the story is read.
          child: Stack(
            fit: StackFit.expand,
            children: [
              TwinninChemistryBackground(
                variant: ChemistryVariant.discover,
                scrollProgress: _progress,
              ),
              SafeArea(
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
                    _ProgressLine(progress: _progress),
                    Expanded(
                      // THE NEXT PROFILE: a short cross-fade, keyed by person, so each story starts at its top. Each
                      // story reports its OWN scroll, and only the current person's moves the bar — the outgoing story
                      // still lays out during the fade and must never push its progress onto the next person.
                      child: AnimatedSwitcher(
                        duration: motion.duration(
                          MotionDuration.transition,
                          isMovement: false,
                        ),
                        switchInCurve: motion.curve(Easings.standard),
                        child: _tracked(
                          widget.candidate.id,
                          _Story(
                            candidate: widget.candidate,
                            photos: widget.photos,
                            onDecide: decide,
                            onSparkWith: sparkWith,
                            pendingPhotos: widget.pendingPhotos,
                          ),
                        ),
                      ),
                    ),
                    // ONE compact, always-reachable bar BELOW the story (never over it): Pass and Spark. The game
                    // invitation lives once, at the end of the story.
                    // The cover carries its own Pass and Spark; inside the story, the compact bar.
                    if (!widget.preview)
                      PillAccentScope(
                        screenName: 'DS-01 Discover',
                        child: DiscoverActions(
                          name: widget.candidate.displayName,
                          onDecide: decide == null
                              ? null
                              : (d) => d == DiscoveryDecision.like
                                    ? sparkWith!(SparkPreview(photoUrl: hero))
                                    : decide(d),
                        ),
                      ),
                  ],
                ),
              ),
            ],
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
              TypeScale.displayL,
              BrandGold.ivory,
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

/// THE STORY PROGRESS BAR (owner, 2026-12-09): a 4 dp, round-ended muted dark-gold track and a brighter metallic-gold fill, with a
/// faint glow at its leading edge — how far through THIS person's story the reader has scrolled. No circles, diamonds,
/// steps or numbers. It is computed from the scroll position (never a hard-coded height), resets with each new person
/// and follows a restored position.
class _ProgressLine extends StatelessWidget {
  const _ProgressLine({required this.progress});

  final ValueNotifier<double> progress;

  @override
  Widget build(BuildContext context) => Semantics(
    label: L10n.of(context).storyProgress,
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Layout.gutter),
      child: SizedBox(
        height: 10,
        child: ValueListenableBuilder<double>(
          valueListenable: progress,
          builder: (context, v, _) => LayoutBuilder(
            builder: (context, box) {
              final x = box.maxWidth * v.clamp(0.0, 1.0);
              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.centerLeft,
                children: [
                  // The track.
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: BrandGold.shadow.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  // The fill.
                  Container(
                    width: x,
                    height: 4,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          BrandGold.dark,
                          BrandGold.mid,
                          BrandGold.light,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  // The leading edge's faint glow — light, not a marker.
                  if (x > 0)
                    Positioned(
                      left: x - 8,
                      child: const IgnorePointer(
                        child: SizedBox(
                          width: 16,
                          height: 8,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                colors: [
                                  BrandGold.champagneGlow,
                                  Color(0x00EBC84A),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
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
      StoryAnswer(:final answer, :final index) => _AnswerPassage(
        prompt: answer,
        style: index % 3,
        onSpark: sparkOn(
          SparkPreview(question: answer.question, answer: answer.answer),
        ),
        sparkLabel: sparkLabel,
      ),
    };

    // Photos 3+4 and 5+6 (and beyond) sit side by side as a two-frame composition, each still sparkable.
    bool pairs(int k) =>
        k + 1 < order.length &&
        order[k] is StoryPhoto<String, CandidatePrompt> &&
        order[k + 1] is StoryPhoto<String, CandidatePrompt> &&
        (order[k] as StoryPhoto<String, CandidatePrompt>).index >= 2 &&
        (order[k] as StoryPhoto<String, CandidatePrompt>).index.isEven;

    final identity = <Widget>[
      _Identity(candidate: c),
      // At most five key interests (owner, 2026-12-09), in the person's own order — text-first chips.
      if (c.interests.isNotEmpty)
        _Interests(interests: c.interests.take(5).toList()),
      // The real Chemistry Cue: ONLY when the server says an interest is shared.
      if (c.interests.any((i) => i.shared))
        _SharedCue(interest: c.interests.firstWhere((i) => i.shared).label),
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
          if (k == beyondAt) ...[
            _Chapter(2, l10n.storyChapterBeyond),
            // CR-079: the person's shown facts, at the start of Beyond the Photo.
            if (_AtAGlance.facts(context, c).isNotEmpty)
              _AtAGlance(candidate: c),
          ],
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
      // Without a Beyond-the-Photo chapter, At a glance still has a place: just before Let's Connect.
      if (beyondAt < 0 && _AtAGlance.facts(context, c).isNotEmpty)
        _AtAGlance(candidate: c),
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
      padding: const EdgeInsets.fromLTRB(0, Space.s3, 0, Space.s8),
      itemCount: passages.length,
      // The HERO is wider and more cinematic: it reaches closer to the screen edges than everything else.
      itemBuilder: (context, i) => Padding(
        padding: EdgeInsets.fromLTRB(
          passages[i] is _Hero ? Space.s2 : Layout.gutter,
          i == 0 ? 0 : Space.s4,
          passages[i] is _Hero ? Space.s2 : Layout.gutter,
          0,
        ),
        child: passages[i],
      ),
    );
  }
}

/// A chapter heading — a SECTION LABEL, never a control: a short gold dash and the name in gold capitals
/// ("— FIRST IMPRESSION"). Never numbered, no dots (owner, 2026-12-09). A screen reader hears the name as a heading.
class _Chapter extends StatelessWidget {
  const _Chapter(this.index, this.name);

  final int index;
  final String name;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    container: true,
    label: name,
    excludeSemantics: true,
    // A later chapter gets more room above it: the space marks the turn, with no arrow or divider.
    child: Padding(
      padding: EdgeInsets.only(top: index == 1 ? Space.s2 : Space.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // The restrained dash before the name ("— FIRST IMPRESSION"): drawn, not a character.
              Container(width: 16, height: 1.4, color: BrandGold.mid),
              const SizedBox(width: Space.s2),
              Flexible(
                child: BrandText(
                  name.toUpperCase(),
                  TypeScale.label.copyWith(
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w600,
                  ),
                  BrandGold.brightGold,
                ),
              ),
            ],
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
            // A tall cinematic portrait, never taller than most of the window, so the name is always just below it.
            final height = (box.maxWidth * 4 / 3).clamp(
              0.0,
              MediaQuery.sizeOf(context).height * 0.66,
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

/// Their key interests as text-first chips (owner, 2026-12-09: no per-interest icons). One the viewer also chose has a
/// gold edge and says so to assistive technology — a fact, never a score.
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
                horizontal: Space.s4,
                vertical: Space.s2,
              ),
              decoration: ShapeDecoration(
                color: BrandGold.card,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: i.shared ? BrandGold.light : BrandGold.hairlineGold,
                    width: i.shared ? 1.2 : 1,
                  ),
                ),
              ),
              child: BrandText(
                i.label,
                TypeScale.body,
                i.shared ? BrandGold.light : BrandGold.textPrimary,
              ),
            ),
          ),
      ],
    );
  }
}

/// THE CHEMISTRY CUE: "You both enjoy Hiking" — shown ONLY when the server marks an interest as shared. A fact about
/// two people's choices, never a score, never inferred.
class _SharedCue extends StatelessWidget {
  const _SharedCue({required this.interest});

  final String interest;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const ExcludeSemantics(
            child: Icon(
              Icons.auto_awesome,
              size: 20,
              color: BrandGold.brightGold,
            ),
          ),
          const SizedBox(width: Space.s2),
          Expanded(
            child: BrandText(
              L10n.of(context).storySharedInterest(interest),
              TypeScale.bodyL.copyWith(fontWeight: FontWeight.w500),
              BrandGold.light,
            ),
          ),
        ],
      ),
      const SizedBox(height: Space.s3),
      // A thin line of gold light under the cue — light, never a divider box.
      Container(
        height: 1,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0x00F0C94A), BrandGold.mid, Color(0x00F0C94A)],
          ),
        ),
      ),
    ],
  );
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
      Semantics(
        header: true,
        child: BrandText(
          L10n.of(context).storyInTheirWords.toUpperCase(),
          TypeScale.label.copyWith(
            letterSpacing: 1.4,
            fontWeight: FontWeight.w600,
          ),
          BrandGold.light,
        ),
      ),
      const SizedBox(height: Space.s2),
      // Their own words, set as an editorial quote: a gold mark and a larger serif italic line.
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ExcludeSemantics(
            child: Icon(
              Icons.format_quote_rounded,
              size: 30,
              color: BrandGold.mid,
            ),
          ),
          const SizedBox(width: Space.s2),
          Expanded(
            child: BrandText(
              bio,
              TypeScale.displayM.copyWith(
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w400,
                fontSize: 22,
                height: 1.4,
              ),
              BrandGold.textPrimary,
              isDisplay: true,
            ),
          ),
        ],
      ),
    ],
  );
}

/// A question and the person's own answer, in ONE of three controlled styles that rotate by position, so a story never
/// reads as identical boxes: (0) a dark framed card, (1) an editorial passage with no card, (2) a gold accent line.
/// The answer is set in serif; the words are theirs and never translated. Its Spark sits BESIDE it, never over a photo.
class _AnswerPassage extends StatelessWidget {
  const _AnswerPassage({
    required this.prompt,
    required this.style,
    required this.onSpark,
    required this.sparkLabel,
  });

  final CandidatePrompt prompt;
  final int style;
  final VoidCallback? onSpark;
  final String sparkLabel;

  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: BrandText(
            prompt.question,
            TypeScale.body.copyWith(fontWeight: FontWeight.w600),
            BrandGold.light,
          ),
        ),
        const SizedBox(height: Space.s2),
        BrandText(
          prompt.answer,
          TypeScale.displayM.copyWith(fontSize: 22, height: 1.35),
          BrandGold.ivory,
          isDisplay: true,
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: _SparkMoment(onSpark: onSpark, label: sparkLabel),
        ),
      ],
    );
    return switch (style) {
      // The dark framed card: OPAQUE charcoal (rule 27), a faint gold edge.
      0 => Container(
        padding: const EdgeInsets.fromLTRB(
          Space.s4,
          Space.s4,
          Space.s3,
          Space.s2,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [BrandGold.charcoalHigh, BrandGold.charcoal],
          ),
          borderRadius: BorderRadius.circular(Radii.object),
          border: Border.all(color: BrandGold.hairlineGold),
        ),
        child: body,
      ),
      // The gold accent line.
      2 => Container(
        padding: const EdgeInsetsDirectional.only(start: Space.s4),
        decoration: const BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: BrandGold.mid, width: 2),
          ),
        ),
        child: body,
      ),
      // Editorial: no card at all.
      _ => body,
    };
  }
}

/// THE SECRET SPARK CARD: a rose-tinted, OPAQUE panel (rule 27) with the lock, the title and one sentence, and the
/// brand's own crystal heart. The heart is PAINTED BRAND ARTWORK — never an image, thumbnail, blur, colour or anything
/// else derived from the private photo; the feed carries only a yes/no flag.
class _SecretTeaser extends StatelessWidget {
  const _SecretTeaser({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          Space.s4,
          Space.s4,
          Space.s3,
          Space.s4,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2A0F1C), Color(0xFF1A0B14), Color(0xFF120A10)],
          ),
          borderRadius: BorderRadius.circular(Radii.object),
          border: Border.all(color: BrandGold.rose.withValues(alpha: 0.45)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const ExcludeSemantics(
                        child: Icon(
                          Icons.lock_rounded,
                          size: 22,
                          color: BrandGold.brightGold,
                        ),
                      ),
                      const SizedBox(width: Space.s2),
                      Flexible(
                        child: BrandText(
                          l10n.secretTeaserTitle,
                          TypeScale.displayM.copyWith(fontSize: 22),
                          BrandGold.light,
                          isDisplay: true,
                          header: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s2),
                  BrandText(
                    l10n.secretTeaserBody(name),
                    TypeScale.body,
                    BrandGold.textSecondary,
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.s3),
            const ExcludeSemantics(
              child: SizedBox(
                width: 76,
                height: 70,
                child: CustomPaint(painter: _CrystalHeart()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The brand's crystal heart, painted: rose facets lit from the upper left, a gold rim and a small keyhole. Artwork
/// only — it carries no meaning the words beside it do not already say.
class _CrystalHeart extends CustomPainter {
  const _CrystalHeart();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final heart = Path()
      ..moveTo(w * 0.5, h * 0.96)
      ..cubicTo(w * 0.12, h * 0.70, -w * 0.02, h * 0.38, w * 0.16, h * 0.16)
      ..cubicTo(w * 0.30, -h * 0.02, w * 0.48, h * 0.06, w * 0.5, h * 0.24)
      ..cubicTo(w * 0.52, h * 0.06, w * 0.70, -h * 0.02, w * 0.84, h * 0.16)
      ..cubicTo(w * 1.02, h * 0.38, w * 0.88, h * 0.70, w * 0.5, h * 0.96)
      ..close();
    final rect = Offset.zero & s;
    // A soft rose light behind it.
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.52),
      w * 0.62,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                BrandGold.rose.withValues(alpha: 0.35),
                BrandGold.rose.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset(w * 0.5, h * 0.52),
                radius: w * 0.62,
              ),
            ),
    );
    canvas.drawPath(
      heart,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.4, -0.5),
          radius: 1.1,
          colors: [
            Color(0xFFF07AA8),
            BrandGold.rose,
            BrandGold.roseDeep,
            Color(0xFF3A0820),
          ],
          stops: [0, 0.35, 0.75, 1],
        ).createShader(rect),
    );
    // Facets: a few straight cuts, lighter on the lit side.
    canvas.save();
    canvas.clipPath(heart);
    final cut = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (final (a, b, alpha) in [
      (Offset(w * 0.5, h * 0.24), Offset(w * 0.5, h * 0.96), 0.30),
      (Offset(w * 0.16, h * 0.16), Offset(w * 0.5, h * 0.60), 0.35),
      (Offset(w * 0.84, h * 0.16), Offset(w * 0.5, h * 0.60), 0.18),
      (Offset(w * 0.04, h * 0.42), Offset(w * 0.96, h * 0.42), 0.16),
      (Offset(w * 0.30, h * 0.02), Offset(w * 0.24, h * 0.70), 0.22),
      (Offset(w * 0.70, h * 0.02), Offset(w * 0.76, h * 0.70), 0.12),
    ]) {
      canvas.drawLine(
        a,
        b,
        cut..color = BrandGold.highlight.withValues(alpha: alpha),
      );
    }
    // The upper-left highlight plane.
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.16, h * 0.16)
        ..lineTo(w * 0.36, h * 0.10)
        ..lineTo(w * 0.30, h * 0.40)
        ..close(),
      Paint()..color = BrandGold.highlight.withValues(alpha: 0.22),
    );
    canvas.restore();
    // The gold rim.
    canvas.drawPath(
      heart,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BrandGold.highlight, BrandGold.mid, BrandGold.dark],
        ).createShader(rect),
    );
    // A small keyhole: the photo is kept, by choice.
    final k = Offset(w * 0.5, h * 0.50);
    final ink = Paint()..color = const Color(0xFF2A0716);
    canvas.drawCircle(k, w * 0.065, ink);
    canvas.drawPath(
      Path()
        ..moveTo(k.dx - w * 0.04, k.dy + h * 0.02)
        ..lineTo(k.dx + w * 0.04, k.dy + h * 0.02)
        ..lineTo(k.dx + w * 0.025, k.dy + h * 0.17)
        ..lineTo(k.dx - w * 0.025, k.dy + h * 0.17)
        ..close(),
      ink,
    );
  }

  @override
  bool shouldRepaint(_CrystalHeart old) => false;
}

/// The Chemistry Invitation, once, at the end of the story — a gold-edged card with the game mark, "Start with a game,
/// {name}", the four approved steps (owner, 2026-12-09: compact, no arrows) and the existing invite-to-play decision.
/// Chat is the LAST step, never the first (rules 16, 78).
class _Invitation extends StatelessWidget {
  const _Invitation({required this.name, required this.onInvite});

  final String name;
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final steps = [
      l10n.storyFlowBothSpark,
      l10n.storyFlowPlay,
      l10n.storyFlowKeepTalking,
      l10n.storyFlowChat,
    ];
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
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: ExcludeSemantics(
              child: Icon(
                Icons.sports_esports_rounded,
                size: 30,
                color: BrandGold.brightGold,
              ),
            ),
          ),
          const SizedBox(height: Space.s2),
          BrandText(
            l10n.sparkInviteTitle(name),
            TypeScale.displayM,
            BrandGold.ivory,
            isDisplay: true,
            header: true,
          ),
          const SizedBox(height: Space.s4),
          // The four steps, compact: a small gold numeral and the step, one per line.
          for (var k = 0; k < steps.length; k++)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    child: ExcludeSemantics(
                      child: BrandText(
                        '${k + 1}',
                        TypeScale.body.copyWith(fontWeight: FontWeight.w600),
                        BrandGold.mid,
                      ),
                    ),
                  ),
                  Expanded(
                    child: BrandText(
                      steps[k],
                      TypeScale.body,
                      k == steps.length - 1
                          ? BrandGold.light
                          : BrandGold.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: Space.s4),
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
  const PersonPhoto({
    required this.url,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    super.key,
  });

  final String url;
  final BoxFit fit;

  /// Where a cover crop keeps its weight. No focal-point data exists, so a portrait favours its upper part, where a
  /// face usually is — never a guess about the person.
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Image(
    image: ResizeImage(
      NetworkImage(url),
      width: 1080,
      policy: ResizeImagePolicy.fit,
    ),
    fit: fit,
    alignment: alignment,
    excludeFromSemantics: true,
    gaplessPlayback: true,
    // DISCOVER LANDING (2026-12-06): a link that fails shows the dark faceted silhouette, never a grey block.
    errorBuilder: (context, _, _) => const PhotoUnavailable(),
    frameBuilder: (context, child, frame, sync) =>
        // CHEMISTRY FIELD (2026-12-06): a photo still arriving is a dark skeleton, never a bright block.
        sync || frame != null ? child : const PhotoSkeleton(),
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
      // CHEMISTRY FIELD (2026-12-06): the controls stand IN the scene — the aurora continues behind them, deepened
      // toward the bottom so the two buttons keep their contrast — never on a separate black band.
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00070708), Color(0xB3070708)],
        ),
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
            label: l10n.discoverPassProfile,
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

  static const size = 60.0;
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
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              // Metallic champagne to gold, lit from above — never a flat, bright, casino yellow.
              gradient: gold ? BrandGold.buttonGradient : null,
              color: gold ? null : BrandGold.card,
              border: gold ? null : Border.all(color: BrandGold.ring),
            ),
            child: Icon(
              glyph,
              size: size * 0.43,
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
  const DiscoverEmpty({
    required this.onAdjustPreferences,
    this.onRetry,
    super.key,
  });

  final VoidCallback onAdjustPreferences;

  /// Looks again with the SAME preferences — never widens anything without the person's say.
  final VoidCallback? onRetry;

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
              if (onRetry != null) ...[
                const SizedBox(height: Space.s3),
                Pill(
                  label: l10n.errorRetry,
                  onPressed: onRetry!,
                  emphasis: PillEmphasis.outlined,
                ),
              ],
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

// ================================================================ DISCOVER LANDING (owner's brief, 2026-12-06)

/// THE FIRST IMPRESSION: the Discover landing for ONE person. The editorial title and Filters, the Chemistry Trail
/// (chapter 1 of the person's story), ONE tall hero card that opens the story, and Pass and Spark below it — never over
/// the photograph. No deck, no stack, no swipe. A Spark is an expression of interest: it never opens chat (rules 16, 78).
///
/// The same frame holds the loading skeleton ([DiscoverLoading]), so nothing moves when the person arrives.
class _FirstImpression extends StatelessWidget {
  const _FirstImpression({
    required this.card,
    required this.actions,
    this.onFilters,
  });

  final Widget card;
  final Widget actions;
  final VoidCallback? onFilters;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final compact =
        MediaQuery.sizeOf(context).width < 380 ||
        MediaQuery.textScalerOf(context).scale(14) / 14 > 1.3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LandingHeader(onFilters: onFilters, compact: compact),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Layout.gutter,
              Space.s2,
              Layout.gutter,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Chapter(1, l10n.storyChapterFirst),
                const SizedBox(height: Space.s3),
                Expanded(child: _CardBox(card: card)),
              ],
            ),
          ),
        ),
        actions,
      ],
    );
  }
}

/// "Discover" in warm ivory editorial serif, and the Filters capsule. No card around either.
class _LandingHeader extends StatelessWidget {
  const _LandingHeader({required this.onFilters, required this.compact});

  final VoidCallback? onFilters;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Layout.gutter,
        Space.s3,
        Layout.gutter,
        Space.s2,
      ),
      child: Row(
        children: [
          Expanded(
            child: BrandText(
              l10n.tabDiscover,
              compact ? TypeScale.displayL : TypeScale.displayXl,
              BrandGold.ivory,
              isDisplay: true,
              header: true,
              maxLines: 1,
            ),
          ),
          if (onFilters != null)
            Semantics(
              container: true,
              button: true,
              label: l10n.discoverFilters,
              excludeSemantics: true,
              child: BrandTap(
                radius: const BorderRadius.all(Radius.circular(28)),
                onTap: onFilters,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.symmetric(horizontal: Space.s5),
                  decoration: const ShapeDecoration(
                    color: BrandGold.card,
                    shape: StadiumBorder(
                      side: BorderSide(color: BrandGold.hairlineGold),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.tune, size: 20, color: BrandGold.light),
                      const SizedBox(width: Space.s2),
                      BrandText(
                        l10n.discoverFilters,
                        TypeScale.body,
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

/// Sizes the hero: a tall portrait (about 0.68 wide to 1 high) that fills what the screen has and never more, with a
/// thin line of gold light where it meets the actions — light, never a drop shadow.
class _CardBox extends StatelessWidget {
  const _CardBox({required this.card});

  final Widget card;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final room = box.maxHeight - Space.s3;
      final width = box.maxWidth.clamp(0.0, room * 0.8);
      // A tall portrait: as tall as the screen allows, up to about 0.6 wide to 1 high.
      final height = room.clamp(0.0, width / 0.6);
      return Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: width,
          height: height + Space.s3,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: Space.s6,
                right: Space.s6,
                bottom: Space.s1,
                height: 2,
                child: const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0x00F0C94A),
                          BrandGold.brightGold,
                          Color(0x00F0C94A),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: height,
                child: card,
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// The loading card: the hero's shape in charcoal, a faceted texture and a slow champagne shimmer, with quiet blocks
/// where the name, the distance and three interests will stand. Still under reduced motion.
class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  @override
  Widget build(BuildContext context) {
    Widget block(double w, double h, {double r = 8}) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: BrandGold.champagneSolid.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(r),
      ),
    );
    return ExcludeSemantics(
      child: Container(
        foregroundDecoration: const BoxDecoration(
          borderRadius: _heroRadius,
          border: Border.fromBorderSide(BorderSide(color: BrandGold.cardEdge)),
        ),
        child: ClipRRect(
          borderRadius: _heroRadius,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const PhotoSkeleton(),
              Positioned(
                left: Space.s5,
                right: Space.s5,
                bottom: Space.s5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    block(170, 30),
                    const SizedBox(height: Space.s3),
                    block(120, 14),
                    const SizedBox(height: Space.s4),
                    Wrap(
                      spacing: Space.s2,
                      runSpacing: Space.s2,
                      children: [
                        block(64, 30, r: 15),
                        block(84, 30, r: 15),
                        block(72, 30, r: 15),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The height Pass and Spark take, kept while loading so nothing jumps when the person arrives.
const _heroRadius = BorderRadius.all(Radius.circular(30));

const _actionsHeight = 88.0 + Space.s3 * 2;

/// DISCOVER — LOADING: the landing's own frame with the trail in place and the skeleton card where the person will
/// stand. No spinner: we cannot know how long the feed will take.
class DiscoverLoading extends StatelessWidget {
  const DiscoverLoading({this.onFilters, super.key});

  final VoidCallback? onFilters;

  @override
  Widget build(BuildContext context) => SurfaceScope(
    surface: Surface.resolve(
      surfaceClass: SurfaceClass.gallery,
      systemBrightness: Brightness.dark,
    ),
    child: Material(
      type: MaterialType.transparency,
      child: ColoredBox(
        color: BrandGold.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const TwinninChemistryBackground(
              variant: ChemistryVariant.discover,
            ),
            SafeArea(
              bottom: false,
              child: _FirstImpression(
                onFilters: onFilters,
                card: const _SkeletonCard(),
                actions: const SizedBox(height: _actionsHeight),
              ),
            ),
          ],
        ),
      ),
    ),
  );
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

/// DS-01 Discover — the feed could not load: a compact panel and Try again.
class DiscoverError extends StatelessWidget {
  const DiscoverError({
    required this.failure,
    required this.onRetry,
    super.key,
  });

  final DomainFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    final (headline, body) = switch (failure.kind) {
      FailureKind.offline => (l10n.errorOfflineHeadline, l10n.errorOfflineBody),
      FailureKind.unavailable => (
        l10n.errorUnavailableHeadline,
        l10n.errorUnavailableBody,
      ),
      FailureKind.rejected || FailureKind.unauthenticated => (
        l10n.errorRejectedHeadline,
        l10n.errorRejectedBody,
      ),
    };

    // DISCOVER LANDING (2026-12-06): a compact, OPAQUE charcoal panel over the aurora (rule 27) with a muted-gold
    // glyph and the approved wording — never raw error text, a server code or an identifier.
    return PillAccentScope(
      screenName: 'DS-01 Discover error',
      child: ContentColumn(
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(Space.s6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [BrandGold.charcoalHigh, BrandGold.charcoal],
              ),
              borderRadius: BorderRadius.circular(Radii.object),
              border: Border.all(color: BrandGold.cardEdge),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    failure.kind == FailureKind.offline
                        ? Icons.wifi_off_rounded
                        : Icons.cloud_off_outlined,
                    size: 32,
                    color: BrandGold.mid,
                  ),
                ),
                const SizedBox(height: Space.s4),
                TwinninText.displayM(headline, align: TextAlign.center),
                const SizedBox(height: Space.s3),
                TwinninText.body(
                  body,
                  ink: InkLevel.mid,
                  align: TextAlign.center,
                ),
                const SizedBox(height: Space.s6),
                Pill(
                  label: l10n.errorRetry,
                  onPressed: onRetry,
                  emphasis: PillEmphasis.filled,
                  expand: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// CR-079 — AT A GLANCE: ONLY the About You values this person chose to show (the server sends nothing else), as
/// compact text-first chips in natural words ("Non-smoker", "No children"). System icons only for standardized facts.
/// Never a hidden value, "Not set", "Private", "Matching only", a date of birth or "Interested in". The highest-signal
/// facts first and at most [cap] of them — never every field; omitted entirely when nothing is shown.
class _AtAGlance extends StatelessWidget {
  const _AtAGlance({required this.candidate});

  final Candidate candidate;

  static const cap = 10;

  /// The shown facts, highest signal first: what they are looking for and how, lifestyle, family, work and languages,
  /// then identity and the rest.
  static List<(IconData?, String)> facts(BuildContext context, Candidate c) {
    final l10n = L10n.of(context);
    final locale = Localizations.localeOf(context);
    final d = c.details;
    String? text(String k) => d[k] is String ? d[k] as String : null;
    List<String> list(String k) =>
        d[k] is List ? [for (final v in d[k] as List) '$v'] : const [];
    String? own(String key) {
      final code = text(key);
      if (code == null) return null;
      return code == 'self_describe'
          ? (text('${key}_self') ?? optionLabel(l10n, key, code))
          : optionLabel(l10n, key, code);
    }

    // A phrase that reads alone; empty (an unknown code) falls back to "Field: value".
    String? phrase(String key, String Function(String) say) {
      final code = text(key);
      if (code == null) return null;
      final p = say(code);
      return p.isNotEmpty
          ? p
          : l10n.glanceFieldValue(detailLabel(l10n, key), own(key)!);
    }

    final out = <(IconData?, String)>[];
    void add(IconData? icon, String? value) {
      if (value != null && value.trim().isNotEmpty) out.add((icon, value));
    }

    add(Icons.favorite_border_rounded, own('intent'));
    add(null, own('relationship_style'));
    // The icon follows the answer: a no-smoking mark only for someone who does not smoke.
    add(
      text('smoking') == 'never'
          ? Icons.smoke_free_rounded
          : Icons.smoking_rooms_outlined,
      phrase('smoking', l10n.glanceSmoking),
    );
    add(Icons.local_bar_outlined, phrase('drinking', l10n.glanceDrinking));
    add(Icons.child_care_rounded, phrase('children', l10n.glanceChildren));
    add(null, phrase('family_plans', l10n.glanceFamilyPlans));
    add(Icons.work_outline_rounded, text('occupation'));
    final languages = list('languages');
    add(
      Icons.translate_rounded,
      languages.isEmpty
          ? null
          : [
              for (final l in languages) optionLabel(l10n, 'languages', l),
            ].join(' + '),
    );
    add(null, own('pronouns'));
    final gender = text('gender');
    add(
      null,
      gender == null
          ? null
          : (gender == 'self_describe'
                ? text('gender_self')
                : identityLabel(l10n, gender)),
    );
    if (d['trans'] == true) add(null, l10n.glanceTrans);
    final cm = d['height_cm'];
    add(
      Icons.straighten_rounded,
      cm is int ? heightLabel(l10n, cm, locale) : null,
    );
    add(Icons.school_outlined, own('education'));
    add(Icons.home_outlined, text('hometown'));
    add(Icons.eco_outlined, phrase('cannabis', l10n.glanceCannabis));
    add(null, own('orientation'));
    add(null, own('religion'));
    final ethnicity = list('ethnicity');
    add(
      null,
      ethnicity.isEmpty
          ? null
          : [
              for (final e in ethnicity)
                e == 'self_describe'
                    ? (text('ethnicity_self') ??
                          optionLabel(l10n, 'ethnicity', e))
                    : optionLabel(l10n, 'ethnicity', e),
            ].join(', '),
    );
    return out.take(cap).toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final shown = facts(context, candidate);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: BrandText(
            l10n.glanceTitle.toUpperCase(),
            TypeScale.label.copyWith(
              letterSpacing: 1.4,
              fontWeight: FontWeight.w600,
            ),
            BrandGold.light,
          ),
        ),
        const SizedBox(height: Space.s3),
        Wrap(
          spacing: Space.s2,
          runSpacing: Space.s2,
          children: [
            if (candidate.age > 0)
              _GlanceChip(icon: null, label: '${candidate.age}'),
            for (final (icon, label) in shown)
              _GlanceChip(icon: icon, label: label),
          ],
        ),
      ],
    );
  }
}

class _GlanceChip extends StatelessWidget {
  const _GlanceChip({required this.icon, required this.label});

  final IconData? icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: Space.s3,
      vertical: Space.s2,
    ),
    decoration: const ShapeDecoration(
      color: BrandGold.card,
      shape: StadiumBorder(side: BorderSide(color: BrandGold.hairlineGold)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          ExcludeSemantics(child: Icon(icon, size: 16, color: BrandGold.light)),
          const SizedBox(width: Space.s1),
        ],
        Flexible(
          child: BrandText(label, TypeScale.body, BrandGold.textPrimary),
        ),
      ],
    ),
  );
}

/// 0137: what a request needs, while the SERVER says the profile essentials are not complete.
class RequestGate {
  const RequestGate({required this.missing, required this.onComplete});

  /// The essentials still to add, already named ("Looking for"), or null when the server did not say which.
  final String? missing;

  /// Opens the person's own profile editor.
  final VoidCallback onComplete;
}

/// FINISH YOUR PROFILE ESSENTIALS FIRST. Opaque charcoal with a thin gold edge, like the Spark sheet (rule 27): what a
/// Spark or Game Now needs, what is still missing, "Complete my profile" and "Not now". Never a warning colour — an
/// unfinished profile is not a failure.
class EssentialsGateSheet extends StatelessWidget {
  const EssentialsGateSheet({
    required this.missing,
    required this.onComplete,
    required this.onLater,
    super.key,
  });

  final String? missing;
  final VoidCallback onComplete;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Container(
      key: const ValueKey('essentials-gate'),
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
              BrandText(
                l10n.essentialsGateTitle,
                TypeScale.displayM,
                BrandGold.headlineIvory,
                isDisplay: true,
                header: true,
              ),
              const SizedBox(height: Space.s2),
              BrandText(
                l10n.essentialsGateBody,
                TypeScale.body,
                BrandGold.textSecondary,
              ),
              if (missing != null) ...[
                const SizedBox(height: Space.s2),
                BrandText(
                  l10n.profileEssentialsMissing(missing!),
                  TypeScale.body.copyWith(fontWeight: FontWeight.w600),
                  BrandGold.light,
                ),
              ],
              const SizedBox(height: Space.s5),
              BrandButton(
                key: const ValueKey('essentials-gate-complete'),
                label: l10n.essentialsGateAction,
                onPressed: onComplete,
              ),
              const SizedBox(height: Space.s2),
              BrandButton(
                label: l10n.essentialsGateLater,
                kind: BrandButtonKind.outline,
                onPressed: onLater,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
