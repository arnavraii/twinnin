/// Viewing a Secret Spark someone shared with me (0127). The link was fetched a moment ago and lives 60 seconds; it is
/// never cached to disk, logged or shared. A refusal of any kind shows ONE neutral sentence — never why.
///
/// HONEST LIMITS (README §5.3): nothing here can stop a screenshot or a camera, and nothing claims to. The caption asks
/// for the respect the share was given in.
library;

import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../l10n/app_localizations.dart';

class SecretSparkViewer extends StatelessWidget {
  const SecretSparkViewer({
    required this.url,
    required this.name,
    required this.onBack,
    @visibleForTesting this.imageForTest,
    super.key,
  });

  /// TESTS ONLY: an in-memory synthetic image in place of the network link (a test cannot load one).
  final ImageProvider? imageForTest;

  /// Null when the server said no (unshared, revoked, chat closed, not approved...): one answer for all of them.
  final String? url;
  final String name;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final url = this.url;
    return Material(
      type: MaterialType.transparency,
      child: BrandFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.s2,
                Space.s2,
                Layout.gutter,
                0,
              ),
              child: Row(
                children: [
                  BrandBack(onBack: onBack),
                  const SizedBox(width: Space.s2),
                  Expanded(
                    child: BrandText(
                      l10n.secretTitle,
                      TypeScale.title,
                      BrandGold.light,
                      header: true,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(Layout.gutter),
                child: url == null
                    ? Center(
                        child: BrandText(
                          l10n.secretViewUnavailable,
                          TypeScale.bodyL,
                          BrandGold.textSecondary,
                          align: TextAlign.center,
                        ),
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(Radii.object),
                        child: Image(
                          image: imageForTest ?? NetworkImage(url),
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                          errorBuilder: (context, _, _) => Center(
                            child: BrandText(
                              l10n.secretViewUnavailable,
                              TypeScale.bodyL,
                              BrandGold.textSecondary,
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            if (url != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Layout.gutter,
                  0,
                  Layout.gutter,
                  Space.s4,
                ),
                child: BrandText(
                  l10n.secretViewerNote(name),
                  TypeScale.body,
                  BrandGold.textSecondary,
                  align: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
