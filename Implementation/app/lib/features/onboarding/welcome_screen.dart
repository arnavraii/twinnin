/// ON-02 — Welcome. CR-065 (product owner, 2026-11-27): Screen 1 of the premium black-and-metallic-gold identity.
///
/// CR-065 amends, for THIS screen only, M3 board `C1-Welcome` and rules 21/22 (near-black outside Theatre; a black
/// ground with an accent-filled button). The colours are [BrandGold] (an M2 addendum taken from the owner's reference
/// project). F5 stays rejected (rule 20): this screen is never removed. **CR-069 (owner, 2026-12-02)** removed the
/// sub-headline, which was the only line naming games: the screen no longer states the game differentiator before
/// signup — an owner decision, recorded, not an oversight.
///
/// THREE LAYERS, never one picture (the owner's spec §3):
///   1. [_Backdrop] — the background image. A solid black placeholder until the owner approves standalone artwork;
///      the artwork drops in as [WelcomeScreen.backdrop] and is cropped with `BoxFit.cover`, never distorted.
///   2. an optional dark contrast overlay ([WelcomeScreen.overlayOpacity], 0 today);
///   3. the Flutter foreground: badge, logo slot, wordmark, tagline, actions, legal footer. No text, button or logo
///      is ever part of the image.
///
/// THE LOGO is a reserved SLOT ([WelcomeScreen.logo]); nothing here draws or redraws a logo. Final logo, splash and
/// store assets stay blocked pending trademark clearance (D-M2-37).
///
/// THE LEGAL FOOTER appears ONLY when both the Terms and the Privacy destinations are configured ([LegalLinks]):
/// product-owner decision 2026-11-27 — no one is asked to agree to documents that do not exist. Each link is its own
/// tap target and opens the external browser through [LinkLauncher].
library;

import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

import '../../config/legal_links.dart';
import '../../design/components/brand_gold.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/external_link.dart';
import '../../domain/url_launcher_links.dart';
import '../../l10n/app_localizations.dart';

class WelcomeScreen extends StatelessWidget {
  WelcomeScreen({
    required this.onContinue,
    required this.onSignIn,
    this.logo,
    this.backdrop,
    this.overlayOpacity = 0,
    ExternalLink? terms,
    ExternalLink? privacy,
    LinkLauncher? launcher,
    super.key,
  }) : terms = terms ?? LegalLinks.terms,
       privacy = privacy ?? LegalLinks.privacy,
       launcher = launcher ?? const UrlLauncherLinks();

  /// "Create an account" — the existing registration entry point (jurisdiction first, D-UX-02 / CR-042).
  final VoidCallback onContinue;

  /// "I already have an account" — the existing sign-in entry point.
  final VoidCallback onSignIn;

  /// The official logo, when it exists. Null shows the reserved, empty slot.
  final Widget? logo;

  /// The approved standalone background artwork, when it exists. Null is solid black.
  final ImageProvider? backdrop;

  /// The owner's Welcome artwork (2026-12-02), `assets/images/backgrounds/welcome.png`. The router passes it; a test
  /// that builds the screen without it gets solid black.
  static const artwork = AssetImage('assets/images/backgrounds/welcome.png');

  /// The owner's logo (2026-12-03), from `assets/images/app_icon/`, resized to `assets/images/logo/twinnin_logo.png`.
  /// A DEV working asset: the FINAL logo, splash and store assets stay blocked pending trademark clearance (D-M2-37).
  static const logoAsset = AssetImage('assets/images/logo/twinnin_logo.png');

  /// The optional dark contrast overlay over the artwork (0 = none).
  final double overlayOpacity;

  final ExternalLink? terms;
  final ExternalLink? privacy;
  final LinkLauncher launcher;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final legal = terms != null && privacy != null;
    final art = backdrop != null;

    // BrandFrame: light status-bar icons, a text-style root, and the three layers (backdrop, overlay, foreground).
    return BrandFrame(
      backdrop: backdrop,
      // CHEMISTRY THEATRE (2026-12-05): two paths about to meet — painted, replaceable by approved artwork.
      scene: art ? null : TheatreScene.paths,
      overlayOpacity: overlayOpacity,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: Space.s6),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: Space.s4),
                  Align(
                    alignment: Alignment.topRight,
                    child: _AdultsBadge(l10n.welcomeAdultsBadge),
                  ),
                  // WITH ARTWORK the picture owns the upper half: the empty logo ring is left out (a ring drawn over
                  // the artwork's subject reads as a target), and the wordmark sits with the headline in the darker,
                  // scrimmed lower half. The real logo, once it exists, still shows.
                  Spacer(flex: art ? 7 : 2),
                  if (!art || logo != null) ...[
                    Center(
                      child: _LogoSlot(logo: logo, label: l10n.appName),
                    ),
                    const SizedBox(height: Space.s4),
                  ],
                  _Wordmark(l10n.appName),
                  if (art)
                    const SizedBox(height: Space.s5)
                  else
                    const Spacer(flex: 2),
                  _Headline(
                    less: l10n.welcomeHeadlineLess,
                    more: l10n.welcomeHeadlineMore,
                  ),
                  // CR-076 (Chemistry Theatre, owner 2026-12-05) brings back ONE supporting line, superseding
                  // CR-069's removal: "Meet through games, discover your chemistry, and connect when it feels right."
                  const SizedBox(height: Space.s4),
                  BrandText(
                    l10n.welcomeSupporting,
                    TypeScale.body,
                    BrandGold.textSecondary,
                    align: TextAlign.center,
                  ),
                  Spacer(flex: art ? 2 : 3),
                  BrandButton(
                    label: l10n.welcomeCreateAccount,
                    onPressed: onContinue,
                  ),
                  const SizedBox(height: Space.s3),
                  BrandButton(
                    label: l10n.welcomeSignIn,
                    onPressed: onSignIn,
                    kind: BrandButtonKind.outline,
                  ),
                  if (legal) ...[
                    const SizedBox(height: Space.s5),
                    _LegalFooter(
                      terms: terms!,
                      privacy: privacy!,
                      launcher: launcher,
                    ),
                  ],
                  const SizedBox(height: Space.s5),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdultsBadge extends StatelessWidget {
  const _AdultsBadge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: Space.s3,
      vertical: Space.s1,
    ),
    decoration: ShapeDecoration(
      shape: const StadiumBorder(side: BorderSide(color: BrandGold.edge)),
    ),
    child: BrandText(text, TypeScale.caption, BrandGold.light),
  );
}

/// The RESERVED logo slot. Empty until the official asset is supplied; never a drawn or generated logo.
class _LogoSlot extends StatelessWidget {
  const _LogoSlot({required this.logo, required this.label});

  final Widget? logo;
  final String label;

  static const size = 112.0;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: logo != null
        ? Semantics(label: label, image: true, child: logo)
        : ExcludeSemantics(
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: const CircleBorder(
                  side: BorderSide(color: BrandGold.edge, width: 1.5),
                ),
              ),
            ),
          ),
  );
}

/// "Less Swiping. / More Sparking." (owner spec, 2026-12-02). Native text, never part of the image: line 1 upright in
/// soft ivory; line 2 italic in the champagne-gold gradient with a faint warm glow beneath it (a blurred copy, not a
/// shadow on the UI). 34-42 logical px by screen width, then scaled with the person's text size (up to 2x) and allowed
/// to wrap, so nothing clips. One heading for screen readers. No underline, no heavy shadow, no animation.
class _Headline extends StatelessWidget {
  const _Headline({required this.less, required this.more});

  final String less;
  final String more;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final base = (width * 0.095).clamp(34.0, 42.0);
    final size = MediaQuery.textScalerOf(
      context,
    ).scale(base).clamp(base, base * DynamicType.maxScale);
    TextStyle style(Color colour, {bool italic = false}) => TextStyle(
      fontFamily: Families.headline,
      fontSize: size,
      height: 1.12,
      letterSpacing: -0.75,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      fontVariations: const [
        FontVariation('opsz', 72),
        FontVariation('wght', 600),
      ],
      color: colour,
    );
    Text line(String text, TextStyle s) => Text(
      text,
      textAlign: TextAlign.center,
      textScaler: TextScaler.noScaling,
      style: s,
    );

    return Semantics(
      header: true,
      label: '$less $more',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line(less, style(BrandGold.headlineIvory)),
          Stack(
            alignment: Alignment.center,
            children: [
              ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: line(more, style(BrandGold.champagneGlow, italic: true)),
              ),
              ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: BrandGold.champagne.createShader,
                child: line(more, style(BrandGold.mid, italic: true)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Twinnin" in metallic gold: the sheen gradient masked onto the type.
class _Wordmark extends StatelessWidget {
  const _Wordmark(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (bounds) => BrandGold.sheen.createShader(bounds),
    child: BrandText(
      text,
      TypeScale.displayL,
      BrandGold.mid,
      align: TextAlign.center,
      isDisplay: true,
    ),
  );
}

/// "By continuing, you agree to our {terms} and acknowledge our {privacy}." The two names are separate tap targets,
/// each at least 48 dp tall. Shown only when both destinations are configured.
class _LegalFooter extends StatelessWidget {
  const _LegalFooter({
    required this.terms,
    required this.privacy,
    required this.launcher,
  });

  final ExternalLink terms;
  final ExternalLink privacy;
  final LinkLauncher launcher;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    const t = '\u0001', p = '\u0002';
    final sentence = l10n.welcomeLegal(t, p);
    final base = DynamicType.resolve(
      TypeScale.caption.copyWith(color: BrandGold.textSecondary),
      scaler: MediaQuery.textScalerOf(context),
    );
    final link = base.copyWith(
      color: BrandGold.light,
      decoration: TextDecoration.underline,
    );
    final spans = <InlineSpan>[];
    var rest = sentence;
    while (rest.isNotEmpty) {
      final i = rest.indexOf(RegExp('[$t$p]'));
      if (i < 0) {
        spans.add(TextSpan(text: rest));
        break;
      }
      if (i > 0) spans.add(TextSpan(text: rest.substring(0, i)));
      final isTerms = rest[i] == t;
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _LegalLink(
            text: isTerms ? l10n.welcomeTerms : l10n.welcomePrivacy,
            style: link,
            onTap: () => launcher.open(isTerms ? terms : privacy),
          ),
        ),
      );
      rest = rest.substring(i + 1);
    }
    return Text.rich(
      TextSpan(style: base, children: spans),
      textAlign: TextAlign.center,
      textScaler: TextScaler.noScaling,
    );
  }
}

class _LegalLink extends StatelessWidget {
  const _LegalLink({
    required this.text,
    required this.style,
    required this.onTap,
  });

  final String text;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Center(
          widthFactor: 1,
          child: Text(text, style: style, textScaler: TextScaler.noScaling),
        ),
      ),
    ),
  );
}
