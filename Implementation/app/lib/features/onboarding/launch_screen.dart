/// The opening screen (owner, 2026-12-04): the Twinnin logo with the gold "Twinnin" wordmark beneath it, exactly as on
/// the create-account screen ([BrandLogoHeader]), on the ruby-wave frame.
///
/// It is shown for at least 1.5 s (owner, 2026-12-04: a split second could not be seen), and longer only while the app
/// restores a stored session (`_resume` in main.dart, capped at 8 s). It also means a returning person no longer sees the welcome screen flash on the way to their own
/// account. Android's own launch screen before it is plain black (values-v31), because the system splash cannot place
/// text under its icon.
///
/// The logo is the owner's DEV working asset; the final logo stays blocked pending trademark clearance (D-M2-37).
library;

import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../l10n/app_localizations.dart';

class LaunchScreen extends StatelessWidget {
  const LaunchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final name = L10n.of(context).appName;
    return BrandFrame(
      scene: TheatreScene.paths, // CHEMISTRY THEATRE (2026-12-05)
      child: Center(
        child: Padding(
          // Lifted slightly above centre, where the eye lands.
          padding: const EdgeInsets.only(bottom: 48),
          child: Semantics(
            label: name,
            image: true,
            excludeSemantics: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // The same logo and gold wordmark as the create-account header (BrandLogoHeader), a step larger.
                const Image(
                  image: BrandLogoHeader.logo,
                  width: 132,
                  height: 132,
                ),
                const SizedBox(height: Space.s2),
                ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: BrandGold.sheen.createShader,
                  child: BrandText(
                    name,
                    TypeScale.displayXl,
                    BrandGold.mid,
                    align: TextAlign.center,
                    isDisplay: true,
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
