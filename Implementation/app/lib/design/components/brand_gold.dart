/// CR-065 — the shared building blocks of the black-and-metallic-gold identity (Screen 1 Welcome, Screen 2 country).
///
/// One implementation of each, so every screen that adopts the identity (each only on the owner's approval) gets the
/// same text handling, the same buttons, the same back control and the same replaceable background layer. Colours come
/// only from [BrandGold].
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../tokens/colours.dart';
import '../tokens/space.dart';
import '../tokens/typography.dart';
import 'chemistry_background.dart';
import 'theatre_backdrop.dart';

export 'chemistry_background.dart'
    show
        ChemistryLink,
        ChemistryVariant,
        PhotoSkeleton,
        PhotoUnavailable,
        TwinninChemistryBackground;
export 'theatre_backdrop.dart' show TheatreBackdrop, TheatreScene;

/// The page frame: light status-bar icons, a text-style root (without one Flutter draws its debug underline), and the
/// THREE LAYERS — the background image (solid black until approved artwork exists, cropped with `BoxFit.cover`, never
/// distorted), an optional dark overlay, and the foreground. No text, button or logo is ever part of the image.
class BrandFrame extends StatelessWidget {
  const BrandFrame({
    required this.child,
    this.backdrop,
    this.overlayOpacity = 0,
    this.waves = false,
    this.scene,
    this.sceneLit = 0,
    this.field,
    this.fieldProgress = 0,
    super.key,
  });

  /// CHEMISTRY FIELD (2026-12-06): the living atmosphere beneath the scene ([TwinninChemistryBackground]). The scene's
  /// own ground then steps aside so the field shows through. Null keeps the scene alone.
  final ChemistryVariant? field;

  /// [ChemistryVariant.onboarding] only: how far along the path the person is (0..1).
  final double fieldProgress;

  /// [TheatreScene.points] only: how many points are lit.
  final int sceneLit;

  /// CHEMISTRY THEATRE (2026-12-05): the painted backdrop this screen stands on. Background only — never text, a
  /// control or data (spec §2.4). Null keeps the plain black.
  final TheatreScene? scene;

  final Widget child;
  final ImageProvider? backdrop;
  final double overlayOpacity;

  /// The ruby waves along the top and bottom (owner's onboarding mockups, 2026-12-03). Painted, never an image.
  final bool waves;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: DefaultTextStyle(
      style: const TextStyle(decoration: TextDecoration.none),
      child: ColoredBox(
        color: BrandGold.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (field != null)
              TwinninChemistryBackground(
                variant: field!,
                progress: fieldProgress,
              ),
            if (scene != null)
              TheatreBackdrop(scene!, lit: sceneLit, opaque: field == null),
            if (backdrop != null)
              Image(
                image: backdrop!,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                excludeFromSemantics: true,
              ),
            // Over ARTWORK, a scrim that darkens toward the bottom, where the headline and the buttons sit: text over
            // an image always sits on a dark layer (rule 26), so the copy stays readable whatever the picture holds.
            if (backdrop != null)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, 0.3, 0.55, 1],
                    colors: [
                      Color(0x66000000),
                      Color(0x00000000),
                      Color(0x99000000),
                      Color(0xEB000000),
                    ],
                  ),
                ),
              ),
            if (waves)
              // Its own layer, painted once: content scrolling above never repaints it.
              const RepaintBoundary(
                child: ExcludeSemantics(
                  child: CustomPaint(painter: _RubyWaves()),
                ),
              ),
            if (overlayOpacity > 0)
              ColoredBox(
                color: BrandGold.black.withValues(
                  alpha: overlayOpacity.clamp(0.0, 1.0),
                ),
              ),
            SafeArea(child: child),
          ],
        ),
      ),
    ),
  );
}

/// Text in a [BrandGold] colour, with the same dynamic-type handling as `TwinninText`.
class BrandText extends StatelessWidget {
  const BrandText(
    this.data,
    this.style,
    this.colour, {
    this.align,
    this.isDisplay = false,
    this.header = false,
    this.maxLines,
    super.key,
  });

  final String data;
  final TextStyle style;
  final Color colour;
  final TextAlign? align;
  final bool isDisplay;
  final bool header;

  /// Where set, the text ends in an ellipsis past this many lines (a preview, never a primary label).
  final int? maxLines;

  @override
  Widget build(BuildContext context) => Semantics(
    header: header,
    child: Text(
      data,
      textAlign: align,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      textScaler: TextScaler.noScaling,
      style: DynamicType.resolve(
        style.copyWith(color: colour),
        scaler: MediaQuery.textScalerOf(context),
        isDisplay: isDisplay,
      ),
    ),
  );
}

/// A tap target that is also KEYBOARD accessible (CR-065, location step): focusable with Tab, activated with Enter or
/// Space (the app's default shortcuts map both to [ActivateIntent]), and showing a gold focus ring only when the
/// keyboard put focus there. Null [onTap] makes it neither tappable nor focusable.
class BrandTap extends StatefulWidget {
  const BrandTap({
    required this.child,
    required this.onTap,
    this.radius = const BorderRadius.all(Radius.circular(999)),
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius radius;

  @override
  State<BrandTap> createState() => _BrandTapState();
}

class _BrandTapState extends State<BrandTap> {
  bool _highlight = false;

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    return FocusableActionDetector(
      enabled: onTap != null,
      onShowFocusHighlight: (v) => setState(() => _highlight = v),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            onTap?.call();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: _highlight && onTap != null
              ? ShapeDecoration(
                  shape: RoundedRectangleBorder(
                    borderRadius: widget.radius,
                    side: const BorderSide(color: BrandGold.light, width: 2),
                  ),
                )
              : const BoxDecoration(),
          child: widget.child,
        ),
      ),
    );
  }
}

enum BrandButtonKind {
  gold,
  outline,

  /// A sign-in provider ("Continue with Google"): charcoal with a brighter gold edge, never filled gold — the screen's
  /// one gold fill is its main action.
  provider,
}

/// A full-width pill, 56 dp (above the 48 dp minimum, CR-031). `gold` is the screen's single accent fill — a metallic
/// gradient with near-black text; `outline` is transparent with a thin gold edge and white text. Null [onPressed]
/// disables it: dimmed, not focusable as an action, and announced as disabled.
class BrandButton extends StatelessWidget {
  const BrandButton({
    required this.label,
    required this.onPressed,
    this.kind = BrandButtonKind.gold,
    this.leading,
    this.trailing,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final BrandButtonKind kind;

  /// A mark after the label (an arrow on a step's Continue). Decorative, like [leading].
  final Widget? trailing;

  /// A mark before the label (Google's "G" on its sign-in button). Decorative: the label names the action.
  final Widget? leading;

  static const minHeight = 56.0;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final decoration = switch (kind) {
      BrandButtonKind.gold => const ShapeDecoration(
        gradient: BrandGold.buttonGradient,
        shape: StadiumBorder(),
      ),
      BrandButtonKind.outline => const ShapeDecoration(
        shape: StadiumBorder(
          side: BorderSide(color: BrandGold.edge, width: 1.2),
        ),
      ),
      // The ring is the gold gradient showing through a 1.2 dp gap around the fill (below). NO light outside the
      // ring: the glow is INSIDE it, top-left (the owner's design, 2026-12-03) — CR-065's identity, not UI elevation.
      BrandButtonKind.provider => const ShapeDecoration(
        gradient: BrandGold.providerRing,
        shape: StadiumBorder(),
      ),
    };
    final provider = kind == BrandButtonKind.provider;
    final ink = kind == BrandButtonKind.gold
        ? BrandGold.onGold
        : BrandGold.textPrimary;
    return Semantics(
      button: true,
      enabled: enabled,
      child: BrandTap(
        onTap: onPressed,
        child: Opacity(
          opacity: enabled ? 1 : 0.38,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: minHeight),
            child: DecoratedBox(
              decoration: decoration,
              child: Padding(
                padding: EdgeInsets.all(provider ? 1.2 : 0),
                child: DecoratedBox(
                  decoration: provider
                      ? const ShapeDecoration(
                          gradient: BrandGold.providerFill,
                          // The reference's faint gold inset edge.
                          shape: StadiumBorder(
                            side: BorderSide(
                              color: BrandGold.providerInset,
                              width: 0.6,
                            ),
                          ),
                        )
                      : const BoxDecoration(),
                  // The inner glow: warm light pooled against the top-left inside of the ring, clipped to the fill.
                  child: DecoratedBox(
                    decoration: provider
                        ? const ShapeDecoration(
                            gradient: BrandGold.providerInnerGlow,
                            shape: StadiumBorder(),
                          )
                        : const BoxDecoration(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: provider ? minHeight - 2.4 : 0,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.s6,
                          vertical: Space.s3,
                        ),
                        child: Center(
                          widthFactor: 1,
                          heightFactor: 1,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (leading != null) ...[
                                ExcludeSemantics(child: leading!),
                                const SizedBox(width: Space.s4),
                              ],
                              Flexible(
                                child: BrandText(
                                  label,
                                  (provider ? TypeScale.bodyL : TypeScale.label)
                                      .copyWith(fontWeight: FontWeight.w600),
                                  ink,
                                  align: TextAlign.center,
                                ),
                              ),
                              if (trailing != null) ...[
                                const SizedBox(width: Space.s3),
                                ExcludeSemantics(child: trailing!),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The back control on a black screen: a 48 dp target, a gold-edged circle, a white arrow, labelled "Back".
class BrandBack extends StatelessWidget {
  const BrandBack({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: L10n.of(context).back,
    child: BrandTap(
      onTap: onBack,
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: Container(
            width: 40,
            height: 40,
            decoration: const ShapeDecoration(
              // The owner's About You reference: a gold arrow in a brighter gold ring (CR-065).
              shape: CircleBorder(side: BorderSide(color: BrandGold.ring)),
            ),
            child: const ExcludeSemantics(
              child: Icon(Icons.arrow_back, size: 20, color: BrandGold.light),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The top of an onboarding screen in the owner's mockups (2026-12-03): the back control on the left, and the logo with
/// the gold "Twinnin" wordmark centred. The logo is the owner's DEV working asset; the final logo stays blocked pending
/// trademark clearance (D-M2-37).
class BrandLogoHeader extends StatelessWidget {
  const BrandLogoHeader({this.onBack, super.key});

  final VoidCallback? onBack;

  static const logo = AssetImage('assets/images/logo/twinnin_logo.png');

  @override
  Widget build(BuildContext context) {
    final name = L10n.of(context).appName;
    return Stack(
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: Space.s2),
              Semantics(
                label: name,
                image: true,
                child: const Image(
                  image: logo,
                  width: 96,
                  height: 96,
                  excludeFromSemantics: true,
                ),
              ),
              ExcludeSemantics(
                child: ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: BrandGold.sheen.createShader,
                  child: BrandText(
                    name,
                    TypeScale.displayL,
                    BrandGold.mid,
                    align: TextAlign.center,
                    isDisplay: true,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (onBack != null)
          Align(
            alignment: Alignment.topLeft,
            child: BrandBack(onBack: onBack!),
          ),
      ],
    );
  }
}

/// A centred display title whose LAST [goldWords] words are gold ("Where can we / reach you?"). The split is by word
/// on the approved string, so no new copy exists for it; at least the first word always stays ivory, so a short French
/// title ("Où habitez-vous?") still reads as two tones. One heading for screen readers.
class BrandTwoToneTitle extends StatelessWidget {
  const BrandTwoToneTitle(
    this.text, {
    this.goldWords = 2,
    this.breakBeforeGold = false,
    this.align = TextAlign.center,
    this.trailing,
    super.key,
  });

  final String text;
  final int goldWords;
  final TextAlign align;

  /// A decorative mark after the last word (the About You sparkle) — artwork, never an emoji (rule 29).
  final Widget? trailing;

  /// Puts the gold words on their own line ("Where can we" / "reach you?").
  final bool breakBeforeGold;

  @override
  Widget build(BuildContext context) {
    final words = text.split(' ');
    final gold = goldWords.clamp(0, words.length - 1);
    final head = words.take(words.length - gold).join(' ');
    final tail = words.skip(words.length - gold).join(' ');
    final style = DynamicType.resolve(
      TypeScale.displayL.copyWith(color: BrandGold.headlineIvory),
      scaler: MediaQuery.textScalerOf(context),
      isDisplay: true,
    );
    return Semantics(
      header: true,
      label: text,
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(
              text: tail.isEmpty
                  ? head
                  : (breakBeforeGold ? '$head\n' : '$head '),
            ),
            if (tail.isNotEmpty)
              TextSpan(
                text: tail,
                style: const TextStyle(color: BrandGold.titleGold),
              ),
            if (trailing != null)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(left: Space.s2),
                  child: trailing,
                ),
              ),
          ],
        ),
        textAlign: align,
        textScaler: TextScaler.noScaling,
      ),
    );
  }
}

/// Glowing ruby waves: a band under the header and another along the bottom. Light, not UI elevation — each curve is
/// a soft blurred stroke over a fainter body, fading into the black.
class _RubyWaves extends CustomPainter {
  const _RubyWaves();

  void _band(Canvas canvas, Size size, {required bool top}) {
    final w = size.width, h = size.height;
    // y as a fraction of the height; top band dips toward the middle, bottom band rises from the corners.
    double y(double f) => top ? h * f : h * (1 - f);
    final curves = top
        ? [
            // Each dips to its lowest under the wordmark, never through it.
            [0.0, 0.12, 0.28, 0.225, 0.66, 0.225, 1.0, 0.10],
            [0.0, 0.15, 0.32, 0.245, 0.70, 0.235, 1.0, 0.13],
            [0.0, 0.09, 0.36, 0.205, 0.72, 0.20, 1.0, 0.07],
          ]
        : [
            // Low along the bottom edge, beneath the screen's main action.
            [0.0, 0.06, 0.30, 0.0, 0.66, 0.04, 1.0, 0.09],
            [0.0, 0.035, 0.38, -0.01, 0.70, 0.02, 1.0, 0.06],
          ];
    for (var i = 0; i < curves.length; i++) {
      final c = curves[i];
      final path = Path()
        ..moveTo(w * c[0], y(c[1]))
        ..cubicTo(w * c[2], y(c[3]), w * c[4], y(c[5]), w * c[6], y(c[7]));
      // The body: a faint deep-ruby fill between the curve and the edge.
      if (i == 0) {
        final fill = Path.from(path)
          ..lineTo(w, top ? 0 : h)
          ..lineTo(0, top ? 0 : h)
          ..close();
        canvas.drawPath(
          fill,
          Paint()
            ..shader = LinearGradient(
              begin: top ? Alignment.topCenter : Alignment.bottomCenter,
              end: top ? Alignment.bottomCenter : Alignment.topCenter,
              colors: [
                BrandGold.rubyDeep.withValues(alpha: 0.0),
                BrandGold.rubyDeep.withValues(alpha: 0.35),
              ],
            ).createShader(Offset.zero & size),
        );
      }
      final alpha = i == 0 ? 0.9 : 0.45;
      // The glow: widening strokes that fade, NOT a blur. A MaskFilter blur here showed as dark-red rectangles
      // behind scrolling content on the emulator's Impeller (OpenGL ES) renderer (owner, 2026-12-03).
      for (final (width, a) in const [(14.0, 0.17), (9.0, 0.28), (5.0, 0.45)]) {
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round
            ..color = BrandGold.ruby.withValues(alpha: alpha * a),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = i == 0 ? 1.6 : 1
          ..color = BrandGold.ruby.withValues(alpha: alpha),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    _band(canvas, size, top: true);
    _band(canvas, size, top: false);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
