/// Resolves a distance **band key** to localised copy.
///
/// This is the only place a band becomes words, and it is deliberately total
/// over the known keys with a neutral fallback — an unrecognised key renders as
/// nothing rather than as the raw key, because `distance.under_5km` leaking into
/// the UI would be both untranslated and a disclosure of our internal banding.
///
/// There is no overload taking a number, and there must never be one. The server
/// does not send a distance (rule 43), so a function that could render one would
/// only ever be fed a value the client had invented.
library;

import 'app_localizations.dart';

extension DistanceBandCopy on L10n {
  String distanceBand(String? key) => switch (key) {
    'distance.under_5km' => distanceUnder5,
    'distance.5_10km' => distance5to10,
    'distance.10_25km' => distance10to25,
    'distance.25_50km' => distance25to50,
    'distance.over_50km' => distanceOver50,
    // Null covers both "we do not know" and "they hid it" (D-M5-10). Rendering
    // the same empty string for both is what stops the privacy control from
    // becoming a visible signal.
    _ => distanceUnknown,
  };
}
