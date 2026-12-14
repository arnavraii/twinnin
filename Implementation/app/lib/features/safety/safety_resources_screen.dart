/// safety_resources_screen.dart — M9-D. M0 C10 / M1 SF-06/07: safety resources for where the
/// person lives and, on a confirmed date elsewhere, where the date is.
///
/// **Class C Workshop, daylight first** (M3 luminance strategy: safety is utility, never
/// theatre — and never `ground.0`, rule 21). An editorial list: each resource is its official
/// name, what kind of help it is, and the ways to reach it as quiet controls. **The one
/// accent fill on the screen is calling the emergency number** (rule 22): the single action
/// that must be found without reading.
///
/// **Nothing here is compiled in.** Names, numbers and which jurisdictions apply all come from
/// the server's policy data; the client only renders them, keeps the last copy for offline
/// (SF-06/07: "must render offline. Non-negotiable"), and launches the dialler, messages app
/// or browser — never places a call itself.
///
/// **Not behind anything.** No purchase, no eligibility, no connection: reachable from the
/// connection's Safety section and from a confirmed date (rule 5, FDD 5.15).
library;

import 'package:flutter/widgets.dart';

import '../../app/safety_resources_controller.dart';
import '../../design/components/back.dart';
import '../../design/components/chemistry_background.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/safety_resources.dart';
import '../../l10n/app_localizations.dart';
import '../shared/choice_row.dart';

class SafetyResourcesScreen extends StatelessWidget {
  const SafetyResourcesScreen({
    required this.controller,
    required this.onBack,
    this.onRetry,
    super.key,
  });

  final SafetyResourcesController controller;
  final VoidCallback onBack;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final l10n = L10n.of(context);
      final lang = Localizations.localeOf(context).languageCode;
      final r = controller.resources;
      return TwinninScreen(
        background: const TwinninChemistryBackground(
          variant: ChemistryVariant.safety,
        ),
        surfaceClass: SurfaceClass.workshop,
        chrome: BackChrome(onBack: onBack),
        child: ContentColumn(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: Space.s4),
                TwinninText.displayL(l10n.safetyResourcesTitle),
                const SizedBox(height: Space.s2),
                TwinninText.body(l10n.safetyResourcesIntro),
                const SizedBox(height: Space.s5),
                ...switch (controller.status) {
                  ResourcesStatus.loading => [
                    TwinninText.caption(l10n.safetyResourcesLoading),
                  ],
                  ResourcesStatus.unavailable => [
                    // EVEN WITH NOTHING LOADED, the one instruction that is true everywhere.
                    TwinninText.body(l10n.safetyResourcesUnavailable),
                    if (onRetry != null) ...[
                      const SizedBox(height: Space.s3),
                      Pill(label: l10n.errorRetry, onPressed: onRetry),
                    ],
                  ],
                  _ => [
                    if (controller.savedAt != null) ...[
                      TwinninText.caption(l10n.safetyResourcesSaved),
                      const SizedBox(height: Space.s4),
                    ],
                    if (r == null || r.isEmpty)
                      TwinninText.body(l10n.safetyResourcesNone)
                    else ...[
                      if (r.date != null) ...[
                        _Group(
                          heading: l10n.safetyResourcesWhereDate(
                            r.date!.name(lang),
                          ),
                          group: r.date!,
                          controller: controller,
                          lang: lang,
                          emphasiseEmergency: true,
                        ),
                        const SizedBox(height: Space.s6),
                      ],
                      if (r.home != null)
                        _Group(
                          heading: l10n.safetyResourcesWhereHome(
                            r.home!.name(lang),
                          ),
                          group: r.home!,
                          controller: controller,
                          lang: lang,
                          emphasiseEmergency: r.date == null,
                        ),
                    ],
                  ],
                },
                if (controller.actionFailed) ...[
                  const SizedBox(height: Space.s3),
                  TwinninText.caption(l10n.safetyResourcesActionFailed),
                ],
                const SizedBox(height: Space.s5),
                TwinninText.caption(l10n.safetyResourcesNeverForYou),
                const SizedBox(height: Space.s6),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _Group extends StatelessWidget {
  const _Group({
    required this.heading,
    required this.group,
    required this.controller,
    required this.lang,
    required this.emphasiseEmergency,
  });

  final String heading;
  final ResourceGroup group;
  final SafetyResourcesController controller;
  final String lang;

  /// Only ONE group carries the screen's single accent fill: the date's when there is one,
  /// because that is where the person would be.
  final bool emphasiseEmergency;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    var filled = false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TwinninText.title(heading),
        for (final res in group.resources) ...[
          const SizedBox(height: Space.s4),
          _Resource(
            resource: res,
            lang: lang,
            controller: controller,
            fillCall:
                emphasiseEmergency &&
                    res.type == ResourceType.emergency &&
                    !filled
                ? (filled = true)
                : false,
          ),
        ],
        if (group.resources.isEmpty) ...[
          const SizedBox(height: Space.s2),
          TwinninText.body(l10n.safetyResourcesNone),
        ],
      ],
    );
  }
}

class _Resource extends StatelessWidget {
  const _Resource({
    required this.resource,
    required this.lang,
    required this.controller,
    required this.fillCall,
  });

  final SafetyResource resource;
  final String lang;
  final SafetyResourcesController controller;
  final bool fillCall;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final r = resource;
    // RULED ROWS, NOT A STACK OF PILLS (rules 33, 71): each way to reach a resource is a
    // quiet row; only the emergency call carries the screen's single accent fill.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TwinninText.body(r.name(lang)),
        TwinninText.caption(l10n.safetyResourceType(r.type.name)),
        const SizedBox(height: Space.s2),
        if (r.phone != null)
          fillCall
              ? Pill(
                  label: l10n.safetyResourceCall(r.phone!),
                  emphasis: PillEmphasis.filled,
                  onPressed: () => controller.use(r, ResourceAction.call),
                )
              : ChoiceRow(
                  title: l10n.safetyResourceCall(r.phone!),
                  onTap: () => controller.use(r, ResourceAction.call),
                ),
        if (r.sms != null)
          ChoiceRow(
            title: l10n.safetyResourceText(r.sms!),
            onTap: () => controller.use(r, ResourceAction.text),
          ),
        if (r.url != null)
          ChoiceRow(
            title: l10n.safetyResourceWeb(r.url!.host),
            onTap: () => controller.use(r, ResourceAction.web),
          ),
      ],
    );
  }
}
