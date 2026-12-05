/// push_test.dart — M8-C. The registration lifecycle, without a device.
///
/// WHY THESE EXIST. The push path is the one part of this client whose real
/// behaviour needs a handset, a Google project and a network — which is exactly
/// why its LOGIC must be testable without them. Everything here is about
/// decisions the client makes: when it asks for permission, what it does with a
/// refusal, whether a rotated token re-registers, and what a tapped
/// notification is allowed to mean.
///
/// WHAT IS NOT HERE, deliberately: delivery. Whether Google accepts a message
/// and a device receives it is proven on the device against the real provider,
/// and no amount of faking here would say anything about it.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/push_controller.dart';
import 'package:twinnin/app/push_offer_memory.dart';
import 'package:twinnin/domain/notifications.dart';
import 'package:twinnin/domain/push.dart';
import 'package:twinnin/domain/result.dart';

void main() {
  group(
    'M11-F — the platform is never asked at launch; it is offered after a match',
    () {
      test(
        'launch re-registration (prompt: false) never raises the dialog when undecided',
        () async {
          final tokens = _FakeTokens(current: PushPermission.undetermined);
          final client = _RecordingClient();
          final c = PushController(
            client: client,
            factory: () async => tokens,
            offerMemory: _Memory(),
          );

          await c.enable(prompt: false);

          expect(
            tokens.asked,
            0,
            reason: 'a launch must never request the platform permission',
          );
          expect(client.registered, isEmpty);
          expect(c.state, PushState.notAsked);
        },
      );

      test(
        'positive control: where the platform already said yes, launch re-registers silently',
        () async {
          final tokens = _FakeTokens(current: PushPermission.granted);
          final client = _RecordingClient();
          final c = PushController(
            client: client,
            factory: () async => tokens,
            offerMemory: _Memory(),
          );

          await c.enable(prompt: false);

          expect(tokens.asked, 0);
          expect(client.registered, ['tok-1']);
        },
      );

      test(
        'after a match: offered once while undecided; Not now asks nothing and is remembered',
        () async {
          final tokens = _FakeTokens(current: PushPermission.undetermined);
          final memory = _Memory();
          final c = PushController(
            client: _RecordingClient(),
            factory: () async => tokens,
            offerMemory: memory,
          );

          await c.noteMatch(pushPreferred: true);
          expect(c.offerDue, isTrue);

          await c.declineOffer();
          expect(c.offerDue, isFalse);
          expect(
            tokens.asked,
            0,
            reason: '"Not now" never shows the system dialog',
          );

          await c.noteMatch(pushPreferred: true);
          expect(
            c.offerDue,
            isFalse,
            reason: 'the offer is made once, never a nag',
          );
        },
      );

      test(
        'Turn on notifications is the moment the platform is asked',
        () async {
          final tokens = _FakeTokens(current: PushPermission.undetermined);
          final client = _RecordingClient();
          final c = PushController(
            client: client,
            factory: () async => tokens,
            offerMemory: _Memory(),
          );

          await c.noteMatch(pushPreferred: true);
          await c.acceptOffer();

          expect(tokens.asked, 1);
          expect(client.registered, ['tok-1']);
        },
      );

      test(
        'no offer when push is switched off, already granted, or already refused',
        () async {
          for (final (current, preferred) in [
            (PushPermission.undetermined, false),
            (PushPermission.granted, true),
            (PushPermission.denied, true),
          ]) {
            final c = PushController(
              client: _RecordingClient(),
              factory: () async => _FakeTokens(current: current),
              offerMemory: _Memory(),
            );
            await c.noteMatch(pushPreferred: preferred);
            expect(
              c.offerDue,
              isFalse,
              reason: '$current / preferred=$preferred',
            );
          }
        },
      );
    },
  );

  group('M8-C — the device registration lifecycle', () {
    test('a refusal registers nothing, and is not an error', () async {
      final tokens = _FakeTokens(permission: PushPermission.denied);
      final client = _RecordingClient();
      final controller = PushController(
        client: client,
        factory: () async => tokens,
      );

      await controller.enable();

      expect(controller.state, PushState.refused);
      expect(client.registered, isEmpty, reason: 'nothing may be registered');
      expect(
        controller.lastError,
        isNull,
        reason: 'a refusal is not a failure',
      );
    });

    test('no token registers nothing', () async {
      // A DEVICE WITHOUT PLAY SERVICES is a real case, not an error case. The
      // person is unreachable by push and everything else still works.
      final controller = PushController(
        client: _RecordingClient(),
        factory: () async => _FakeTokens(token: null),
      );

      await controller.enable();

      expect(controller.state, PushState.notAsked);
      expect(controller.registeredToken, isNull);
    });

    test('a token is handed to OUR server, and nowhere else', () async {
      final client = _RecordingClient();
      final controller = PushController(
        client: client,
        factory: () async => _FakeTokens(token: 'tok-1'),
      );

      await controller.enable();

      expect(controller.state, PushState.registered);
      expect(client.registered, ['tok-1']);
      expect(client.platforms, ['android']);
    });

    test(
      'the server may refuse, and the client says so rather than retrying',
      () async {
        // THE SERVER DECIDES whether a device may be registered — an account that
        // is not eligible has no business receiving notifications (rule 14). A
        // client that retried or pretended would be a second opinion.
        final client = _RecordingClient(
          failure: const DomainFailure(
            kind: FailureKind.unavailable,
            code: 'not_eligible',
          ),
        );
        final controller = PushController(
          client: client,
          factory: () async => _FakeTokens(token: 'tok-1'),
        );

        await controller.enable();

        expect(controller.state, PushState.failed);
        expect(controller.lastError, 'not_eligible');
        expect(client.registered, ['tok-1'], reason: 'tried exactly once');
      },
    );

    test('a rotated token re-registers on its own', () async {
      // THE QUIET FAILURE THIS PREVENTS. A token changes after a restore or a
      // reinstall, with nobody tapping anything. A client that read it once at
      // install would keep working for days and then silently stop.
      final tokens = _FakeTokens(token: 'tok-1');
      final client = _RecordingClient();
      final controller = PushController(
        client: client,
        factory: () async => tokens,
      );
      await controller.enable();

      tokens.rotate('tok-2');
      await Future<void>.delayed(Duration.zero);

      expect(client.registered, ['tok-1', 'tok-2']);
      expect(controller.registeredToken, 'tok-2');
    });

    test('subscription happens before the first read', () async {
      // A token can arrive on the refresh stream between asking and answering.
      // A listener attached afterwards misses exactly the registration that
      // matters, and the device is never registered at all.
      final tokens = _FakeTokens(token: 'tok-1', rotateDuringRead: 'tok-early');
      final client = _RecordingClient();
      await PushController(
        client: client,
        factory: () async => tokens,
      ).enable();

      expect(client.registered, contains('tok-early'));
    });
  });

  group('M8-C — a notification is not a capability', () {
    test('a tap is HELD until something can honour it', () async {
      // A cold-start tap is delivered before there is a navigator or an
      // account. Holding it is what makes the tap survive the launch it caused.
      final tokens = _FakeTokens(token: 'tok-1');
      final controller = PushController(
        client: _RecordingClient(),
        factory: () async => tokens,
      );
      await controller.enable();

      tokens.tap(
        const PushOpen(
          notificationClass: 'chat.message',
          conversationId: 'conv-1',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(controller.pendingOpen?.conversationId, 'conv-1');
      expect(controller.takePendingOpen()?.conversationId, 'conv-1');
      expect(
        controller.pendingOpen,
        isNull,
        reason: 'honoured once, not twice',
      );
    });

    test('a foreground message is counted, and opens nothing', () async {
      // THE PRODUCT DECISION: the person is holding the phone with the app
      // open, and the surfaces they are looking at already refresh from the
      // server. A banner here would be an interruption about something already
      // on screen. Counting it is what lets a device test tell "delivered and
      // deliberately silent" apart from "never arrived".
      final tokens = _FakeTokens(token: 'tok-1');
      final controller = PushController(
        client: _RecordingClient(),
        factory: () async => tokens,
      );
      await controller.enable();

      tokens.foreground(
        const PushOpen(
          notificationClass: 'chat.message',
          conversationId: 'conv-1',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(controller.foregroundArrivals, 1);
      expect(controller.pendingOpen, isNull, reason: 'it must not navigate');
    });
  });

  group('M8-C — sign-out', () {
    test(
      'discards the token at the provider as well as at the server',
      () async {
        // BOTH HALVES. A handed-on phone should be neither addressable by the
        // provider nor registered in a table it can no longer read.
        final tokens = _FakeTokens(token: 'tok-1');
        final controller = PushController(
          client: _RecordingClient(),
          factory: () async => tokens,
        );
        await controller.enable();

        await controller.disable();

        expect(tokens.discarded, isTrue);
        expect(controller.registeredToken, isNull);
        expect(controller.state, PushState.notAsked);
      },
    );
  });

  group('M8-C — a build with no transport', () {
    test('reports unavailable and does nothing', () async {
      final client = _RecordingClient();
      final controller = PushController(client: client, factory: null);

      await controller.enable();

      expect(controller.state, PushState.unavailable);
      expect(client.registered, isEmpty);
    });
  });
}

class _FakeTokens implements PushTokens {
  _FakeTokens({
    this.permission = PushPermission.granted,
    String? token = 'tok-1',
    this.rotateDuringRead,
    this.current = PushPermission.undetermined,
  }) : token_ = token;

  final PushPermission permission;

  /// What the platform has already decided (M11-F). Never changes when asked here.
  PushPermission current;

  /// How many times the PLATFORM DIALOG was requested — the thing a launch must never do.
  int asked = 0;
  final String? token_;
  final String? rotateDuringRead;
  bool discarded = false;

  final _refreshes = StreamController<String>.broadcast();
  final _opens = StreamController<PushOpen>.broadcast();
  final _foreground = StreamController<PushOpen>.broadcast();

  void rotate(String token) => _refreshes.add(token);
  void tap(PushOpen open) => _opens.add(open);
  void foreground(PushOpen open) => _foreground.add(open);

  @override
  Future<PushPermission> requestPermission() async {
    asked++;
    return permission;
  }

  @override
  Future<PushPermission> currentPermission() async => current;

  @override
  Future<String?> token() async {
    if (rotateDuringRead != null) _refreshes.add(rotateDuringRead!);
    return token_;
  }

  @override
  Stream<String> get tokenRefreshes => _refreshes.stream;

  @override
  Stream<PushOpen> get opens => _opens.stream;

  @override
  Stream<PushOpen> get foregroundMessages => _foreground.stream;

  @override
  Future<void> discard() async => discarded = true;
}

class _Memory implements PushOfferMemory {
  bool offered = false;

  @override
  Future<bool> wasOffered() async => offered;

  @override
  Future<void> markOffered() async => offered = true;
}

class _RecordingClient implements NotificationsClient {
  _RecordingClient({this.failure});

  final DomainFailure? failure;
  final registered = <String>[];
  final platforms = <String>[];

  @override
  Future<Result<void>> registerDevice({
    required String token,
    required String platform,
  }) async {
    registered.add(token);
    platforms.add(platform);
    final f = failure;
    return f == null ? const Result.ok(null) : Result.failure(f);
  }

  @override
  Future<Result<int>> revokeDevice({String? token}) async => const Result.ok(1);

  @override
  Future<Result<NotificationPreferences>> preferences() =>
      throw UnimplementedError();

  @override
  Future<Result<NotificationPreferences>> updatePreferences({
    bool? pushEnabled,
    String? quietStart,
    String? quietEnd,
    String? timezone,
    bool clearQuietHours = false,
  }) => throw UnimplementedError();
}
