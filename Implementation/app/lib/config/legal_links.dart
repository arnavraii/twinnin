/// CR-065 — the Terms of Service and Privacy Policy destinations, as BUILD properties.
///
/// None is published yet. Product owner decision (2026-11-27): the Welcome screen's legal footer is HIDDEN until BOTH
/// are configured, so no one is asked to agree to documents that do not exist. Set them at build time:
///   --dart-define=TWINNIN_TERMS_URL=https://…  --dart-define=TWINNIN_PRIVACY_URL=https://…
/// Never invent a URL here. Each is validated by [ExternalLink.parse] (https only); an invalid value counts as absent.
library;

import '../domain/external_link.dart';

abstract final class LegalLinks {
  static const _terms = String.fromEnvironment('TWINNIN_TERMS_URL');
  static const _privacy = String.fromEnvironment('TWINNIN_PRIVACY_URL');

  static ExternalLink? get terms => ExternalLink.parse(_terms);
  static ExternalLink? get privacy => ExternalLink.parse(_privacy);
}
