import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

import '../../../config/environment.dart';
import '../../../design/tokens/colours.dart';
import '../../../design/tokens/space.dart';
import '../../../design/tokens/typography.dart';

/// Where a game's backdrop art goes.
///
/// A BACKDROP IS SUPPLIED, NOT DESIGNED IN CODE (product owner, 2026-11-11).
/// Each game has its own slot — one image per game, never a shared one, because
/// composition is a renderer's identity and a single image behind all five would
/// erase the axis the four-axis test reads (rule 4, rule 79, M2 §2.6).
///
/// The slot is a path in the repository. Drop a file there, rebuild, and it is
/// the backdrop; until then the stage shows a plainly marked empty slot naming
/// the path, so an absent backdrop reads as *not supplied yet* rather than as a
/// design decision.
enum BackdropSlot {
  chemistryCards('chemistry_cards'),
  wouldYouRather('would_you_rather'),
  whoIsMoreLikely('who_is_more_likely'),
  guessMe('guess_me'),
  redGreenFlag('red_green_flag');

  const BackdropSlot(this.name);

  /// The file name under `assets/backdrops/`, without its extension.
  final String name;

  /// The exact path to drop a file at. Named in the on-screen placeholder so
  /// nobody has to find this file to know where the image goes.
  String get path => 'assets/backdrops/$name.png';
}

/// Whether the stage above this widget is carrying supplied backdrop art.
///
/// A renderer's painter reads this to step aside: its own scenery — a room, a
/// wall, an opaque far side — would sit on top of the supplied image and hide
/// it. **Only scenery steps aside.** Anything the gesture depends on (an axis,
/// a seam, a fulcrum, a light pool) is composition, not background, and is
/// painted either way; a backdrop image must never be able to take the game's
/// geometry away with it.
class GameBackdropScope extends InheritedWidget {
  const GameBackdropScope({
    required this.hasImage,
    required super.child,
    super.key,
  });

  final bool hasImage;

  /// False where there is no stage above — a widget test building a painter on
  /// its own gets the unsupplied case, which is the one that draws everything.
  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<GameBackdropScope>()
          ?.hasImage ??
      false;

  @override
  bool updateShouldNotify(GameBackdropScope old) => old.hasImage != hasImage;
}

/// The bottom-most layer of a game stage: the supplied image, or the empty slot.
///
/// The manifest is consulted rather than the image loaded optimistically: an
/// `Image.asset` on a slot with no file throws and prints a Flutter error on
/// every frame, which would make an unsupplied backdrop look like a fault.
class GameBackdrop extends StatelessWidget {
  const GameBackdrop({required this.slot, required this.child, super.key});

  final BackdropSlot slot;

  /// The rest of the stage, built inside this widget so a renderer can read
  /// [GameBackdropScope] in the same frame the image resolves.
  final Widget child;

  static Future<AssetManifest>? _manifest;

  static Future<AssetManifest> _load(BuildContext context) => _manifest ??=
      AssetManifest.loadFromAssetBundle(DefaultAssetBundle.of(context));

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AssetManifest>(
      future: _load(context),
      builder: (context, snapshot) {
        final assets = snapshot.data?.listAssets() ?? const <String>[];
        final supplied = assets.contains(slot.path);
        return Stack(
          fit: StackFit.expand,
          children: [
            if (supplied)
              Image.asset(
                slot.path,
                fit: BoxFit.cover,
                // The art is the room. An image that cannot decode must not
                // leave a white rectangle in a Theatre.
                errorBuilder: (context, _, _) => _EmptySlot(slot: slot),
              ),
            GameBackdropScope(hasImage: supplied, child: child),
            if (!supplied && snapshot.hasData) _EmptySlot(slot: slot),
          ],
        );
      },
    );
  }
}

/// The empty slot, marked plainly and quietly.
///
/// It sits ABOVE the renderer so it is visible whatever that renderer paints,
/// and it is deliberately not a designed panel: a bordered box with a camera
/// glyph would be a composition, and composing the absence of art is the work
/// this slot exists to avoid.
///
/// It carries no semantics. A screen reader describes the game, and an empty
/// art slot is not something a player is being told about.
class _EmptySlot extends StatelessWidget {
  const _EmptySlot({required this.slot});

  final BackdropSlot slot;

  @override
  Widget build(BuildContext context) {
    // THE SILHOUETTE TEST REMOVES EVERY TEXT LAYER, and this marker is a text
    // layer. Left in, it would put a sentence across the one capture whose
    // whole point is that there is no text to read (M2 §2.6).
    if (ReviewFlags.silhouette) return const SizedBox.shrink();
    // AND NOT AT ACCESSIBILITY TEXT SIZES. At 180% the prompt grows into this
    // line and the two overlap — seen on a device. Every pixel at that scale
    // belongs to the player; a note addressed to whoever is supplying the art
    // is the first thing that should give way.
    if (MediaQuery.textScalerOf(context).scale(14) > 18) {
      return const SizedBox.shrink();
    }
    return ExcludeSemantics(
      child: IgnorePointer(
        // TUCKED INTO THE TOP-LEFT, under the chrome and above the prompt.
        // Centred, it struck through the reveal's own labels in every capture
        // — a marker for whoever is supplying art should not be able to make
        // the game harder to read while the slot is empty.
        child: Align(
          alignment: const Alignment(-1, -0.80),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s6),
            child: Text(
              'Backdrop slot — ${slot.path}',
              textAlign: TextAlign.left,
              style: TypeScale.caption.copyWith(
                color: Inks.lo.of(Brightness.dark),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
