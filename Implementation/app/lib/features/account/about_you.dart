/// CR-079 (owner, 2026-12-09; Profile Details redesign 2026-12-10): ABOUT YOU — the labels, the PROFILE DETAILS panel
/// and its bottom sheets.
///
/// A compact control panel: two-column tiles (label · value · a Public/Private mark), and a tap opens a BOTTOM SHEET —
/// field → select, no page, no Save. The sheet saves when it closes, and only if something changed. Nothing here
/// decides what anyone else sees: every save goes to the server, which serves another person ONLY the values their
/// owner chose to show. Sensitive fields are offered HIDDEN until the person turns them on; "prefer not to say" can
/// never be shown.
library;

import 'package:flutter/material.dart'
    show Icons, Material, MaterialType, showModalBottomSheet;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/surface.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/profile.dart' show ProfileEssentials;
import '../../domain/profile_details.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/profile_screen.dart' show identityLabel;

// ================================================================ labels

String detailLabel(L10n l10n, String key) => switch (key) {
  'gender' => l10n.detailGender,
  'pronouns' => l10n.detailPronouns,
  'orientation' => l10n.detailOrientation,
  'interested_in' => l10n.detailInterestedIn,
  'intent' => l10n.detailIntent,
  'relationship_style' => l10n.detailRelationshipStyle,
  'children' => l10n.detailChildren,
  'family_plans' => l10n.detailFamilyPlans,
  'smoking' => l10n.detailSmoking,
  'drinking' => l10n.detailDrinking,
  'cannabis' => l10n.detailCannabis,
  'height_cm' => l10n.detailHeight,
  'occupation' => l10n.detailOccupation,
  'education' => l10n.detailEducation,
  'religion' => l10n.detailReligion,
  'ethnicity' => l10n.detailEthnicity,
  'hometown' => l10n.detailHometown,
  'languages' => l10n.detailLanguages,
  _ => key,
};

String groupLabel(L10n l10n, DetailGroup g) => switch (g) {
  DetailGroup.essentials => l10n.detailsEssentials,
  DetailGroup.relationship => l10n.detailsRelationship,
  DetailGroup.lifestyle => l10n.detailsLifestyle,
  DetailGroup.background => l10n.detailsBackground,
  DetailGroup.identity => l10n.detailsIdentity,
};

String essentialLabel(L10n l10n, Essential e) => switch (e) {
  Essential.displayName => l10n.editStoryRowName,
  Essential.age => l10n.detailAge,
  Essential.gender => l10n.detailGender,
  Essential.interestedIn => l10n.detailInterestedIn,
  Essential.lookingFor => l10n.detailIntent,
  Essential.location => l10n.detailLocation,
  Essential.height => l10n.detailHeight,
  Essential.smoking => l10n.detailSmoking,
  Essential.drinking => l10n.detailDrinking,
  Essential.cannabis => l10n.detailCannabis,
};

/// The localized label of one stored option code.
String optionLabel(L10n l10n, String key, String code) => switch (key) {
  'pronouns' => l10n.optPronouns(code),
  'orientation' => l10n.optOrientation(code),
  'intent' => l10n.optIntent(code),
  'relationship_style' => l10n.optRelationshipStyle(code),
  'children' => l10n.optChildren(code),
  'family_plans' => l10n.optFamilyPlans(code),
  'smoking' => l10n.optSmoking(code),
  'drinking' => l10n.optDrinking(code),
  'cannabis' => l10n.optCannabis(code),
  // "other" is the ICU fallback key, so the copy keys this option as `other_education`.
  'education' => l10n.optEducation(code == 'other' ? 'other_education' : code),
  'religion' => l10n.optReligion(code),
  'ethnicity' => l10n.optEthnicity(code),
  'languages' => l10n.optLanguage(code),
  'interested_in' => l10n.optInterestedIn(code),
  'gender' => identityLabel(l10n, code),
  _ => code,
};

/// Feet and inches where the person's region measures that way (the United States); centimetres everywhere else.
bool usesImperial(Locale locale) => locale.countryCode == 'US';

String heightLabel(L10n l10n, int cm, Locale locale) {
  if (!usesImperial(locale)) return l10n.detailHeightCm(cm);
  final totalInches = (cm / 2.54).round();
  return l10n.detailHeightFtIn(totalInches ~/ 12, totalInches % 12);
}

/// The value one field shows in the editor's row, or null when it is not set. A self-description is shown in the
/// person's own words.
String? detailValue(
  L10n l10n,
  DetailSpec spec,
  ProfileDetails d,
  Locale locale,
) {
  switch (spec.kind) {
    case DetailKind.height:
      final cm = d.number(spec.key);
      return cm == null ? null : heightLabel(l10n, cm, locale);
    case DetailKind.text:
      return d.text(spec.key);
    case DetailKind.multi:
      final codes = d.list(spec.key);
      if (codes.isEmpty) return null;
      return [
        for (final c in codes)
          c == 'self_describe'
              ? (d.text(spec.selfKey) ?? optionLabel(l10n, spec.key, c))
              : optionLabel(l10n, spec.key, c),
      ].join(', ');
    case DetailKind.single:
      final code = d.text(spec.key);
      if (code == null) return null;
      return code == 'self_describe'
          ? (d.text(spec.selfKey) ?? optionLabel(l10n, spec.key, code))
          : optionLabel(l10n, spec.key, code);
  }
}

// ================================================================ the panel's data

/// What the Profile Details panel and the editor's summary need: the person's own details, gender and name, and the
/// server's fact that a location cell is on file — never the cell. Null [own] means not read yet: nothing is then shown
/// as a value and nothing is counted.
class DetailsView {
  const DetailsView({
    required this.own,
    this.genderIdentity,
    this.genderSelfDescribe,
    this.displayName,
    this.hasLocation,
    this.server,
  });

  final OwnDetails? own;
  final String? genderIdentity;
  final String? genderSelfDescribe;
  final String? displayName;

  /// The readiness endpoint's `has_location` (CR-040: a fact, never the cell). Null when not read.
  final bool? hasLocation;

  /// 0137: the SERVER's own count of the essentials — the same facts that decide whether a request may be sent. When
  /// present it is used as is, so this panel and the request gate can never disagree.
  final ProfileEssentials? server;

  ProfileDetails get details => own?.details ?? const ProfileDetails();

  /// Each PROFILE ESSENTIAL and whether it is provided — null until every input is the server's (never a guess).
  /// Optional fields are never counted, so they can never make a profile read as incomplete.
  List<(Essential, bool)>? get essentials {
    final s = server;
    if (s != null) {
      return [
        (Essential.displayName, s.name),
        (Essential.age, s.age),
        (Essential.gender, s.gender),
        (Essential.interestedIn, s.interestedIn),
        (Essential.lookingFor, s.lookingFor),
        (Essential.location, s.location),
        (Essential.height, s.height),
        (Essential.smoking, s.smoking),
        (Essential.drinking, s.drinking),
        (Essential.cannabis, s.cannabis),
      ];
    }
    final o = own;
    final located = hasLocation;
    if (o == null || located == null) return null;
    return [
      (Essential.displayName, (displayName ?? '').trim().isNotEmpty),
      (Essential.age, o.age != null),
      (Essential.gender, genderIdentity != null),
      // Always answered: no category chosen is "Everyone", the engine's own convention.
      (Essential.interestedIn, true),
      (Essential.lookingFor, details.intentSet),
      (Essential.location, located),
      (Essential.height, details['height_cm'] != null),
      (Essential.smoking, details['smoking'] != null),
      (Essential.drinking, details['drinking'] != null),
      (Essential.cannabis, details['cannabis'] != null),
    ];
  }

  /// "Profile essentials 5/6", "Profile essentials complete", or null when not everything is read.
  String? essentialsLine(L10n l10n) {
    final e = essentials;
    if (e == null) return null;
    final done = e.where((x) => x.$2).length;
    return done == e.length
        ? l10n.profileEssentialsComplete
        : l10n.profileEssentialsCount(done, e.length);
  }

  /// The essentials still to add, by name ("Looking for, Approximate location"), or null when none (or not read).
  String? essentialsMissing(L10n l10n) {
    final missing = [
      for (final (e, ok) in essentials ?? const <(Essential, bool)>[])
        if (!ok) essentialLabel(l10n, e),
    ];
    return missing.isEmpty ? null : missing.join(', ');
  }

  bool get essentialsComplete =>
      essentials != null && essentials!.every((x) => x.$2);
}

/// The saves the panel can ask for. Each answers whether the SERVER saved it; gender answers null, or its refusal code.
class DetailsSavers {
  const DetailsSavers({
    required this.details,
    required this.gender,
    required this.interestedIn,
  });

  final Future<bool> Function(ProfileDetails next) details;
  final Future<String?> Function(String identity, String? selfDescribe) gender;
  final Future<bool> Function(List<String> categories) interestedIn;
}

// ================================================================ the panel

/// What a tile says about who sees the value — a word and a shape, never colour alone.
enum TileStatus {
  /// Shown on the story.
  visible,

  /// Used to decide who sees whom; never on the story.
  matchingOnly,

  /// Set, and kept off the story.
  private,

  /// Not set, and worth adding (never a warning).
  recommended,

  /// Not set; nothing to say.
  none,
}

/// How much a tile weighs: essentials carry a little more gold; sensitive optional fields stay understated.
enum TileEmphasis { essential, normal, sensitive }

/// PROFILE DETAILS — the essentials first (with their count), then "Add more about you": Relationship, Lifestyle,
/// Background and Optional identity, as compact two-column tiles. One column only where the width or the text size
/// needs it.
class ProfileDetailsScreen extends StatelessWidget {
  const ProfileDetailsScreen({
    required this.view,
    required this.save,
    required this.onBack,
    this.message,
    this.onMessage,
    super.key,
  });

  final DetailsView view;
  final DetailsSavers save;
  final VoidCallback onBack;

  /// A refusal or failure from the last sheet ("once every 90 days", "add your words"), said once at the top.
  final String? message;
  final void Function(String message)? onMessage;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final locale = Localizations.localeOf(context);
    final d = view.details;
    final own = view.own;

    Widget tile(DetailSpec spec) {
      final value = own == null ? null : detailValue(l10n, spec, d, locale);
      return DetailTile(
        key: ValueKey('tile-${spec.key}'),
        label: detailLabel(l10n, spec.key),
        value: value ?? l10n.editStoryNotSet,
        status: value == null
            ? (spec.recommended ? TileStatus.recommended : TileStatus.none)
            : (spec.requiredPublic || d.isPublic(spec.publicKey))
            ? TileStatus.visible
            : TileStatus.private,
        emphasis: spec.requiredToProvide
            ? TileEmphasis.essential
            : spec.sensitive
            ? TileEmphasis.sensitive
            : TileEmphasis.normal,
        onTap: own == null
            ? null
            : () => openDetailSheet(
                context,
                spec: spec,
                details: d,
                save: save.details,
                onMessage: onMessage,
              ),
      );
    }

    List<Widget> group(DetailGroup g) => [
      for (final s in detailSpecs)
        if (s.group == g) tile(s),
    ];

    final gender = view.genderIdentity;
    final essentials = <Widget>[
      DetailTile(
        key: const ValueKey('tile-age'),
        label: l10n.detailAge,
        value: own?.age == null ? l10n.editStoryNotSet : '${own!.age}',
        status: TileStatus.visible, // shown with the name under every photo
        emphasis: TileEmphasis.essential,
        onTap: () => _infoSheet(
          context,
          l10n.detailAge,
          '${l10n.detailAgeHelper}. ${l10n.detailAgePublicNote}',
        ),
      ),
      DetailTile(
        key: const ValueKey('tile-gender'),
        label: l10n.detailGender,
        value: gender == null
            ? l10n.editStoryNotSet
            : gender == 'self_describe'
            ? (view.genderSelfDescribe ?? identityLabel(l10n, gender))
            : identityLabel(l10n, gender),
        status: d.isPublic('gender_public')
            ? TileStatus.visible
            : TileStatus.matchingOnly,
        emphasis: TileEmphasis.essential,
        onTap: own == null
            ? null
            : () => openGenderSheet(
                context,
                view: view,
                save: save,
                onMessage: onMessage,
              ),
      ),
      tile(specFor('pronouns')),
      DetailTile(
        key: const ValueKey('tile-interested_in'),
        label: l10n.detailInterestedIn,
        value: own == null
            ? l10n.editStoryNotSet
            : own.interestedIn.isEmpty
            ? optionLabel(l10n, 'interested_in', 'everyone')
            : [
                for (final c in own.interestedIn)
                  optionLabel(l10n, 'interested_in', c),
              ].join(', '),
        status: TileStatus.matchingOnly, // a matching preference, never shown
        emphasis: TileEmphasis.essential,
        onTap: own == null
            ? null
            : () => openInterestedInSheet(
                context,
                own.interestedIn,
                save.interestedIn,
                onMessage: onMessage,
              ),
      ),
      tile(specFor('intent')),
      tile(specFor('height_cm')), // CR-082: an essential to provide
    ];

    final line = view.essentialsLine(l10n);
    final missing = view.essentialsMissing(l10n);

    return SurfaceScope(
      surface: Surface.resolve(
        surfaceClass: SurfaceClass.workshop,
        systemBrightness: Brightness.dark,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: BrandFrame(
          field: ChemistryVariant.neutral,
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
                        l10n.profileDetailsTitle,
                        TypeScale.displayM,
                        BrandGold.ivory,
                        isDisplay: true,
                        header: true,
                      ),
                    ),
                  ],
                ),
              ),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Layout.gutter,
                    Space.s2,
                    Layout.gutter,
                    0,
                  ),
                  child: Semantics(
                    liveRegion: true,
                    child: BrandText(message!, TypeScale.body, BrandGold.light),
                  ),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    Layout.gutter,
                    Space.s3,
                    Layout.gutter,
                    Space.s8,
                  ),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _SectionLabel(
                            groupLabel(l10n, DetailGroup.essentials),
                          ),
                        ),
                        if (line != null)
                          _EssentialsCount(
                            text: line,
                            complete: view.essentialsComplete,
                          ),
                      ],
                    ),
                    if (missing != null) ...[
                      const SizedBox(height: Space.s1),
                      BrandText(
                        l10n.profileEssentialsMissing(missing),
                        TypeScale.caption,
                        BrandGold.textSecondary,
                        key: const ValueKey('essentials-missing'),
                      ),
                    ],
                    const SizedBox(height: Space.s2),
                    _TileGrid(tiles: essentials),
                    // CR-082 (owner, 2026-12-10): LIFESTYLE is mandatory to provide, so it sits with the essentials,
                    // above the optional part. Each answer keeps its own visibility switch.
                    const SizedBox(height: Space.s5),
                    _SectionLabel(groupLabel(l10n, DetailGroup.lifestyle)),
                    const SizedBox(height: Space.s2),
                    _TileGrid(tiles: group(DetailGroup.lifestyle)),
                    const SizedBox(height: Space.s6),
                    // Everything below is OPTIONAL: no count, no percentage, never a warning.
                    BrandText(
                      l10n.detailsAddMoreTitle,
                      TypeScale.title,
                      BrandGold.ivory,
                      header: true,
                    ),
                    const SizedBox(height: Space.s1),
                    BrandText(
                      l10n.detailsAddMoreBody,
                      TypeScale.caption,
                      BrandGold.textSecondary,
                    ),
                    const SizedBox(height: Space.s4),
                    for (final g in const [
                      DetailGroup.relationship,
                      DetailGroup.background,
                      DetailGroup.identity,
                    ]) ...[
                      _SectionLabel(groupLabel(l10n, g)),
                      const SizedBox(height: Space.s2),
                      _TileGrid(tiles: group(g)),
                      const SizedBox(height: Space.s5),
                    ],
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

/// "Profile essentials 5/6" — or, once all are there, "Profile essentials complete" with a check (shape and word).
class _EssentialsCount extends StatelessWidget {
  const _EssentialsCount({required this.text, required this.complete});

  final String text;
  final bool complete;

  @override
  Widget build(BuildContext context) => Row(
    key: const ValueKey('essentials-count'),
    mainAxisSize: MainAxisSize.min,
    children: [
      if (complete) ...[
        const ExcludeSemantics(
          child: Icon(
            Icons.check_circle_outline_rounded,
            size: 16,
            color: BrandGold.light,
          ),
        ),
        const SizedBox(width: 4),
      ],
      BrandText(
        text,
        TypeScale.caption.copyWith(fontWeight: FontWeight.w600),
        complete ? BrandGold.light : BrandGold.textPrimary,
      ),
    ],
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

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

/// Two columns where the width allows; ONE where the screen is narrow or the text is large, so nothing truncates.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 320 && scale <= 1.35 ? 2 : 1;
        final w = (box.maxWidth - Space.s2 * (columns - 1)) / columns;
        return Wrap(
          spacing: Space.s2,
          runSpacing: Space.s2,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );
  }
}

/// One attribute: a small label, its value, and a short status — Visible (eye), Matching only (sliders), Private
/// (lock) or Recommended (plus). Shape and word, never colour alone; the full explanation lives in the sheet. "Not
/// set" only ever appears here, in the person's own editor.
class DetailTile extends StatelessWidget {
  const DetailTile({
    required this.label,
    required this.value,
    required this.status,
    required this.onTap,
    this.emphasis = TileEmphasis.normal,
    super.key,
  });

  final String label;
  final String value;
  final TileStatus status;
  final TileEmphasis emphasis;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final (IconData? icon, String? word) = switch (status) {
      TileStatus.visible => (Icons.visibility_outlined, l10n.statusVisible),
      TileStatus.matchingOnly => (Icons.tune_rounded, l10n.statusMatchingOnly),
      TileStatus.private => (Icons.lock_outline_rounded, l10n.privacyPrivate),
      TileStatus.recommended => (Icons.add_rounded, l10n.statusRecommended),
      TileStatus.none => (null, null),
    };
    final statusColour = status == TileStatus.visible
        ? BrandGold.light
        : BrandGold.champagneMuted;
    final (Color fill, Color edge, Color labelColour) = switch (emphasis) {
      TileEmphasis.essential => (
        BrandGold.charcoal,
        BrandGold.ring,
        BrandGold.light,
      ),
      TileEmphasis.normal => (
        BrandGold.charcoal,
        BrandGold.cardEdge,
        BrandGold.textSecondary,
      ),
      TileEmphasis.sensitive => (
        BrandGold.black,
        BrandGold.cardEdge,
        BrandGold.textSecondary,
      ),
    };
    return Semantics(
      button: onTap != null,
      label: [label, value, ?word].join(', '),
      excludeSemantics: true,
      child: BrandTap(
        radius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.fromLTRB(
            Space.s3,
            Space.s3,
            Space.s3,
            Space.s2,
          ),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: edge),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrandText(
                label.toUpperCase(),
                TypeScale.caption.copyWith(
                  letterSpacing: 1.0,
                  fontWeight: FontWeight.w600,
                ),
                labelColour,
                maxLines: 2,
              ),
              const SizedBox(height: Space.s1),
              BrandText(
                value,
                TypeScale.bodyL,
                emphasis == TileEmphasis.sensitive
                    ? BrandGold.textPrimary
                    : BrandGold.ivory,
                maxLines: 2,
              ),
              if (icon != null && word != null) ...[
                const SizedBox(height: Space.s1),
                Row(
                  children: [
                    Icon(icon, size: 14, color: statusColour),
                    const SizedBox(width: 4),
                    Flexible(
                      child: BrandText(word, TypeScale.caption, statusColour),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ================================================================ the sheets

/// The sheet's frame: an OPAQUE charcoal panel (rule 27), a handle, the field's name and Done, its content. Closing it
/// — a swipe, a tap outside, Done — is the end of the edit; the caller saves then.
Future<void> _sheet(
  BuildContext context,
  String title,
  Widget Function(StateSetter setState) body,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: const Color(0x00000000),
  barrierColor: BrandGold.veil,
  builder: (sheet) => StatefulBuilder(
    builder: (context, setState) => Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      decoration: const BoxDecoration(
        color: BrandGold.charcoal,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: BrandGold.cardEdge)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: Space.s2),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: BrandGold.champagneMuted,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Layout.gutter,
                Space.s3,
                Space.s2,
                Space.s1,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: BrandText(
                      title,
                      TypeScale.title,
                      BrandGold.ivory,
                      header: true,
                    ),
                  ),
                  Semantics(
                    button: true,
                    child: BrandTap(
                      key: const ValueKey('sheet-done'),
                      radius: BorderRadius.circular(20),
                      onTap: () => Navigator.of(sheet).pop(),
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
                          L10n.of(context).editStoryDone,
                          TypeScale.label.copyWith(fontWeight: FontWeight.w600),
                          BrandGold.light,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(
                  Layout.gutter,
                  Space.s1,
                  Layout.gutter,
                  Space.s4,
                ),
                children: [body(setState)],
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

Future<void> _infoSheet(BuildContext context, String title, String text) =>
    _sheet(
      context,
      title,
      (_) => BrandText(text, TypeScale.body, BrandGold.textSecondary),
    );

/// One selectable row: the option and a gold mark when chosen (shape and position, never colour alone).
class SheetOption extends StatelessWidget {
  const SheetOption({
    required this.label,
    required this.selected,
    required this.onTap,
    this.multi = false,
    this.enabled = true,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool multi;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: enabled,
    selected: selected,
    checked: multi ? selected : null,
    inMutuallyExclusiveGroup: multi ? null : true,
    label: label,
    excludeSemantics: true,
    child: BrandTap(
      radius: BorderRadius.zero,
      onTap: enabled ? onTap : null,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: BrandGold.cardEdge)),
        ),
        child: Row(
          children: [
            Expanded(
              child: BrandText(
                label,
                TypeScale.bodyL,
                !enabled
                    ? BrandGold.textSecondary
                    : selected
                    ? BrandGold.light
                    : BrandGold.textPrimary,
              ),
            ),
            Icon(
              selected
                  ? (multi
                        ? Icons.check_box_rounded
                        : Icons.radio_button_checked_rounded)
                  : (multi
                        ? Icons.check_box_outline_blank_rounded
                        : Icons.radio_button_unchecked_rounded),
              size: 22,
              color: selected && enabled
                  ? BrandGold.light
                  : BrandGold.champagneMuted,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Visibility, as two explicit choices — never a silent change. Locked to private where the value can never be shown.
Widget _visibility(
  BuildContext context, {
  required bool public,
  required bool lockedPrivate,
  required ValueChanged<bool> onChanged,
  String? note,
  String? privateLabel,
}) {
  final l10n = L10n.of(context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: Space.s4),
      _SectionLabel(l10n.detailVisibility),
      if (note != null) ...[
        const SizedBox(height: Space.s1),
        BrandText(note, TypeScale.caption, BrandGold.textSecondary),
      ],
      SheetOption(
        key: const ValueKey('visibility-public'),
        label: l10n.detailShowOnStory,
        selected: public && !lockedPrivate,
        enabled: !lockedPrivate,
        onTap: () => onChanged(true),
      ),
      SheetOption(
        key: const ValueKey('visibility-private'),
        label: privateLabel ?? l10n.detailKeepPrivate,
        selected: !public || lockedPrivate,
        onTap: () => onChanged(false),
      ),
    ],
  );
}

/// A short single-line text input on the sheet's charcoal.
class SheetTextInput extends StatefulWidget {
  const SheetTextInput({
    required this.initial,
    required this.hint,
    required this.maxLength,
    required this.onChanged,
    super.key,
  });

  final String initial;
  final String hint;
  final int maxLength;
  final ValueChanged<String> onChanged;

  @override
  State<SheetTextInput> createState() => _SheetTextInputState();
}

class _SheetTextInputState extends State<SheetTextInput> {
  late final TextEditingController _c = TextEditingController(
    text: widget.initial,
  );
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = TypeScale.bodyL.copyWith(color: BrandGold.textPrimary);
    return Semantics(
      textField: true,
      label: widget.hint,
      child: Container(
        margin: const EdgeInsets.only(top: Space.s2),
        padding: const EdgeInsets.all(Space.s3),
        decoration: BoxDecoration(
          color: BrandGold.black,
          borderRadius: BorderRadius.circular(Radii.object),
          border: Border.all(color: BrandGold.hairlineGold),
        ),
        child: Stack(
          children: [
            ListenableBuilder(
              listenable: _c,
              builder: (context, _) => _c.text.isEmpty
                  ? IgnorePointer(
                      child: Text(
                        widget.hint,
                        style: style.copyWith(color: BrandGold.textSecondary),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            EditableText(
              controller: _c,
              focusNode: _focus,
              style: style,
              cursorColor: BrandGold.light,
              backgroundCursorColor: BrandGold.edge,
              selectionColor: BrandGold.mid.withValues(alpha: 0.3),
              inputFormatters: [
                LengthLimitingTextInputFormatter(widget.maxLength),
              ],
              onChanged: widget.onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

/// One structured field in a sheet: select (or type), then close. Saved on close, ONLY when something changed. A NEW
/// sensitive value starts PRIVATE (its visibility is an explicit choice in the sheet, explained the first time); a
/// non-sensitive one starts public; a value already set keeps its visibility. A REQUIRED-PUBLIC field ("Looking for")
/// has no visibility choice at all — it is shown whenever set, and the server enforces that (0136). "Prefer not to
/// say" can never be shown. A self-description without words is not saved, and the caller is told.
Future<void> openDetailSheet(
  BuildContext context, {
  required DetailSpec spec,
  required ProfileDetails details,
  required Future<bool> Function(ProfileDetails next) save,
  void Function(String message)? onMessage,
}) async {
  final l10n = L10n.of(context);
  final locale = Localizations.localeOf(context);
  final s = spec;
  String? single = details.text(s.key);
  final multi = <String>{...details.list(s.key)};
  int? height = details.number(s.key);
  var text = details.text(s.key) ?? '';
  var self = details.text(s.selfKey) ?? '';
  final firstTime = details[s.key] == null;
  var public =
      s.requiredPublic ||
      (firstTime ? !s.sensitive : details.isPublic(s.publicKey));

  bool unshowable() => s.kind == DetailKind.multi
      ? multi.any(DetailSpec.isUnshowable)
      : DetailSpec.isUnshowable(single);
  bool selfChosen() =>
      s.selfDescribe &&
      (s.kind == DetailKind.multi
          ? multi.contains('self_describe')
          : single == 'self_describe');

  await _sheet(context, detailLabel(l10n, s.key), (setState) {
    final rows = <Widget>[];
    switch (s.kind) {
      case DetailKind.single:
        for (final o in s.options) {
          rows.add(
            SheetOption(
              label: optionLabel(l10n, s.key, o),
              selected: single == o,
              onTap: () => setState(() => single = single == o ? null : o),
            ),
          );
        }
      case DetailKind.multi:
        for (final o in s.options) {
          rows.add(
            SheetOption(
              label: optionLabel(l10n, s.key, o),
              selected: multi.contains(o),
              multi: true,
              onTap: () => setState(() {
                if (multi.contains(o)) {
                  multi.remove(o);
                } else if (DetailSpec.isUnshowable(o)) {
                  multi
                    ..clear()
                    ..add(o); // "prefer not to say" stands alone
                } else {
                  multi
                    ..removeWhere(DetailSpec.isUnshowable)
                    ..add(o);
                }
              }),
            ),
          );
        }
      case DetailKind.text:
        rows.add(
          SheetTextInput(
            initial: text,
            hint: s.key == 'hometown'
                ? l10n.detailHometownHint
                : l10n.detailOccupationHint,
            maxLength: s.maxLength,
            onChanged: (v) => text = v,
          ),
        );
      case DetailKind.height:
        final imperial = usesImperial(locale);
        final values = imperial
            ? [for (var inch = 55; inch <= 85; inch++) (inch * 2.54).round()]
            : [for (var cm = 140; cm <= 215; cm++) cm];
        for (final cm in values) {
          rows.add(
            SheetOption(
              label: heightLabel(l10n, cm, locale),
              selected: height == cm,
              onTap: () => setState(() => height = height == cm ? null : cm),
            ),
          );
        }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Sensitive, set for the first time: optional, private unless chosen, changeable later — said BEFORE the
        // options, not after.
        if (s.sensitive && firstTime) ...[
          BrandText(
            l10n.detailSensitiveFirst,
            TypeScale.caption,
            BrandGold.textSecondary,
            key: const ValueKey('sensitive-first'),
          ),
          const SizedBox(height: Space.s2),
        ],
        if (s.requiredPublic) ...[
          BrandText(
            l10n.detailIntentPublicNote,
            TypeScale.caption,
            BrandGold.textSecondary,
            key: const ValueKey('required-public-note'),
          ),
          const SizedBox(height: Space.s2),
        ],
        ...rows,
        if (selfChosen())
          SheetTextInput(
            initial: self,
            hint: l10n.detailSelfDescribeHint,
            maxLength: 30,
            onChanged: (v) => self = v,
          ),
        if (!s.requiredPublic)
          _visibility(
            context,
            public: public,
            lockedPrivate: unshowable(),
            note: s.sensitive && !firstTime ? l10n.detailSensitiveNote : null,
            onChanged: (v) => setState(() => public = v),
          ),
      ],
    );
  });

  if (selfChosen() && self.trim().isEmpty) {
    onMessage?.call(l10n.detailSelfNeeded);
    return;
  }
  final Object? value = switch (s.kind) {
    DetailKind.single => single,
    DetailKind.multi =>
      multi.isEmpty
          ? null
          : [
              for (final o in s.options)
                if (multi.contains(o)) o,
            ],
    DetailKind.text => text.trim().isEmpty ? null : text.trim(),
    DetailKind.height => height,
  };
  final next = details.withValues({
    s.key: value,
    if (s.selfDescribe) s.selfKey: selfChosen() ? self.trim() : null,
    s.publicKey: value != null && public && !unshowable(),
  });
  if (_same(next, details)) return;
  if (!await save(next)) onMessage?.call(l10n.detailSaveFailed);
}

bool _same(ProfileDetails a, ProfileDetails b) {
  String canon(ProfileDetails d) {
    final m = d.toJson();
    // An absent flag and a false one are the same answer.
    m.removeWhere((k, v) => v == false);
    final keys = m.keys.toList()..sort();
    return [for (final k in keys) '$k=${m[k]}'].join('|');
  }

  return canon(a) == canon(b);
}

/// Gender identity (M0 10.1's options; one change per 90 days, M0 10.4), whether it is shown (MATCHING ONLY by default),
/// and — nested under it — the optional "Show that I'm trans" switch (M0 10.2). The switch is OFF unless the person
/// turns it on, is never inferred from the identity chosen above it (choosing an identity never touches it), and is
/// never a matching input. Saved on close.
Future<void> openGenderSheet(
  BuildContext context, {
  required DetailsView view,
  required DetailsSavers save,
  void Function(String message)? onMessage,
}) async {
  final l10n = L10n.of(context);
  final d = view.details;
  String? identity = view.genderIdentity;
  var self = view.genderSelfDescribe ?? '';
  var shown = d.isPublic('gender_public');
  var trans = d['trans_visibility'] == 'shown';

  await _sheet(
    context,
    l10n.detailGender,
    (setState) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in genderIdentities)
          SheetOption(
            label: identityLabel(l10n, g),
            selected: identity == g,
            onTap: () => setState(() => identity = g),
          ),
        if (identity == 'self_describe')
          SheetTextInput(
            initial: self,
            hint: l10n.detailSelfDescribeHint,
            maxLength: 60,
            onChanged: (v) => self = v,
          ),
        _visibility(
          context,
          public: shown,
          lockedPrivate: identity == 'prefer_not_to_say',
          note: l10n.detailGenderMatchingNote,
          privateLabel: l10n.statusMatchingOnly,
          onChanged: (v) => setState(() => shown = v),
        ),
        const SizedBox(height: Space.s4),
        _SectionLabel(l10n.detailMoreAboutGender),
        const SizedBox(height: Space.s1),
        BrandText(
          l10n.detailShowTransHint,
          TypeScale.caption,
          BrandGold.textSecondary,
        ),
        SheetOption(
          key: const ValueKey('trans-toggle'),
          label: l10n.detailShowTrans,
          selected: trans,
          multi: true,
          onTap: () => setState(() => trans = !trans),
        ),
      ],
    ),
  );

  final chosen = identity;
  final nextTrans = trans ? 'shown' : 'not_specified';
  final transChanged = nextTrans != (d['trans_visibility'] ?? 'not_specified');
  if (chosen == null) {
    // No identity yet: the switch can still be saved on its own.
    if (transChanged &&
        !await save.details(d.withValues({'trans_visibility': nextTrans}))) {
      onMessage?.call(l10n.detailSaveFailed);
    }
    return;
  }
  if (chosen == 'self_describe' && self.trim().isEmpty) {
    onMessage?.call(l10n.detailSelfNeeded);
    return;
  }
  final newSelf = chosen == 'self_describe' ? self.trim() : null;
  if (chosen != view.genderIdentity || newSelf != view.genderSelfDescribe) {
    final refused = await save.gender(chosen, newSelf);
    if (refused != null) {
      onMessage?.call(
        refused == 'gender_change_too_soon'
            ? l10n.detailGenderTooSoon
            : l10n.detailSaveFailed,
      );
      return;
    }
  }
  final nextShown = shown && chosen != 'prefer_not_to_say';
  if (nextShown != d.isPublic('gender_public') || transChanged) {
    if (!await save.details(
      d.withValues({'gender_public': nextShown, 'trans_visibility': nextTrans}),
    )) {
      onMessage?.call(l10n.detailSaveFailed);
    }
  }
}

/// "Interested in": a matching preference, always private. "Everyone" is the empty set and stands alone.
Future<void> openInterestedInSheet(
  BuildContext context,
  List<String> current,
  Future<bool> Function(List<String> categories) save, {
  void Function(String message)? onMessage,
}) async {
  final l10n = L10n.of(context);
  final chosen = <String>{...current};
  var everyone = current.isEmpty;
  await _sheet(
    context,
    l10n.detailInterestedIn,
    (setState) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrandText(
          l10n.detailPrivateAlways,
          TypeScale.caption,
          BrandGold.textSecondary,
        ),
        for (final o in interestedInOptions)
          SheetOption(
            label: optionLabel(l10n, 'interested_in', o),
            selected: !everyone && chosen.contains(o),
            multi: true,
            onTap: () => setState(() {
              everyone = false;
              chosen.contains(o) ? chosen.remove(o) : chosen.add(o);
              if (chosen.isEmpty) everyone = true;
            }),
          ),
        SheetOption(
          label: optionLabel(l10n, 'interested_in', 'everyone'),
          selected: everyone,
          multi: true,
          onTap: () => setState(() {
            everyone = true;
            chosen.clear();
          }),
        ),
      ],
    ),
  );
  final next = everyone
      ? <String>[]
      : [
          for (final o in interestedInOptions)
            if (chosen.contains(o)) o,
        ];
  if (next.join(',') == current.join(',')) return;
  if (!await save(next)) onMessage?.call(l10n.detailSaveFailed);
}
