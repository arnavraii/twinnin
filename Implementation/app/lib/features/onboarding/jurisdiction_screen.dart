/// ON — "Where are you?". The step D-UX-02 puts **before account creation**.
///
/// Jurisdiction decides the age floor, the content ceiling, the required
/// locales and whether registration is open at all, so it is resolved first and
/// everything after it is shaped by the answer (FDD B1).
///
/// **The list of places is carried here, not fetched.** `jurisdiction-resolve`
/// deliberately has no listing endpoint — "a public list of where registration
/// is open is a launch schedule" — so this screen offers the ordinary geography
/// of Canada and the United States and asks the server about **one** place, the
/// one the person chose. Provinces and states are public knowledge; which ones
/// we have opened is not.
///
/// **Closed is an ordinary answer, not an error.** Somebody in a province we
/// have not opened yet is told so plainly, without a failure treatment, because
/// the product working correctly is what produced that sentence.
///
/// This replaces the build-time `TWINNIN_DECLARED_JURISDICTION` default, which
/// CR-035 recorded as standing in for a screen that did not exist: the server
/// has always refused an unknown or closed code, but until now nobody could
/// tell it where they actually were.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/typography.dart';
import '../../design/tokens/space.dart';
import '../../l10n/app_localizations.dart';

/// One place a person can say they are.
class Place {
  const Place(this.code, this.name, this.nameFr);
  final String code;
  final String name;

  /// The approved fr-CA name (M11-D, product-owner editorial approval), identical to
  /// `policy.jurisdictions.display_name_fr` — `test/jurisdiction_names_test.dart` fails if the two
  /// ever differ. A French person picking their province reads it in French.
  final String nameFr;

  String localized(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'fr' ? nameFr : name;
}

/// Canada and the United States, as subdivisions.
///
/// Geography, not product state. Ordered as people say them rather than by
/// code, and **not** filtered by whether registration is open — that filtering
/// happens on the server, one answer at a time.
const canadianPlaces = <Place>[
  Place('CA-AB', 'Alberta', 'Alberta'),
  Place('CA-BC', 'British Columbia', 'Colombie-Britannique'),
  Place('CA-MB', 'Manitoba', 'Manitoba'),
  Place('CA-NB', 'New Brunswick', 'Nouveau-Brunswick'),
  Place('CA-NL', 'Newfoundland and Labrador', 'Terre-Neuve-et-Labrador'),
  Place('CA-NT', 'Northwest Territories', 'Territoires du Nord-Ouest'),
  Place('CA-NS', 'Nova Scotia', 'Nouvelle-Écosse'),
  Place('CA-NU', 'Nunavut', 'Nunavut'),
  Place('CA-ON', 'Ontario', 'Ontario'),
  Place('CA-PE', 'Prince Edward Island', 'Île-du-Prince-Édouard'),
  Place('CA-QC', 'Quebec', 'Québec'),
  Place('CA-SK', 'Saskatchewan', 'Saskatchewan'),
  Place('CA-YT', 'Yukon', 'Yukon'),
];

const unitedStatesPlaces = <Place>[
  Place('US-AL', 'Alabama', 'Alabama'),
  Place('US-AK', 'Alaska', 'Alaska'),
  Place('US-AZ', 'Arizona', 'Arizona'),
  Place('US-AR', 'Arkansas', 'Arkansas'),
  Place('US-CA', 'California', 'California'),
  Place('US-CO', 'Colorado', 'Colorado'),
  Place('US-CT', 'Connecticut', 'Connecticut'),
  Place('US-DE', 'Delaware', 'Delaware'),
  Place('US-DC', 'District of Columbia', 'District of Columbia'),
  Place('US-FL', 'Florida', 'Florida'),
  Place('US-GA', 'Georgia', 'Georgia'),
  Place('US-HI', 'Hawaii', 'Hawaii'),
  Place('US-ID', 'Idaho', 'Idaho'),
  Place('US-IL', 'Illinois', 'Illinois'),
  Place('US-IN', 'Indiana', 'Indiana'),
  Place('US-IA', 'Iowa', 'Iowa'),
  Place('US-KS', 'Kansas', 'Kansas'),
  Place('US-KY', 'Kentucky', 'Kentucky'),
  Place('US-LA', 'Louisiana', 'Louisiana'),
  Place('US-ME', 'Maine', 'Maine'),
  Place('US-MD', 'Maryland', 'Maryland'),
  Place('US-MA', 'Massachusetts', 'Massachusetts'),
  Place('US-MI', 'Michigan', 'Michigan'),
  Place('US-MN', 'Minnesota', 'Minnesota'),
  Place('US-MS', 'Mississippi', 'Mississippi'),
  Place('US-MO', 'Missouri', 'Missouri'),
  Place('US-MT', 'Montana', 'Montana'),
  Place('US-NE', 'Nebraska', 'Nebraska'),
  Place('US-NV', 'Nevada', 'Nevada'),
  Place('US-NH', 'New Hampshire', 'New Hampshire'),
  Place('US-NJ', 'New Jersey', 'New Jersey'),
  Place('US-NM', 'New Mexico', 'New Mexico'),
  Place('US-NY', 'New York', 'New York'),
  Place('US-NC', 'North Carolina', 'North Carolina'),
  Place('US-ND', 'North Dakota', 'North Dakota'),
  Place('US-OH', 'Ohio', 'Ohio'),
  Place('US-OK', 'Oklahoma', 'Oklahoma'),
  Place('US-OR', 'Oregon', 'Oregon'),
  Place('US-PA', 'Pennsylvania', 'Pennsylvania'),
  Place('US-RI', 'Rhode Island', 'Rhode Island'),
  Place('US-SC', 'South Carolina', 'South Carolina'),
  Place('US-SD', 'South Dakota', 'South Dakota'),
  Place('US-TN', 'Tennessee', 'Tennessee'),
  Place('US-TX', 'Texas', 'Texas'),
  Place('US-UT', 'Utah', 'Utah'),
  Place('US-VT', 'Vermont', 'Vermont'),
  Place('US-VA', 'Virginia', 'Virginia'),
  Place('US-WA', 'Washington', 'Washington'),
  Place('US-WV', 'West Virginia', 'West Virginia'),
  Place('US-WI', 'Wisconsin', 'Wisconsin'),
  Place('US-WY', 'Wyoming', 'Wyoming'),
];

class JurisdictionScreen extends StatefulWidget {
  const JurisdictionScreen({
    required this.onChoose,
    this.onBack,
    this.busy = false,
    this.closedPlace,
    this.restoredPlace,
    super.key,
  });

  /// Asks the server about ONE place. The screen never decides whether
  /// registration is open — it cannot, and the signature keeps it that way.
  final void Function(String jurisdictionCode) onChoose;
  final VoidCallback? onBack;
  final bool busy;

  /// The place the server said is not open yet, if the last answer was that.
  /// Held as a name rather than a flag so the sentence can say where.
  final String? closedPlace;

  /// The person's OWN earlier choice in this session (a place name or code), restored as both selections. Never
  /// inferred from GPS, locale or IP; null — or anything not in the catalogue — means nothing is preselected.
  final String? restoredPlace;

  @override
  State<JurisdictionScreen> createState() => _JurisdictionScreenState();
}

/// CR-065 location step (owner's brief, 2026-11-28): ONE screen, two DEPENDENT selections — country, then its
/// province/territory or state — replacing the country step and the separate places step. The codes it sends are the
/// SAME catalogue codes as before (`CA-ON`, `US-NY`); nothing about jurisdiction, eligibility, release state or the
/// server changes here.
class _JurisdictionScreenState extends State<JurisdictionScreen> {
  /// `CA` or `US`. Null until the person picks one.
  String? _country;

  /// A catalogue code inside [_country]. Cleared whenever the country changes.
  String? _place;

  @override
  void initState() {
    super.initState();
    final restored = _placeOf(widget.restoredPlace);
    if (restored != null) {
      _country = restored.code.substring(0, 2);
      _place = restored.code;
    }
  }

  List<Place> get _places => switch (_country) {
    'CA' => canadianPlaces,
    'US' => unitedStatesPlaces,
    _ => const <Place>[],
  };

  Place? get _chosen {
    for (final p in _places) {
      if (p.code == _place) return p;
    }
    return null;
  }

  Future<void> _pickCountry(L10n l10n) async {
    final picked = await _Picker.open(
      context,
      title: l10n.countryField,
      selected: _country,
      searchable: false,
      options: [
        _Option('CA', l10n.jurisdictionCanada, const CountryFlag.canada()),
        _Option(
          'US',
          l10n.jurisdictionUnitedStates,
          const CountryFlag.unitedStates(),
        ),
      ],
    );
    if (picked == null || !mounted || picked == _country) return;
    // Changing the country CLEARS the province/state: a place belongs to exactly one country.
    setState(() {
      _country = picked;
      _place = null;
    });
  }

  Future<void> _pickPlace(L10n l10n) async {
    final picked = await _Picker.open(
      context,
      title: _country == 'CA' ? l10n.placeFieldCanada : l10n.placeFieldUs,
      selected: _place,
      searchable: true,
      options: [for (final p in _places) _Option(p.code, p.localized(context))],
    );
    if (picked == null || !mounted) return;
    setState(() => _place = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final closed = widget.closedPlace;
    final chosen = _chosen;
    final countryName = switch (_country) {
      'CA' => l10n.jurisdictionCanada,
      'US' => l10n.jurisdictionUnitedStates,
      _ => null,
    };
    final placeLabel = switch (_country) {
      'CA' => l10n.placeFieldCanada,
      'US' => l10n.placeFieldUs,
      _ => l10n.placeFieldNone,
    };
    final placeHint = switch (_country) {
      'CA' => l10n.placeSelectCanada,
      'US' => l10n.placeSelectUs,
      _ => l10n.placeNeedsCountry,
    };
    final canContinue = chosen != null && !widget.busy;
    return BrandFrame(
      // CHEMISTRY THEATRE: where your story begins — faint contour lines; no map, no marker, no GPS.
      scene: TheatreScene.contours,
      field: ChemistryVariant
          .onboarding, // CHEMISTRY FIELD (2026-12-06): the start of the path
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: Space.s6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BrandLogoHeader(onBack: widget.onBack ?? () {}),
                  const SizedBox(height: Space.s10),
                  Center(child: _Eyebrow(l10n.countryEyebrow)),
                  const SizedBox(height: Space.s4),
                  BrandTwoToneTitle(l10n.countryTitle, goldWords: 3),
                  const SizedBox(height: Space.s3),
                  BrandText(
                    l10n.countryWhy,
                    TypeScale.body,
                    BrandGold.textSecondary,
                    align: TextAlign.center,
                  ),
                  if (closed != null) ...[
                    const SizedBox(height: Space.s4),
                    // NOT AN ERROR TREATMENT: registration not being open somewhere is the product working as designed.
                    BrandText(
                      l10n.jurisdictionNotOpen(
                        _localizedPlace(context, closed),
                      ),
                      TypeScale.body,
                      BrandGold.textPrimary,
                      align: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: Space.s8),
                  _SelectField(
                    icon: Icons.public,
                    label: l10n.countryField,
                    value: countryName,
                    placeholder: l10n.countrySelect,
                    leading: switch (_country) {
                      'CA' => const CountryFlag.canada(),
                      'US' => const CountryFlag.unitedStates(),
                      _ => null,
                    },
                    onTap: widget.busy ? null : () => _pickCountry(l10n),
                  ),
                  const SizedBox(height: Space.s5),
                  _SelectField(
                    icon: Icons.location_on_outlined,
                    label: placeLabel,
                    value: chosen?.localized(context),
                    placeholder: placeHint,
                    // DISABLED until a country is chosen: the list depends on it.
                    onTap: _country == null || widget.busy
                        ? null
                        : () => _pickPlace(l10n),
                  ),
                  const SizedBox(height: Space.s6),
                ],
              ),
            ),
          ),
          // FIXED near the bottom, inside the safe area (BrandFrame), so it never scrolls away from the fields.
          Padding(
            // Above the bottom ruby waves (owner's mockup).
            padding: const EdgeInsets.fromLTRB(
              Space.s6,
              Space.s3,
              Space.s6,
              Space.s14,
            ),
            child: BrandButton(
              label: l10n.countryContinue,
              onPressed: canContinue
                  ? () => widget.onChoose(chosen.code)
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// `CA` or `US` for a place the person chose (by name or code), or null for anything not in the catalogue.
String? countryOfPlace(String? value) => _placeOf(value)?.code.substring(0, 2);

/// A place in the catalogue by name or code, for restoring the person's own earlier choice. Null for anything unknown.
Place? _placeOf(String? value) {
  if (value == null) return null;
  for (final p in [...canadianPlaces, ...unitedStatesPlaces]) {
    if (p.name == value || p.code == value) return p;
  }
  return null;
}

/// "YOUR LOCATION" as a gold-edged pill with a pin (owner's mockup, 2026-12-03).
class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: Space.s4,
      vertical: Space.s2,
    ),
    decoration: const ShapeDecoration(
      shape: StadiumBorder(side: BorderSide(color: BrandGold.providerEdge)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ExcludeSemantics(
          child: Icon(Icons.location_on, size: 18, color: BrandGold.mid),
        ),
        const SizedBox(width: Space.s2),
        Flexible(
          child: BrandText(
            text,
            TypeScale.caption.copyWith(letterSpacing: 1.6),
            BrandGold.light,
          ),
        ),
      ],
    ),
  );
}

/// A labelled select field on black: a gold caption above a charcoal field showing the choice (or the prompt in muted
/// text) and a chevron. Disabled is dimmed, not focusable, and announced as disabled. The screen reader hears the
/// label and the current value as one control.
class _SelectField extends StatelessWidget {
  const _SelectField({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
    required this.icon,
    this.leading,
  });

  final IconData icon;
  final String label;
  final String? value;
  final String placeholder;
  final VoidCallback? onTap;
  final Widget? leading;

  static const _radius = BorderRadius.all(Radius.circular(16));

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final has = value != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      value: value ?? placeholder,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Icon(icon, size: 20, color: BrandGold.mid),
                ),
                const SizedBox(width: Space.s2),
                Expanded(
                  child: BrandText(
                    label,
                    TypeScale.label,
                    BrandGold.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s2),
            BrandTap(
              onTap: onTap,
              radius: _radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: BrandGold.card,
                    shape: RoundedRectangleBorder(
                      borderRadius: _radius,
                      side: BorderSide(
                        color: has ? BrandGold.selectedEdge : BrandGold.edge,
                        width: has ? 1.4 : 1,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.s4,
                      vertical: Space.s3,
                    ),
                    child: Row(
                      children: [
                        if (leading != null) ...[
                          leading!,
                          const SizedBox(width: Space.s3),
                        ],
                        Expanded(
                          child: BrandText(
                            value ?? placeholder,
                            TypeScale.bodyL,
                            has
                                ? BrandGold.textPrimary
                                : BrandGold.textSecondary,
                          ),
                        ),
                        const SizedBox(width: Space.s2),
                        const ExcludeSemantics(
                          child: Icon(
                            Icons.expand_more,
                            size: 24,
                            color: BrandGold.mid,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Option {
  const _Option(this.code, this.name, [this.flag]);
  final String code;
  final String name;
  final Widget? flag;
}

/// The dropdown's list, as a FULL-SCREEN black page rather than a menu: a menu cannot hold 51 rows, a search field and
/// 200% text on a small phone. Back (the control or the system gesture) closes it without changing anything; choosing
/// a row returns its code. The search narrows by name, ignoring case and accents ("quebec" finds "Québec").
class _Picker extends StatefulWidget {
  const _Picker({
    required this.title,
    required this.options,
    required this.selected,
    required this.searchable,
  });

  final String title;
  final List<_Option> options;
  final String? selected;
  final bool searchable;

  static Future<String?> open(
    BuildContext context, {
    required String title,
    required List<_Option> options,
    required String? selected,
    required bool searchable,
  }) => Navigator.of(context).push<String>(
    PageRouteBuilder<String>(
      pageBuilder: (_, _, _) => _Picker(
        title: title,
        options: options,
        selected: selected,
        searchable: searchable,
      ),
    ),
  );

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  final _search = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final q = _fold(_search.text.trim());
    final shown = [
      for (final o in widget.options)
        if (q.isEmpty || _fold(o.name).contains(q)) o,
    ];
    return BrandFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.s4,
              Space.s2,
              Space.s6,
              Space.s2,
            ),
            child: Row(
              children: [
                BrandBack(onBack: () => Navigator.of(context).pop()),
                const SizedBox(width: Space.s2),
                Expanded(
                  child: BrandText(
                    widget.title,
                    TypeScale.title,
                    BrandGold.textPrimary,
                    header: true,
                  ),
                ),
              ],
            ),
          ),
          if (widget.searchable)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.s6,
                Space.s2,
                Space.s6,
                Space.s3,
              ),
              child: _SearchLine(
                controller: _search,
                focusNode: _focus,
                hint: l10n.placeSearch,
              ),
            ),
          Expanded(
            child: shown.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(Space.s6),
                    child: BrandText(
                      l10n.placeNoMatch,
                      TypeScale.body,
                      BrandGold.textSecondary,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      Space.s6,
                      0,
                      Space.s6,
                      Space.s6,
                    ),
                    itemCount: shown.length,
                    itemBuilder: (context, i) => _PickerRow(
                      option: shown[i],
                      selected: shown[i].code == widget.selected,
                      onTap: () => Navigator.of(context).pop(shown[i].code),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// One ruled row of the list — not a stack of boxes: a hairline only where a real edge exists. Announced as a
/// selectable button with its state; the selected row also carries the gold check, never colour alone.
class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _Option option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    inMutuallyExclusiveGroup: true,
    label: option.name,
    excludeSemantics: true,
    child: BrandTap(
      radius: const BorderRadius.all(Radius.circular(12)),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: BrandGold.cardEdge)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s3),
            child: Row(
              children: [
                if (option.flag != null) ...[
                  option.flag!,
                  const SizedBox(width: Space.s4),
                ],
                Expanded(
                  child: BrandText(
                    option.name,
                    TypeScale.bodyL,
                    selected ? BrandGold.light : BrandGold.textPrimary,
                  ),
                ),
                const SizedBox(width: Space.s3),
                _Check(selected: selected),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The search line: one editable line on charcoal, labelled for the screen reader.
class _SearchLine extends StatelessWidget {
  const _SearchLine({
    required this.controller,
    required this.focusNode,
    required this.hint,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final style = DynamicType.resolve(
      TypeScale.bodyL.copyWith(color: BrandGold.textPrimary),
      scaler: MediaQuery.textScalerOf(context),
    );
    return Semantics(
      textField: true,
      label: hint,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: focusNode.requestFocus,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: DecoratedBox(
            decoration: const ShapeDecoration(
              color: BrandGold.card,
              shape: StadiumBorder(side: BorderSide(color: BrandGold.edge)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s4,
                vertical: Space.s3,
              ),
              child: Row(
                children: [
                  const ExcludeSemantics(
                    child: Icon(Icons.search, size: 22, color: BrandGold.mid),
                  ),
                  const SizedBox(width: Space.s3),
                  Expanded(
                    child: Stack(
                      children: [
                        if (controller.text.isEmpty)
                          ExcludeSemantics(
                            child: Text(
                              hint,
                              textScaler: TextScaler.noScaling,
                              style: style.copyWith(
                                color: BrandGold.textSecondary,
                              ),
                            ),
                          ),
                        EditableText(
                          controller: controller,
                          focusNode: focusNode,
                          style: style,
                          textScaler: TextScaler.noScaling,
                          cursorColor: BrandGold.light,
                          backgroundCursorColor: BrandGold.edge,
                          selectionColor: BrandGold.mid.withValues(alpha: 0.3),
                          textInputAction: TextInputAction.search,
                          autocorrect: false,
                          enableSuggestions: false,
                        ),
                      ],
                    ),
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

/// Lower case without the accents French place names carry, so a search matches with or without them.
String _fold(String s) {
  const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿ';
  const to = 'aaaaaaceeeeiiiinooooouuuuyy';
  final out = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    out.write(i < 0 ? ch : to[i]);
  }
  return out.toString();
}

class _Check extends StatelessWidget {
  const _Check({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    decoration: selected
        ? const ShapeDecoration(
            gradient: BrandGold.sheen,
            shape: CircleBorder(),
          )
        : const ShapeDecoration(
            shape: CircleBorder(
              side: BorderSide(color: BrandGold.cardEdge, width: 1.5),
            ),
          ),
    child: selected
        ? const Icon(Icons.check, size: 18, color: BrandGold.onGold)
        : null,
  );
}

/// A small national flag, PAINTED (no emoji — rule 29 — and no image asset). Decorative: the card announces the name.
class CountryFlag extends StatelessWidget {
  const CountryFlag.canada({super.key}) : _painter = const _CanadaFlag();
  const CountryFlag.unitedStates({super.key}) : _painter = const _UsFlag();

  /// The flag for a `CA` / `US` code, or null.
  static CountryFlag? of(String? country) => switch (country) {
    'CA' => const CountryFlag.canada(),
    'US' => const CountryFlag.unitedStates(),
    _ => null,
  };

  final CustomPainter _painter;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: CustomPaint(size: const Size(40, 22), painter: _painter),
    ),
  );
}

class _CanadaFlag extends CustomPainter {
  const _CanadaFlag();

  static const _red = Color(0xFFD52B1E);
  static const _white = Color(0xFFFFFFFF);

  // A simplified eleven-point maple leaf with a stem, in a unit box.
  static const _leaf = <Offset>[
    Offset(0.50, 0.00),
    Offset(0.58, 0.18),
    Offset(0.68, 0.12),
    Offset(0.64, 0.40),
    Offset(0.78, 0.28),
    Offset(0.82, 0.36),
    Offset(0.96, 0.32),
    Offset(0.90, 0.50),
    Offset(0.98, 0.56),
    Offset(0.72, 0.74),
    Offset(0.76, 0.82),
    Offset(0.54, 0.78),
    Offset(0.54, 1.00),
    Offset(0.46, 1.00),
    Offset(0.46, 0.78),
    Offset(0.24, 0.82),
    Offset(0.28, 0.74),
    Offset(0.02, 0.56),
    Offset(0.10, 0.50),
    Offset(0.04, 0.32),
    Offset(0.18, 0.36),
    Offset(0.22, 0.28),
    Offset(0.36, 0.40),
    Offset(0.32, 0.12),
    Offset(0.42, 0.18),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = _white);
    final red = Paint()..color = _red;
    canvas.drawRect(Rect.fromLTWH(0, 0, w / 4, h), red);
    canvas.drawRect(Rect.fromLTWH(w * 3 / 4, 0, w / 4, h), red);
    final box = Rect.fromCenter(
      center: Offset(w / 2, h / 2),
      width: w * 0.36,
      height: h * 0.72,
    );
    final path = Path();
    for (var i = 0; i < _leaf.length; i++) {
      final p = Offset(
        box.left + _leaf[i].dx * box.width,
        box.top + _leaf[i].dy * box.height,
      );
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path..close(), red);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _UsFlag extends CustomPainter {
  const _UsFlag();

  static const _red = Color(0xFFB22234);
  static const _white = Color(0xFFFFFFFF);
  static const _blue = Color(0xFF3C3B6E);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, stripe = h / 13;
    canvas.drawRect(Offset.zero & size, Paint()..color = _white);
    final red = Paint()..color = _red;
    for (var i = 0; i < 13; i += 2) {
      canvas.drawRect(Rect.fromLTWH(0, i * stripe, w, stripe), red);
    }
    final canton = Rect.fromLTWH(0, 0, w * 0.4, stripe * 7);
    canvas.drawRect(canton, Paint()..color = _blue);
    // Fifty stars as small dots: nine rows alternating six and five.
    final star = Paint()..color = _white;
    for (var r = 0; r < 9; r++) {
      final n = r.isEven ? 6 : 5;
      final y = canton.top + canton.height * (r + 1) / 10;
      for (var c = 0; c < n; c++) {
        final x =
            canton.left +
            canton.width * (r.isEven ? (c + 0.5) / 6 : (c + 1) / 6);
        canvas.drawCircle(Offset(x, y), 0.45, star);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The session carries the place's English name; the sentence shows it in the reader's language.
/// Falls back to what it was given for anything not in the list.
String _localizedPlace(BuildContext context, String name) {
  for (final place in [...canadianPlaces, ...unitedStatesPlaces]) {
    if (place.name == name || place.code == name) {
      return place.localized(context);
    }
  }
  return name;
}
