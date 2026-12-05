/// url_launcher_links.dart — the ONLY file that imports the launcher plugin.
///
/// The same arrangement the calling and push layers have: one file knows the package, and
/// everything else talks to `LinkLauncher`. A widget test cannot open a browser, so without
/// this boundary the refusal paths — the ones that matter — could not be tested at all.
///
/// **It validates again here.** `ExternalLink.parse` has already run by the time anything
/// reaches this class, and this re-parses rather than trusting the caller: the one place a
/// bad URL could still arrive is a code path added later that forgot, and the cost of
/// checking twice is nothing.
library;

import 'package:url_launcher/url_launcher.dart';

import 'external_link.dart';
import 'safety_resources.dart';

class UrlLauncherLinks implements LinkLauncher {
  const UrlLauncherLinks();

  @override
  Future<bool> open(ExternalLink link) async {
    // RE-VALIDATED. Cheap, and the only defence against a future caller that
    // builds an ExternalLink some other way.
    final checked = ExternalLink.parse(link.uri.toString());
    if (checked == null) return false;

    try {
      // EXTERNAL APPLICATION, deliberately. An in-app web view would make a
      // venue's own site look like part of Twinnin, which is exactly the
      // confusion a booking flow must not create: the person needs to know they
      // are dealing with the venue, not with us.
      return await launchUrl(checked.uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // NOTHING COULD HANDLE IT — no browser, no provider app. False, so the
      // caller shows the fallback rather than appearing to have done something.
      return false;
    }
  }
}

/// M9-D. A safety resource's number or site. **Digits only** for a call or a text, so a
/// resource row can only ever reach the dialler or the messages app — and `tel:` opens the
/// DIALLER with the number filled in, never places the call itself (no CALL_PHONE).
class UrlLauncherResources implements ResourceLauncher {
  const UrlLauncherResources();

  static final _digits = RegExp(r'^[0-9]{3,15}$');

  Future<bool> _launch(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> dial(String digits) async =>
      _digits.hasMatch(digits) &&
      await _launch(Uri(scheme: 'tel', path: digits));

  @override
  Future<bool> text(String digits) async =>
      _digits.hasMatch(digits) &&
      await _launch(Uri(scheme: 'sms', path: digits));

  @override
  Future<bool> open(ExternalLink link) => const UrlLauncherLinks().open(link);
}
