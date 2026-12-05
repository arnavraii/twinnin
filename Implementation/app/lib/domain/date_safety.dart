/// date_safety.dart — M9-C. Calendar, trusted-contact sharing, the safety check-in, and
/// "How did it go?".
///
/// **NOTHING HERE DECIDES ANYTHING** (rule 6). Whether a check-in may be set, when it
/// escalates, whether a contact is told, whether feedback is open — each is the server's.
/// The client sends what the person chose and renders what comes back.
///
/// **Two of these four never touch the server at all.** Adding a date to a calendar and
/// sharing it with someone hand the person's own approved details to the person's own apps
/// through [DateActions]; Twinnin stores nothing and sends nothing for either.
///
/// **A check-in is private.** Nothing in this file can read another person's, and the
/// server answers "not found" for one that is not yours.
library;

import 'package:flutter/services.dart';

import 'api_transport.dart';
import 'result.dart';

enum CheckinState { scheduled, due, notified, acknowledged, cancelled }

CheckinState checkinStateFrom(String? raw) => switch (raw) {
  'due' => CheckinState.due,
  'notified' => CheckinState.notified,
  'acknowledged' => CheckinState.acknowledged,
  'cancelled' => CheckinState.cancelled,
  _ => CheckinState.scheduled,
};

enum ContactChannel { sms, email }

/// M9-D. Whether the trusted contact has AGREED. Naming somebody is not their consent: only
/// `confirmed` can ever be told anything, and the person is shown which state applies.
enum ContactState { pending, confirmed, declined, expired, revoked }

ContactState? contactStateFrom(String? raw) => switch (raw) {
  'pending' => ContactState.pending,
  'confirmed' => ContactState.confirmed,
  'declined' => ContactState.declined,
  'expired' => ContactState.expired,
  'revoked' => ContactState.revoked,
  _ => null,
};

/// The person's own check-in, as the server describes it.
class DateCheckin {
  const DateCheckin({
    required this.id,
    required this.state,
    required this.dueAt,
    required this.alertAt,
    required this.reminderAt,
    required this.graceMinutes,
    required this.contactName,
    required this.contactHint,
    required this.shareTime,
    required this.shareVenue,
    required this.notifiedAt,
    required this.resolutionPending,
    this.contactState,
  });

  final String id;
  final CheckinState state;
  final DateTime dueAt;
  final DateTime alertAt;

  /// When the reminder push will actually arrive. LATER than [dueAt] when the person's own
  /// quiet hours hold it (FDD A7), and NULL when push is off — both said on the surface.
  final DateTime? reminderAt;
  final int graceMinutes;

  /// Null once the purpose has ended and the server has deleted it.
  final String? contactName;

  /// The address, MASKED by the server. The whole address never comes back.
  final String? contactHint;
  final bool shareTime;
  final bool shareVenue;
  final DateTime? notifiedAt;

  /// The contact was told and is owed "they have checked in".
  final bool resolutionPending;

  /// M9-D: whether the contact has agreed — from the server, never inferred.
  final ContactState? contactState;

  bool get live =>
      state == CheckinState.scheduled ||
      state == CheckinState.due ||
      state == CheckinState.notified;

  /// The moment the surface should ask "Are you OK?" — the person's own time has come.
  bool askNow(DateTime now) =>
      (state == CheckinState.due || state == CheckinState.notified) ||
      (state == CheckinState.scheduled && !now.isBefore(dueAt));
}

/// What the person chose, sent once.
class CheckinRequest {
  const CheckinRequest({
    required this.planId,
    required this.dueAt,
    required this.graceMinutes,
    required this.senderName,
    required this.contactName,
    required this.channel,
    required this.address,
    required this.contactLocale,
    required this.shareTime,
    required this.shareVenue,
  });

  final String planId;
  final DateTime dueAt;
  final int graceMinutes;
  final String senderName;
  final String contactName;
  final ContactChannel channel;
  final String address;
  final String contactLocale;
  final bool shareTime;
  final bool shareVenue;
}

enum SecondDateIntent { again, notAgain, unsure }

SecondDateIntent? intentFrom(String? raw) => switch (raw) {
  'again' => SecondDateIntent.again,
  'not_again' => SecondDateIntent.notAgain,
  'unsure' => SecondDateIntent.unsure,
  _ => null,
};

String intentWire(SecondDateIntent i) => switch (i) {
  SecondDateIntent.again => 'again',
  SecondDateIntent.notAgain => 'not_again',
  SecondDateIntent.unsure => 'unsure',
};

/// The check-in form's values, in minutes — read from the SAME policy rows the server
/// enforces (`app.date_schedule_settings`, 0072). The client holds no copy of these: a form
/// built from compiled-in numbers would disagree with the server the first time a row changed.
class CheckinSettings {
  const CheckinSettings({
    required this.graceDefault,
    required this.graceChoices,
    required this.dueDefaultAfterDate,
  });

  factory CheckinSettings.fromJson(Map<String, dynamic> j) => CheckinSettings(
    graceDefault: (j['grace_default'] as num).toInt(),
    graceChoices: [
      for (final m in j['grace_choices'] as List) (m as num).toInt(),
    ],
    dueDefaultAfterDate: Duration(
      minutes: (j['due_default_after'] as num).toInt(),
    ),
  );

  final int graceDefault;
  final List<int> graceChoices;

  /// The suggested check-in time, after the date starts. The person changes it.
  final Duration dueDefaultAfterDate;
}

class DateFeedback {
  const DateFeedback({required this.eligible, required this.intent});

  /// Open only after a confirmed date has happened — the server's answer.
  final bool eligible;

  /// The person's OWN answer, final once given. Never the other person's.
  final SecondDateIntent? intent;
}

abstract class DateSafetyClient {
  Future<Result<DateCheckin?>> checkin({required String planId});

  /// The form's policy values (0072).
  Future<Result<CheckinSettings>> settings();
  Future<Result<void>> schedule(CheckinRequest request);

  /// [cancel] before the time withdraws it; after an alert, both mean "I'm OK" and the
  /// contact is told so.
  Future<Result<void>> resolve({
    required String checkinId,
    bool cancel = false,
  });
  Future<Result<DateFeedback>> feedback({required String planId});
  Future<Result<DateFeedback>> recordFeedback({
    required String planId,
    required SecondDateIntent intent,
  });
}

class HttpDateSafetyClient implements DateSafetyClient {
  HttpDateSafetyClient(this._api);

  final ApiTransport _api;

  @override
  Future<Result<DateCheckin?>> checkin({required String planId}) async {
    final r = await _api.callFunction(
      'dates-checkin',
      body: {'action': 'view', 'plan_id': planId},
    );
    return switch (r) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        value['checkin'] == null
            ? null
            : _checkin(value['checkin'] as Map<String, dynamic>),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<CheckinSettings>> settings() async {
    final r = await _api.callFunction(
      'dates-checkin',
      body: {'action': 'settings'},
    );
    return switch (r) {
      Ok<Map<String, dynamic>>(:final value)
          when value['settings'] is Map<String, dynamic> =>
        Result.ok(
          CheckinSettings.fromJson(value['settings'] as Map<String, dynamic>),
        ),
      Ok<Map<String, dynamic>>() => Result.failure(
        const DomainFailure(
          kind: FailureKind.unavailable,
          code: 'settings_unavailable',
        ),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<void>> schedule(CheckinRequest q) async {
    final r = await _api.callFunction(
      'dates-checkin',
      body: {
        'action': 'schedule',
        'plan_id': q.planId,
        // UTC ON THE WIRE; the server resolves everything else in the person's own zone.
        'due_at': q.dueAt.toUtc().toIso8601String(),
        'grace_minutes': q.graceMinutes,
        'sender_name': q.senderName.trim(),
        'contact_name': q.contactName.trim(),
        'contact_channel': q.channel.name,
        'contact_address': q.address.trim(),
        'contact_locale': q.contactLocale,
        'share_time': q.shareTime,
        'share_venue': q.shareVenue,
      },
    );
    return r.map((_) {});
  }

  @override
  Future<Result<void>> resolve({
    required String checkinId,
    bool cancel = false,
  }) async {
    final r = await _api.callFunction(
      'dates-checkin',
      body: {'action': cancel ? 'cancel' : 'ok', 'checkin_id': checkinId},
    );
    return r.map((_) {});
  }

  @override
  Future<Result<DateFeedback>> feedback({required String planId}) async {
    final r = await _api.callFunction(
      'dates-feedback',
      body: {'action': 'view', 'plan_id': planId},
    );
    return switch (r) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        DateFeedback(
          eligible: value['eligible'] == true,
          intent: intentFrom(value['intent'] as String?),
        ),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<DateFeedback>> recordFeedback({
    required String planId,
    required SecondDateIntent intent,
  }) async {
    final r = await _api.callFunction(
      'dates-feedback',
      body: {
        'action': 'record',
        'plan_id': planId,
        'intent': intentWire(intent),
      },
    );
    return switch (r) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        DateFeedback(
          eligible: true,
          intent: intentFrom(value['intent'] as String?),
        ),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  DateCheckin _checkin(Map<String, dynamic> c) => DateCheckin(
    id: c['checkin_id'] as String,
    state: checkinStateFrom(c['state'] as String?),
    dueAt: DateTime.parse(c['due_at'] as String).toLocal(),
    alertAt: DateTime.parse(c['alert_at'] as String).toLocal(),
    reminderAt: c['reminder_at'] == null
        ? null
        : DateTime.parse(c['reminder_at'] as String).toLocal(),
    graceMinutes: (c['grace_minutes'] as num).toInt(),
    contactName: c['contact_name'] as String?,
    contactHint: c['contact_hint'] as String?,
    shareTime: c['share_time'] == true,
    shareVenue: c['share_venue'] == true,
    notifiedAt: c['notified_at'] == null
        ? null
        : DateTime.parse(c['notified_at'] as String).toLocal(),
    resolutionPending: c['resolution_pending'] == true,
    contactState: contactStateFrom(c['contact_state'] as String?),
  );
}

/// A calendar entry the person is about to save in THEIR calendar app.
class CalendarEntry {
  const CalendarEntry({
    required this.title,
    required this.begin,
    required this.end,
    required this.location,
  });

  final String title;
  final DateTime begin;
  final DateTime end;
  final String location;
}

/// Hands approved details to the person's own apps. Returns false when nothing on the
/// device could take them, so the surface can say so rather than appear to have worked.
abstract class DateActions {
  Future<bool> addToCalendar(CalendarEntry entry);
  Future<bool> shareText(String text);
}

/// Android, through `ca.twinnin/date_actions`. **iOS gets the same channel when the build
/// moves to macOS** (rule 72); until then the channel is missing there and the surface
/// shows its fallback.
class ChannelDateActions implements DateActions {
  const ChannelDateActions({MethodChannel channel = _channel}) : _c = channel;

  static const _channel = MethodChannel('ca.twinnin/date_actions');
  final MethodChannel _c;

  @override
  Future<bool> addToCalendar(CalendarEntry e) => _call('calendar', {
    'title': e.title,
    'begin': e.begin.millisecondsSinceEpoch,
    'end': e.end.millisecondsSinceEpoch,
    'location': e.location,
  });

  @override
  Future<bool> shareText(String text) => _call('share', {'text': text});

  Future<bool> _call(String method, Map<String, Object?> args) async {
    try {
      return await _c.invokeMethod<bool>(method, args) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
