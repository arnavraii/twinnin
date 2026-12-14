/// Functional completion (2026-11-25): what the You tab's account surfaces need from the app, made
/// reachable from any route without threading it through every constructor.
///
/// * [client]: the account endpoints. Null in a fixture build, and every row that needs it is then
///   ABSENT, never inert.
/// * [locale]: the in-app language choice (AC-07). Null means "follow the device". A choice is
///   kept on the device AND written to the server, because prompt parity (rule 10) and notification
///   copy read the server's copy.
/// * [signOut]: revokes this device's push token, revokes the session server-side, clears the stored
///   session, and restarts the app from a clean state. Nothing from the signed-out account survives
///   in memory, because every controller is rebuilt.
library;

import '../domain/verification.dart';
import '../domain/in_call.dart';
import 'dart:async';

import 'package:flutter/widgets.dart';

import '../domain/profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/account.dart';
import '../domain/entitlements.dart';
import '../domain/result.dart';
import '../features/onboarding/profile_controller.dart';
import '../features/play/game_now.dart';

class LocaleChoice extends ValueNotifier<Locale?> {
  LocaleChoice() : super(null);

  static const _key = 'twinnin.locale_choice';

  /// Reads the stored choice. A storage failure means "follow the device" (it is a convenience,
  /// and the server keeps the authoritative copy).
  Future<void> restore() async {
    try {
      final tag = (await SharedPreferences.getInstance()).getString(_key);
      if (tag != null && shippingLocales.contains(tag)) {
        value = localeFromTag(tag);
      }
    } catch (_) {}
  }

  Future<void> choose(String tag) async {
    value = localeFromTag(tag);
    try {
      await (await SharedPreferences.getInstance()).setString(_key, tag);
    } catch (_) {}
  }

  /// Signing out forgets the choice with everything else.
  Future<void> forget() async {
    value = null;
    try {
      await (await SharedPreferences.getInstance()).remove(_key);
    } catch (_) {}
  }

  /// The locale the server should hold: the choice, or the device's.
  String get effectiveTag => value == null ? deviceLocaleTag() : tagOf(value!);
}

class AccountScope extends InheritedWidget {
  const AccountScope({
    required this.client,
    required this.locale,
    required this.signOut,
    this.profile,
    this.gameNow,
    this.reactions,
    this.callGames,
    this.photosOf,
    this.entitlements,
    this.verification,
    required super.child,
    super.key,
  });

  final AccountClient? client;
  final LocaleChoice locale;
  final Future<void> Function() signOut;

  /// The profile controller, for AC-02/AC-03 editing after onboarding. Null in a fixture build.
  final ProfileController? profile;

  /// Game Now (FDD 5.5). Null in a fixture build, where the Play hub then offers no Game Now row.
  final GameNowClient? gameNow;

  /// PL-22 round reactions. Null in a fixture build, where the stage shows no reaction strip.
  final ReactionsClient? reactions;

  /// In-call games (2026-11-26). Null in a fixture build, where a call offers no game.
  final CallGameClient? callGames;

  /// TWINNIN UI redesign §3.3: another person's APPROVED photos, through the existing `media-list` endpoint (the
  /// server decides what may be seen). Used for avatars. Null in a fixture build, where avatars show the initial.
  final Future<Result<List<ProfilePhoto>>> Function(String userId)? photosOf;

  /// Unified profile redesign (2026-12-05): the person's OWN entitlements as the SERVER reports them, for the
  /// Membership page to SHOW — never to decide anything (rule 6, M10-A). Null in a fixture build.
  final EntitlementsClient? entitlements;

  /// CR-085: video selfie verification (built disabled). Null with no server.
  final VerificationClient? verification;

  static AccountScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AccountScope>();

  /// After sign-in or resume: if the server's locale differs from the one this device uses, the
  /// server is told. Best effort and silent: a failure leaves the server's copy as it was.
  static Future<void> syncServerLocale(
    AccountClient client,
    LocaleChoice choice,
  ) async {
    final r = await client.settings();
    if (r case Ok<AccountSettings>(
      :final value,
    ) when value.locale != choice.effectiveTag) {
      unawaited(client.setLocale(choice.effectiveTag));
    }
  }

  @override
  bool updateShouldNotify(AccountScope old) =>
      client != old.client ||
      locale != old.locale ||
      signOut != old.signOut ||
      profile != old.profile ||
      gameNow != old.gameNow ||
      verification != old.verification;
}
