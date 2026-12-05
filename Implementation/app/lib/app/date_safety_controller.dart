/// date_safety_controller.dart — M9-C. The state of a confirmed date's after-care surfaces.
///
/// **It decides nothing** (rule 6). Whether a check-in may be set, when it escalates and
/// whether feedback is open all arrive from the server; every action re-reads the
/// authoritative answer rather than patching a local copy.
///
/// **Its failures are its own.** A check-in that could not be loaded does not fail the date
/// plan, and a calendar that could not be opened does not fail anything — each says so where
/// the control was.
library;

import 'package:flutter/foundation.dart';

import '../domain/date_safety.dart';
import '../domain/result.dart';
import '../observability/analytics.dart';

class DateSafetyController extends ChangeNotifier {
  DateSafetyController({
    required DateSafetyClient client,
    DateActions? actions,
    Analytics? analytics,
  }) : _client = client,
       _actions = actions ?? const ChannelDateActions(),
       _analytics = analytics ?? const ConsoleAnalytics();

  final DateSafetyClient _client;
  final DateActions _actions;
  final Analytics _analytics;

  String? _planId;

  DateCheckin? _checkin;
  DateCheckin? get checkin => _checkin;

  /// The form's values from server policy; null until read, and the form is not offered
  /// without them rather than falling back to numbers of its own.
  CheckinSettings? _settings;
  CheckinSettings? get settings => _settings;

  DateFeedback _feedback = const DateFeedback(eligible: false, intent: null);
  DateFeedback get feedback => _feedback;

  /// The server's refusal code for the last check-in action, for a surface that wants to say
  /// which rule applied.
  String? checkinFailure;

  /// Set when a calendar or share hand-off found nothing on the device to take it.
  bool actionUnavailable = false;

  bool _busy = false;
  bool get busy => _busy;

  Future<void> load(String planId) async {
    _planId = planId;
    final c = await _client.checkin(planId: planId);
    if (c case Ok<DateCheckin?>(:final value)) _checkin = value;
    final f = await _client.feedback(planId: planId);
    if (f case Ok<DateFeedback>(:final value)) _feedback = value;
    if (_settings == null) {
      final s = await _client.settings();
      if (s case Ok<CheckinSettings>(:final value)) _settings = value;
    }
    notifyListeners();
  }

  Future<bool> schedule(CheckinRequest request) async {
    _busy = true;
    checkinFailure = null;
    notifyListeners();
    final r = await _client.schedule(request);
    _busy = false;
    switch (r) {
      case Ok<void>():
        await load(request.planId);
        return true;
      case Failure<void>(:final failure):
        checkinFailure = failure.code;
        notifyListeners();
        return false;
    }
  }

  /// "I'm OK", or — before the time — turning it off.
  Future<void> resolve({bool cancel = false}) async {
    final c = _checkin;
    final planId = _planId;
    if (c == null || planId == null) return;
    _busy = true;
    notifyListeners();
    await _client.resolve(checkinId: c.id, cancel: cancel);
    _busy = false;
    await load(planId);
  }

  Future<void> recordFeedback(SecondDateIntent intent) async {
    final planId = _planId;
    if (planId == null) return;
    final r = await _client.recordFeedback(planId: planId, intent: intent);
    if (r case Ok<DateFeedback>(:final value)) {
      _feedback = value;
      // THAT, NEVER WHAT: the event carries no answer (rule 50).
      _analytics.record(AnalyticsEvent('post_date_feedback'));
    }
    notifyListeners();
  }

  Future<void> addToCalendar(CalendarEntry entry) async {
    actionUnavailable = !await _actions.addToCalendar(entry);
    notifyListeners();
  }

  Future<void> share(String text) async {
    actionUnavailable = !await _actions.shareText(text);
    notifyListeners();
  }

  /// Seeds a GOLDEN or a widget test, with no round trip.
  @visibleForTesting
  void debugSeed({
    DateCheckin? checkin,
    DateFeedback? feedback,
    String? planId,
  }) {
    _checkin = checkin;
    if (feedback != null) _feedback = feedback;
    _planId = planId;
  }
}
