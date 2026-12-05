/// PB — "What are you into?". The approved M1 taxonomy, as a picker.
///
/// Eighty-four tags in eight categories, **frozen at M1** and read from the
/// server. Nothing here can invent one: the server refuses a tag outside the
/// taxonomy, so a typo or a stale build produces a refusal rather than a new
/// interest.
///
/// **Three to ten** (M1 §3). Fewer than three gives Discover nothing to read;
/// beyond ten selection stops discriminating. The bound is shown as a count the
/// person can see, and enforced on the server — a maximum enforced only in a
/// picker is not enforced.
///
/// **Chips wrap; they never scroll horizontally and are never truncated**
/// (M1-Localization-Layout §4). French labels run 15–25% longer, and a taxonomy
/// label that will not fit is renamed in both languages rather than clipped.
///
/// Where a reviewed fr-CA label does not exist the server sends the English one
/// **and says so**. This screen marks those, because a French-speaking user
/// seeing English should be able to tell that it is missing rather than assume
/// it is what we think French looks like.
library;

import '../shared/action_failure.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/brand_step.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/profile.dart';
import '../../l10n/app_localizations.dart';

class InterestsScreen extends StatefulWidget {
  const InterestsScreen({
    required this.catalogue,
    required this.onSave,
    this.onBack,
    this.busy = false,
    this.failure,
    this.step,
    super.key,
  });

  /// ONBOARDING ONLY: (this step, all steps) from the profile flow — see `BrandStepScreen.step`. With it the action
  /// is Continue; without it (editing from You) it is Save.
  final (int, int)? step;

  final InterestCatalogue catalogue;
  final void Function(Set<String> tags) onSave;
  final VoidCallback? onBack;
  final bool busy;

  /// The last save's failure, in the reader's language; null when there is none (rule 5).
  final String? failure;

  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen> {
  late final Set<String> _chosen = {...widget.catalogue.selected};

  bool get _ready =>
      _chosen.length >= widget.catalogue.minimum &&
      _chosen.length <= widget.catalogue.maximum;

  void _toggle(String code) {
    setState(() {
      if (_chosen.contains(code)) {
        _chosen.remove(code);
      } else if (_chosen.length < widget.catalogue.maximum) {
        _chosen.add(code);
      }
      // At the maximum, a further tap does nothing rather than swapping
      // something out: silently replacing a choice somebody made is worse than
      // not responding, and the count above says why nothing happened.
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final byCategory = widget.catalogue.byCategory();

    // The owner's Interests mockup (2026-12-03): each category is a heading with its glyph over a softly lit panel
    // edged in gold; each tag is a gold-edged pill with its own glyph; a chosen tag brightens its edge, glows, and
    // carries a gold check. The count sits above Continue. Content, order and limits are unchanged.
    return BrandStepScreen(
      title: l10n.interestsTitle,
      intro: l10n.interestsIntro(
        widget.catalogue.minimum,
        widget.catalogue.maximum,
      ),
      step: widget.step,
      onBack: widget.onBack,
      action: ActionWithFailure(
        failure: widget.failure,
        action: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The count, always visible. A person at the maximum learns it from
            // this line rather than from a tap that did nothing.
            Semantics(
              liveRegion: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const ExcludeSemantics(
                    child: Icon(
                      Icons.check_circle_outline,
                      size: 20,
                      color: BrandGold.light,
                    ),
                  ),
                  const SizedBox(width: Space.s2),
                  Flexible(
                    child: BrandText(
                      l10n.interestsSelected(_chosen.length),
                      TypeScale.caption,
                      BrandGold.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s3),
            SizedBox(
              width: double.infinity,
              child: BrandButton(
                label: widget.step != null
                    ? l10n.profileContinue
                    : l10n.interestsSave,
                trailing: widget.step != null
                    ? const Icon(
                        Icons.arrow_forward,
                        size: 24,
                        color: BrandGold.onGold,
                      )
                    : null,
                onPressed: _ready && !widget.busy
                    ? () => widget.onSave(_chosen)
                    : null,
              ),
            ),
          ],
        ),
      ),
      children: [
        for (final entry in byCategory.entries) ...[
          _CategoryHeading(label: entry.key, icon: _categoryIcon(entry.value)),
          const SizedBox(height: Space.s3),
          _CategoryPanel(
            child: Wrap(
              spacing: Space.s2,
              runSpacing: Space.s2,
              children: [
                for (final tag in entry.value)
                  _Chip(
                    tag: tag,
                    selected: _chosen.contains(tag.code),
                    atMaximum: _chosen.length >= widget.catalogue.maximum,
                    onTap: widget.busy ? null : () => _toggle(tag.code),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Space.s6),
        ],
      ],
    );
  }
}

/// A category's heading: its glyph in gold and its name. The name is the server's (localized) label.
class _CategoryHeading extends StatelessWidget {
  const _CategoryHeading({required this.label, required this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: Space.s2),
    child: Row(
      children: [
        if (icon != null) ...[
          ExcludeSemantics(child: Icon(icon, size: 26, color: BrandGold.light)),
          const SizedBox(width: Space.s4),
        ],
        Expanded(
          child: BrandText(
            label,
            TypeScale.title.copyWith(fontWeight: FontWeight.w700),
            BrandGold.textPrimary,
            header: true,
          ),
        ),
      ],
    ),
  );
}

/// The panel a category's tags sit on: a warm near-black lit slightly from above, a thin gold edge, rounded 28.
/// Light, not elevation — no shadow (rule 22's depth note).
class _CategoryPanel extends StatelessWidget {
  const _CategoryPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const ShapeDecoration(
      gradient: BrandGold.interestPanelFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(28)),
        side: BorderSide(color: BrandGold.interestPanelEdge),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(Space.s3),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

/// One tag.
///
/// A pill (`height/2`, rule 22), never truncated: it wraps rather than sits in a fixed-width row. Resting: a dark fill
/// with a dim gold edge and its glyph in gold. Chosen: a bright gold edge, a soft gold glow and a gold check — the
/// state is never colour alone, and the screen reader hears it in words.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.tag,
    required this.selected,
    required this.atMaximum,
    required this.onTap,
  });

  final InterestTag tag;
  final bool selected;
  final bool atMaximum;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    // A tag the person cannot currently add. Dimmed rather than hidden: the
    // taxonomy does not change shape because somebody reached ten.
    final unavailable = !selected && atMaximum;
    final icon = _tagIcons[tag.code];

    return Semantics(
      button: true,
      selected: selected,
      enabled: !unavailable,
      // The label says the state in words. A screen-reader user does not see
      // the edge and check that carry it visually.
      label: selected
          ? l10n.interestsChosen(tag.label)
          : (unavailable ? l10n.interestsAtMaximum(tag.label) : tag.label),
      excludeSemantics: true,
      child: Opacity(
        opacity: unavailable ? 0.45 : 1,
        child: BrandTap(
          onTap: unavailable ? null : onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: EdgeInsets.fromLTRB(
              Space.s3,
              Space.s1,
              selected ? Space.s2 : Space.s4,
              Space.s1,
            ),
            decoration: ShapeDecoration(
              gradient: selected
                  ? BrandGold.interestChipChosenFill
                  : BrandGold.interestChipFill,
              shape: StadiumBorder(
                side: BorderSide(
                  color: selected
                      ? BrandGold.interestChipChosenEdge
                      : BrandGold.interestChipEdge,
                  width: selected ? 1.6 : 1,
                ),
              ),
              shadows: selected
                  ? const [
                      BoxShadow(
                        color: BrandGold.interestChipGlow,
                        blurRadius: 14,
                        spreadRadius: -2,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: BrandGold.light),
                  const SizedBox(width: Space.s2),
                ],
                // FLEXIBLE (M11-D bilingual QA): at 200% text a long label —
                // "Casse-têtes et mots croisés" — was wider than the screen and
                // overflowed; it now wraps inside its chip.
                Flexible(
                  child: BrandText(
                    tag.label,
                    TypeScale.label.copyWith(fontWeight: FontWeight.w500),
                    BrandGold.textPrimary,
                  ),
                ),
                // THE MISSING TRANSLATION, MARKED. Shown only where the app is
                // running in French and the label is not: a French speaker should
                // be able to tell an untranslated label from our idea of French.
                if (tag.labelLocale != 'fr-CA' &&
                    Localizations.localeOf(context).languageCode == 'fr') ...[
                  const SizedBox(width: Space.s1),
                  BrandText(
                    l10n.interestsUntranslated,
                    TypeScale.caption,
                    BrandGold.textSecondary,
                  ),
                ],
                if (selected) ...[
                  const SizedBox(width: Space.s2),
                  Container(
                    width: 26,
                    height: 26,
                    decoration: const ShapeDecoration(
                      gradient: BrandGold.sheen,
                      shape: CircleBorder(),
                    ),
                    child: const Icon(
                      Icons.check,
                      size: 17,
                      color: BrandGold.onGold,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A category's glyph, found from the tags it holds (the category NAME is a localized label, so it is never the key).
IconData? _categoryIcon(List<InterestTag> tags) {
  for (final tag in tags) {
    final icon = _categoryIcons[tag.code];
    if (icon != null) return icon;
  }
  return null;
}

/// One representative tag per M1 category -> the category's glyph.
const _categoryIcons = <String, IconData>{
  'live_music': Icons.nightlife,
  'hiking': Icons.terrain,
  'cooking': Icons.weekend_outlined,
  'photography': Icons.palette_outlined,
  'gym': Icons.directions_run,
  'museums': Icons.layers_outlined,
  'road_trips': Icons.flight_takeoff,
  'dogs': Icons.diversity_1_outlined,
};

/// The glyph for each M1 tag (0033). Presentation only: a tag the client does not know simply has no glyph.
const _tagIcons = <String, IconData>{
  // Going out
  'live_music': Icons.queue_music,
  'bars_pubs': Icons.sports_bar_outlined,
  'cocktails': Icons.local_bar_outlined,
  'craft_beer': Icons.sports_bar_outlined,
  'wine': Icons.wine_bar_outlined,
  'coffee_shops': Icons.local_cafe_outlined,
  'restaurants': Icons.restaurant,
  'brunch': Icons.brunch_dining_outlined,
  'night_markets': Icons.storefront_outlined,
  'comedy': Icons.theater_comedy_outlined,
  'dancing': Icons.nightlife,
  'karaoke': Icons.mic_external_on_outlined,
  // Outdoors
  'hiking': Icons.hiking,
  'camping': Icons.forest_outlined,
  'cycling': Icons.directions_bike,
  'running': Icons.directions_run,
  'skiing_snowboarding': Icons.downhill_skiing,
  'skating': Icons.ice_skating_outlined,
  'water_sports': Icons.kayaking,
  'fishing': Icons.phishing,
  'climbing': Icons.landscape_outlined,
  'gardening': Icons.yard_outlined,
  'beach': Icons.beach_access_outlined,
  // Staying in
  'cooking': Icons.soup_kitchen_outlined,
  'baking': Icons.bakery_dining_outlined,
  'board_games': Icons.grid_on,
  'video_games': Icons.sports_esports_outlined,
  'puzzles': Icons.extension_outlined,
  'reading': Icons.menu_book_outlined,
  'movies': Icons.movie_outlined,
  'tv_series': Icons.tv,
  'podcasts': Icons.podcasts,
  'diy': Icons.handyman_outlined,
  // Creative
  'photography': Icons.photo_camera_outlined,
  'drawing_painting': Icons.brush_outlined,
  'writing': Icons.edit_outlined,
  'music_making': Icons.headphones_outlined,
  'singing': Icons.mic_none,
  'dance_classes': Icons.music_note_outlined,
  'theatre': Icons.theater_comedy_outlined,
  'film_making': Icons.movie_creation_outlined,
  'crafts': Icons.content_cut,
  'design': Icons.desktop_windows_outlined,
  // Active
  'gym': Icons.fitness_center,
  'yoga': Icons.self_improvement,
  'pilates': Icons.spa_outlined,
  'martial_arts': Icons.sports_martial_arts,
  'team_sports': Icons.groups_outlined,
  'racquet_sports': Icons.sports_tennis,
  'golf': Icons.golf_course,
  'bouldering': Icons.terrain_outlined,
  'swimming': Icons.pool,
  'walking': Icons.directions_walk,
  // Culture and ideas
  'museums': Icons.museum_outlined,
  'galleries': Icons.image_outlined,
  'history': Icons.history_edu_outlined,
  'science': Icons.science_outlined,
  'languages': Icons.translate,
  'architecture': Icons.apartment_outlined,
  'astronomy': Icons.nights_stay_outlined,
  'true_crime': Icons.fingerprint,
  'documentaries': Icons.slideshow_outlined,
  'trivia': Icons.quiz_outlined,
  // Travel and food
  'road_trips': Icons.directions_car_outlined,
  'city_breaks': Icons.location_city_outlined,
  'backpacking': Icons.backpack_outlined,
  'national_parks': Icons.park_outlined,
  'food_markets': Icons.shopping_basket_outlined,
  'street_food': Icons.fastfood_outlined,
  'baking_shows': Icons.live_tv_outlined,
  'vegetarian_cooking': Icons.eco_outlined,
  'bbq': Icons.outdoor_grill_outlined,
  'wine_regions': Icons.wine_bar_outlined,
  // People and pets
  'dogs': Icons.pets,
  'cats': Icons.pets,
  'horses': Icons.pets,
  'volunteering': Icons.volunteer_activism_outlined,
  'community_events': Icons.diversity_3_outlined,
  'festivals': Icons.festival_outlined,
  'house_parties': Icons.celebration_outlined,
  'game_nights': Icons.style_outlined,
  'big_groups': Icons.groups_2_outlined,
  'one_on_one': Icons.people_outline,
  'family_time': Icons.family_restroom,
};
