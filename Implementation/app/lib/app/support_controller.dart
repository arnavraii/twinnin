/// support_controller.dart — M10-D. Help & support (AC-13): the person's cases and one thread.
///
/// It decides nothing — not whether the person may ask (they always may), not a case's status
/// (the server's). Analytics record THAT something happened, never a body (rule 50).
library;

import 'package:flutter/foundation.dart';

import '../domain/result.dart';
import '../domain/support.dart';
import '../observability/analytics.dart';

class SupportController extends ChangeNotifier {
  SupportController({required SupportClient client, Analytics? analytics})
    : _client = client,
      _analytics = analytics ?? const ConsoleAnalytics();

  final SupportClient _client;
  final Analytics _analytics;

  Async<List<SupportCaseSummary>> cases = const Async.loading();
  Async<SupportThread>? thread;
  bool busy = false;

  /// The server's refusal code for the last send, if any — chooses the copy, never shown raw.
  String? sendFailure;

  Future<void> load() async {
    cases = const Async.loading();
    notifyListeners();
    cases = switch (await _client.mine()) {
      Ok(:final value) => Async.data(value),
      Failure(:final failure) => Async.error(failure),
    };
    notifyListeners();
  }

  Future<void> openThread(String caseId) async {
    thread = const Async.loading();
    notifyListeners();
    thread = switch (await _client.thread(caseId)) {
      Ok(:final value) => Async.data(value),
      Failure(:final failure) => Async.error(failure),
    };
    notifyListeners();
  }

  /// Returns the new case id, or null when the server refused or could not be reached.
  Future<String?> open(SupportCategory category, String body) async {
    busy = true;
    sendFailure = null;
    notifyListeners();
    final r = await _client.open(category, body.trim());
    busy = false;
    String? id;
    switch (r) {
      case Ok(:final value):
        id = value;
        _analytics.record(
          AnalyticsEvent(
            'support.case_opened',
            properties: {'category': category.key},
          ),
        );
        await load();
      case Failure(:final failure):
        sendFailure = failure.code;
    }
    notifyListeners();
    return id;
  }

  Future<bool> reply(String caseId, String body) async {
    busy = true;
    sendFailure = null;
    notifyListeners();
    final r = await _client.reply(caseId, body.trim());
    busy = false;
    final ok = r is Ok;
    if (ok) {
      _analytics.record(AnalyticsEvent('support.replied'));
      await openThread(caseId);
    } else {
      sendFailure = (r as Failure).failure.code;
    }
    notifyListeners();
    return ok;
  }
}
