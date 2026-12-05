/// venue_display.dart — M9-B. How a provider venue is shown, and what it owes Google.
///
/// **THREE THINGS GOOGLE'S POLICY REQUIRES, and this file is where each one lives** (Google
/// Maps Platform attribution policy and Place Photos page, read 2026-11-17):
///
///   1. **"Google Maps" attribution** wherever Places content is shown outside a Google
///      Map — near the content, in the same visual container, visible and legible, on one
///      line, between 12 and 16sp, in white or `#1F1F1F`, and never translated or restyled.
///      [GoogleMapsAttribution].
///   2. **The photographer's credit** wherever a Places photo is shown, linked to their
///      profile where a link exists. [VenueMediaBand].
///   3. **A route to the source photo on Google Maps**. [VenueMediaBand].
///
/// **Not hidden for minimalism.** The attribution is a line of type, which is what this
/// design system is made of anyway; it costs nothing the composition cannot afford.
///
/// **THE M3 §2.6 MEDIA BAND.** The emphasised option — the one both people chose — gets a
/// full-width band of the venue's own photograph with a warm scrim. It is a BAND: bleed
/// shape, no radius, no border, no shadow, a fixed modest height, and the option's time and
/// details stay in type below it. It sits inside the option rather than becoming a card
/// around it, so the decision stays the subject and the photograph is its setting.
///
/// **No photo is a designed state, not a gap.** Where the provider has no photograph, or
/// it cannot be loaded, there is no band at all and the option renders its typographic
/// treatment — never a stock image of somewhere the person is not going.
library;

import 'package:flutter/widgets.dart';

import '../../design/components/text.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../domain/dates.dart';
import '../../l10n/app_localizations.dart';

/// The "Google Maps" text attribution.
///
/// **Text, not the logo.** Google prefers the logo "whenever possible" and accepts the text
/// "where space is limited". A ruled row on a phone is that case, and the text needs no
/// third-party image asset in the bundle. Recorded as a decision in the M9-B checkpoint.
class GoogleMapsAttribution extends StatelessWidget {
  const GoogleMapsAttribution({super.key});

  /// Google's own product name. NOT a localised string, deliberately: the policy forbids
  /// translating or restyling it, so it never enters the string catalogue where a
  /// translator would reasonably translate it.
  static const _mark = 'Google Maps';

  @override
  Widget build(BuildContext context) {
    final brightness = MediaQuery.platformBrightnessOf(context);
    return Semantics(
      label: _mark,
      excludeSemantics: true,
      child: Text(
        _mark,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
        // BETWEEN 12 AND 16sp AT EVERY TEXT SIZE. Google sets both bounds, so the
        // viewer's scale is honoured up to the policy's ceiling and no further — at
        // 180% a 12sp mark would otherwise render at 21.6.
        textScaler: MediaQuery.textScalerOf(
          context,
        ).clamp(minScaleFactor: 1.0, maxScaleFactor: 16 / 12),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          letterSpacing: 0,
          height: 1.3,
          color: ProviderMarks.googleMaps.of(brightness),
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

/// The emphasised option's photograph, with the photographer's credit and the route to the
/// source photo on Google Maps.
class VenueMediaBand extends StatelessWidget {
  const VenueMediaBand({
    required this.photo,
    required this.onOpenLink,
    this.image,
    super.key,
  });

  final VenuePhoto photo;
  final void Function(String url) onOpenLink;

  /// The image to paint. Defaults to Google's own URL; a golden passes a local image
  /// because a test cannot reach the network.
  final ImageProvider? image;

  /// A band, not a hero: modest and fixed, so the decision stays the subject.
  static const height = 168.0;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final brightness = MediaQuery.platformBrightnessOf(context);
    final author = photo.authors.isEmpty ? null : photo.authors.first;
    final sourceUri = photo.googleMapsUri;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          // BLEED, the media role: no radius, no border, no shadow (rule 22).
          borderRadius: Shapes.bleed,
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image(
                  image: image ?? NetworkImage(photo.uri),
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  // A PHOTO THAT WILL NOT LOAD IS NO PHOTO. The band collapses to
                  // nothing rather than showing a broken frame; the option's type
                  // carries it, exactly as for a venue with no photograph.
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
                // TEXT OVER MEDIA SITS ON A SCRIM, always (rule 26), so its
                // contrast never depends on the photograph.
                DecoratedBox(
                  decoration: BoxDecoration(gradient: Scrims.text(brightness)),
                ),
                if (author != null)
                  Positioned(
                    left: Space.s3,
                    right: Space.s3,
                    bottom: Space.s2,
                    child: _Credit(author: author, onOpenLink: onOpenLink),
                  ),
              ],
            ),
          ),
        ),
        if (sourceUri != null)
          // A QUIET TEXT LINK, not a button: Google requires the route to exist, and
          // the design asks that it not compete with the vote.
          _QuietLink(
            label: l10n.datePhotoOnMaps,
            onTap: () => onOpenLink(sourceUri),
          ),
      ],
    );
  }
}

class _Credit extends StatelessWidget {
  const _Credit({required this.author, required this.onOpenLink});

  final PhotoAuthor author;
  final void Function(String url) onOpenLink;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final uri = author.uri;
    // THE CREDIT IS ALWAYS ON THE DARK SCRIM, so it takes the scrim's ink rather than the
    // page's: over a photograph the page's mode says nothing about the background.
    final credit = Text(
      l10n.datePhotoBy(author.name),
      maxLines: 2,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        // `ink.hi` in its DARK value, because the scrim beneath it is dark in both
        // modes — over a photograph, the page's own mode says nothing.
        color: Inks.hi.dark,
        decoration: TextDecoration.none,
      ),
    );
    if (uri == null) return credit;
    return Semantics(
      link: true,
      label: l10n.datePhotoBy(author.name),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => onOpenLink(uri),
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          // A LINK IS A TOUCH TARGET, even when it is a credit line (CR-031).
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(alignment: Alignment.bottomLeft, child: credit),
        ),
      ),
    );
  }
}

class _QuietLink extends StatelessWidget {
  const _QuietLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TwinninText.caption(label),
        ),
      ),
    ),
  );
}

/// R-2 (M11-G decision 4). The label every sample venue carries, wherever it is shown.
///
/// **A sample venue is never presented as a real listing.** The closed beta uses fixture venues rather than a provider,
/// and a person could otherwise take one for a place that exists as described. One quiet line of type, in the same
/// container as the venue it labels, read by a screen reader as part of it — never colour alone, never an icon alone.
class SampleVenueMark extends StatelessWidget {
  const SampleVenueMark({super.key});

  @override
  Widget build(BuildContext context) =>
      TwinninText.caption(L10n.of(context).dateSampleVenue, ink: InkLevel.mid);
}

/// What an option's venue lines read, whichever source it came from.
///
/// A FIXTURE reads from its own row. A PROVIDER venue reads from details fetched now, and
/// every state that is not "here are the details" is said in words — loading, gone, or
/// could not be loaded — rather than rendered as an empty line.
class VenueLines {
  const VenueLines({
    required this.name,
    required this.address,
    required this.hours,
    required this.price,
    required this.fromProvider,
    required this.retryable,
    this.sample = false,
  });

  final String name;
  final String? address;
  final String? hours;
  final String? price;

  /// True when the lines are Google's content and therefore owe an attribution.
  final bool fromProvider;

  /// True when the details failed in a way worth retrying.
  final bool retryable;

  /// R-2 (M11-G decision 4). True for every venue that is NOT a provider's real listing — the closed beta's sample
  /// venues. Decided from the server's `source`, never from the name. Rendered by [SampleVenueMark].
  final bool sample;

  static VenueLines of(
    L10n l10n,
    DateOption option,
    VenueDetailsResult result,
  ) {
    final venue = option.venue;
    if (venue.source != VenueSource.googlePlaces) {
      return VenueLines(
        name: venue.name,
        address: venue.address,
        // NULL HOURS ARE A REAL ANSWER, said rather than left blank.
        hours: venue.hours ?? l10n.dateHoursUnknown,
        price: null,
        fromProvider: false,
        retryable: false,
        sample: true,
      );
    }

    switch (result.status) {
      case VenueDetailsStatus.ok:
        final d = result.details!;
        final band = d.priceBand;
        final currency = d.currency;
        return VenueLines(
          name: d.name ?? l10n.dateVenueDetailsUnavailable,
          address: d.address,
          hours: d.hoursOn(option.when) ?? l10n.dateHoursUnknown,
          // THE BAND TRAVELS WITH ITS CURRENCY, always, and is never converted.
          price: (band == null || currency == null)
              ? null
              : l10n.dateVenuePriceIn(
                  l10n.dateVenuePrice(band.toString()),
                  currency,
                ),
          fromProvider: true,
          retryable: false,
        );
      case VenueDetailsStatus.stale:
        return VenueLines(
          name: l10n.dateVenueDetailsStale,
          address: l10n.dateVenueDetailsStaleBody,
          hours: null,
          price: null,
          fromProvider: false,
          retryable: false,
        );
      case VenueDetailsStatus.timeout:
      case VenueDetailsStatus.unavailable:
        return VenueLines(
          name: l10n.dateVenueDetailsUnavailable,
          address: null,
          hours: null,
          price: null,
          fromProvider: false,
          retryable: true,
        );
      case VenueDetailsStatus.none:
      case VenueDetailsStatus.loading:
        return VenueLines(
          name: l10n.dateVenueDetailsLoading,
          address: null,
          hours: null,
          price: null,
          fromProvider: false,
          retryable: false,
        );
    }
  }
}
