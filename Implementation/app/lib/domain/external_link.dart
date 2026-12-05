/// external_link.dart — M9-B. What may be handed to another app, and what may not.
///
/// **EVERY EXTERNAL URL IS VALIDATED BEFORE LAUNCH**, even though the server already
/// refuses to store a non-https one. Two independent checks is not duplication here: the
/// server's constraint governs what we store, and this governs what we LAUNCH — and the
/// two differ the moment a URL arrives from a provider response rather than our own table.
///
/// **What is refused, and why each one matters:**
///
///   * anything but `https` — `javascript:` executes, `file:` reads the device, `intent:`
///     reaches other apps' internals, and `http:` is a downgrade somebody else chose for
///     the person;
///   * credentials in the authority (`https://user:pass@…`), which browsers render in a
///     way that makes the real host hard to see;
///   * an empty or malformed host.
///
/// **It does not try to decide whether a site is trustworthy.** That is not a judgement a
/// URL parser can make, and pretending otherwise would be worse than not trying: the
/// product says where it is sending somebody and lets them decide.
library;

/// A link the product is willing to open, or `null`.
class ExternalLink {
  const ExternalLink._(this.uri, this.host);

  final Uri uri;

  /// The host, for a surface that shows somebody where they are about to go.
  final String host;

  /// Parses and validates. Returns null for anything that must not be launched.
  static ExternalLink? parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;

    final uri = Uri.tryParse(raw.trim());
    if (uri == null) return null;

    // HTTPS ONLY. Not a preference — every other scheme on this list does
    // something to the device rather than showing a page.
    if (uri.scheme != 'https') return null;

    if (!uri.hasAuthority || uri.host.isEmpty) return null;

    // CREDENTIALS IN THE AUTHORITY are how a link is made to look like one host
    // while going to another.
    if (uri.userInfo.isNotEmpty) return null;

    return ExternalLink._(uri, uri.host);
  }
}

/// Opens an external link. Separated behind an interface so the whole launch path is
/// testable: a widget test cannot open a browser, and a product that only tested this on a
/// device would never test the refusals at all.
abstract class LinkLauncher {
  /// Returns false when nothing could handle it — a device with no browser, a provider app
  /// that is not installed. The caller shows the fallback rather than failing silently.
  Future<bool> open(ExternalLink link);
}
