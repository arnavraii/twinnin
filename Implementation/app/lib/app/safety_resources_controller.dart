/// safety_resources_controller.dart — M9-D. Loads the safety resources and keeps the last copy.
///
/// **NEVER EMPTY BECAUSE THE NETWORK IS.** A failed load falls back to the copy saved on the
/// device and says when it was saved; only with no copy at all does the screen say it could
/// not load — and even then it still tells the person to call their local emergency number.
///
/// It decides nothing about which resources apply: that is the server's (rule 6).
library;

import 'package:flutter/foundation.dart';

import '../domain/result.dart';
import '../domain/safety_resources.dart';
import '../observability/analytics.dart';

enum ResourcesStatus { loading, ready, saved, unavailable }

enum ResourceAction { call, text, web }

class SafetyResourcesController extends ChangeNotifier {
  SafetyResourcesController({
    required SafetyResourcesClient client,
    required ResourceStore store,
    required ResourceLauncher launcher,
    Analytics? analytics,
    DateTime Function()? clock,
  }) : _client = client,
       _store = store,
       _launcher = launcher,
       _analytics = analytics ?? const ConsoleAnalytics(),
       _clock = clock ?? DateTime.now;

  final SafetyResourcesClient _client;
  final ResourceStore _store;
  final ResourceLauncher _launcher;
  final Analytics _analytics;
  final DateTime Function() _clock;

  ResourcesStatus status = ResourcesStatus.loading;
  SafetyResources? resources;

  /// When the shown copy was saved, if it came from the device rather than the server.
  DateTime? savedAt;

  /// Set when a call, text or link found nothing on the device to take it.
  bool actionFailed = false;

  /// [planId] adds the confirmed date's jurisdiction when it differs from home. The device
  /// copy is kept per SCOPE — the person's own list, and the last date list — never per plan.
  Future<void> load({String? planId, String entry = 'connection'}) async {
    status = ResourcesStatus.loading;
    notifyListeners();
    _analytics.record(
      AnalyticsEvent('safety_resources_viewed', properties: {'entry': entry}),
    );
    final scope = planId == null ? 'home' : 'date';
    final r = await _client.load(planId: planId);
    switch (r) {
      case Ok<SafetyResources>(:final value):
        resources = value;
        savedAt = null;
        status = ResourcesStatus.ready;
        await _store.write(scope, value, _clock());
      case Failure<SafetyResources>():
        final saved = await _store.read(scope) ?? await _store.read('home');
        if (saved != null) {
          resources = saved.resources;
          savedAt = saved.savedAt;
          status = ResourcesStatus.saved;
        } else {
          status = ResourcesStatus.unavailable;
        }
    }
    notifyListeners();
  }

  Future<void> use(SafetyResource r, ResourceAction action) async {
    actionFailed = false;
    // THE ACTION ONLY — not the number, the name, or even the TYPE: that somebody reached
    // for a crisis line is a health signal, and "a call was started" is enough to know the
    // surface works.
    _analytics.record(
      AnalyticsEvent(
        'safety_resource_used',
        properties: {'action': action.name},
      ),
    );
    final ok = switch (action) {
      ResourceAction.call => r.phone != null && await _launcher.dial(r.phone!),
      ResourceAction.text => r.sms != null && await _launcher.text(r.sms!),
      ResourceAction.web => r.url != null && await _launcher.open(r.url!),
    };
    if (!ok) {
      actionFailed = true;
      notifyListeners();
    }
  }
}
