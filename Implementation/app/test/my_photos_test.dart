/// my_photos_test.dart — My Photos, redesigned (owner, 2026-12-04).
///
///   * a grid, the first tile marked Main photo; small Pending review / Not approved chips; NO review sentence on the
///     page ("Someone checks every photo…" removed from here);
///   * the detail appears only when a photo is opened, with its actions: Make main photo, Move earlier / later,
///     Replace (waiting or not approved only — never an approved photo), Remove;
///   * every reorder sends the FULL new order; the controller saves it through `media-reorder` and reads the real order
///     back if the server refuses.
library;

// Rule 58, CR-076 (Chemistry Theatre, owner 2026-12-05): copy renamed — the main photo is the "Opening scene"
// ("Set as opening scene"), and the country step's kicker is "Before we begin". The behaviour asserted is unchanged.
import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/account/my_photos_screen.dart';
import 'package:twinnin/features/onboarding/profile_controller.dart';
import 'package:twinnin/l10n/app_localizations.dart';

ProfilePhoto _p(String id, MediaState s, int slot) => ProfilePhoto(
  id: id,
  slot: slot,
  url: 'https://example.invalid/$id',
  state: s,
);

Future<void> _pump(WidgetTester t, Widget child, {double width = 390}) async {
  t.view.physicalSize = Size(width, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: child,
    ),
  );
  await t.pump();
}

class _Server implements ProfileClient {
  List<ProfilePhoto> live = [];
  final orders = <List<String>>[];
  bool refuse = false;

  @override
  Future<Result<void>> reorderPhotos(List<String> order) async {
    orders.add(order);
    if (refuse) {
      return const Result.failure(
        DomainFailure(kind: FailureKind.unavailable, code: 'order_invalid'),
      );
    }
    live = [
      for (var i = 0; i < order.length; i++)
        live.firstWhere((p) => p.id == order[i]),
    ];
    return const Result.ok(null);
  }

  @override
  Future<Result<OwnPhotoBoard>> photoBoard() async =>
      Result.ok(OwnPhotoBoard(photos: [...live]));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('not used here');
}

void main() {
  final three = [
    _p('a', MediaState.approved, 0),
    _p('b', MediaState.pendingReview, 1),
    _p('c', MediaState.approved, 2),
  ];

  group('the screen', () {
    // Rule 58 (2026-12-05, CR-073): the PhotoGuard held-photo regression test was removed with PhotoGuard. The
    // SurfaceScope it exposed stays declared on the screen; every test below renders it.
    testWidgets(
      'a grid: Main photo on the first, small chips, and NO review sentence on the page',
      (t) async {
        await _pump(
          t,
          MyPhotosScreen(
            photos: three,
            notApproved: const [NotApprovedPhoto(id: 'r', slot: 3)],
            onAdd: () {},
            onRemove: (_) {},
            onReplace: (_) {},
            onReorder: (_) {},
            onBack: () {},
          ),
        );
        expect(find.text('Opening scene'), findsOneWidget);
        expect(find.text('Pending review'), findsOneWidget);
        expect(find.text('Not approved'), findsOneWidget);
        expect(find.textContaining('Someone checks every photo'), findsNothing);
        expect(find.textContaining('Only you can see'), findsNothing);
        expect(find.text('3 of 6'), findsOneWidget);
        expect(find.text('Add a photo'), findsOneWidget);
      },
    );

    testWidgets(
      'opening a WAITING photo shows its detail and its actions; Make main sends the full order',
      (t) async {
        List<String>? order;
        String? replaced;
        await _pump(
          t,
          MyPhotosScreen(
            photos: three,
            onAdd: () {},
            onRemove: (_) {},
            onReplace: (id) => replaced = id,
            onReorder: (o) => order = o,
            onBack: () {},
          ),
        );
        await t.tap(find.bySemanticsLabel(RegExp(r'^Photo 2\.')));
        await t.pumpAndSettle();
        expect(
          find.textContaining('Only you can see this photo'),
          findsOneWidget,
        );
        expect(find.text('Replace Photo'), findsOneWidget);
        expect(find.text('Move earlier'), findsOneWidget);
        expect(find.text('Move later'), findsOneWidget);
        await t.tap(find.text('Set as opening scene'));
        await t.pumpAndSettle();
        expect(order, ['b', 'a', 'c']);
        expect(replaced, isNull);
      },
    );

    testWidgets(
      'an APPROVED photo is never offered Replace; Remove is there; the main one has no Make main',
      (t) async {
        String? removed;
        await _pump(
          t,
          MyPhotosScreen(
            photos: three,
            onAdd: () {},
            onRemove: (id) => removed = id,
            onReplace: (_) {},
            onReorder: (_) {},
            onBack: () {},
          ),
        );
        await t.tap(find.bySemanticsLabel(RegExp(r'^Photo 1\.')));
        await t.pumpAndSettle();
        expect(find.text('Replace Photo'), findsNothing);
        expect(find.text('Set as opening scene'), findsNothing);
        expect(find.text('Move earlier'), findsNothing);
        // Rule 58 (2026-12-05, unified profile redesign): Remove now asks "Update your photo?" first (owner copy).
        // The removal itself is unchanged; it happens on the dialog's Remove. An approved photo gets no Replace there
        // either, and with another approved photo left there is no "only approved photo" warning.
        await t.tap(find.text('Remove'));
        await t.pumpAndSettle();
        expect(removed, isNull, reason: 'nothing is removed before the choice');
        expect(find.text('Update your photo?'), findsOneWidget);
        expect(find.text('Replace Photo'), findsNothing);
        expect(find.textContaining('only approved photo'), findsNothing);
        await t.tap(find.text('Remove').last);
        await t.pumpAndSettle();
        expect(removed, 'a');
      },
    );

    testWidgets(
      'the update dialog: Cancel changes nothing; a waiting photo can be replaced from it',
      (t) async {
        String? removed, replaced;
        await _pump(
          t,
          MyPhotosScreen(
            photos: three,
            onAdd: () {},
            onRemove: (id) => removed = id,
            onReplace: (id) => replaced = id,
            onReorder: (_) {},
            onBack: () {},
          ),
        );
        await t.tap(find.bySemanticsLabel(RegExp(r'^Photo 2\.')));
        await t.pumpAndSettle();
        expect(find.text('View photo'), findsOneWidget);
        await t.tap(find.text('Remove'));
        await t.pumpAndSettle();
        await t.tap(find.text('Cancel'));
        await t.pumpAndSettle();
        expect((removed, replaced), (null, null));
        await t.tap(find.bySemanticsLabel(RegExp(r'^Photo 2\.')));
        await t.pumpAndSettle();
        await t.tap(find.text('Remove'));
        await t.pumpAndSettle();
        await t.tap(find.text('Replace Photo').last);
        await t.pumpAndSettle();
        expect((removed, replaced), (null, 'b'));
      },
    );

    testWidgets('removing the ONLY approved photo says what it means', (
      t,
    ) async {
      await _pump(
        t,
        MyPhotosScreen(
          photos: [
            _p('a', MediaState.approved, 0),
            _p('b', MediaState.pendingReview, 1),
          ],
          onAdd: () {},
          onRemove: (_) {},
          onReplace: (_) {},
          onReorder: (_) {},
          onBack: () {},
        ),
      );
      await t.tap(find.bySemanticsLabel(RegExp(r'^Photo 1\.')));
      await t.pumpAndSettle();
      await t.tap(find.text('Remove'));
      await t.pumpAndSettle();
      expect(find.textContaining('only approved photo'), findsOneWidget);
    });

    testWidgets('a NOT-APPROVED photo explains itself and offers Replace', (
      t,
    ) async {
      String? replaced;
      await _pump(
        t,
        MyPhotosScreen(
          photos: const [],
          notApproved: const [NotApprovedPhoto(id: 'r', slot: 0)],
          onAdd: () {},
          onRemove: (_) {},
          onReplace: (id) => replaced = id,
          onReorder: (_) {},
          onBack: () {},
        ),
      );
      await t.tap(find.bySemanticsLabel(RegExp(r'^Photo 1\.')));
      await t.pumpAndSettle();
      expect(find.textContaining("wasn't approved"), findsOneWidget);
      expect(find.text('Set as opening scene'), findsNothing);
      await t.tap(find.text('Replace Photo'));
      await t.pumpAndSettle();
      expect(replaced, 'r');
    });

    testWidgets('a waiting MAIN photo says others see the first approved one', (
      t,
    ) async {
      await _pump(
        t,
        MyPhotosScreen(
          photos: [three[1], three[0]],
          onAdd: () {},
          onRemove: (_) {},
          onReplace: (_) {},
          onReorder: (_) {},
          onBack: () {},
        ),
      );
      await t.tap(find.bySemanticsLabel(RegExp(r'^Photo 1\.')));
      await t.pumpAndSettle();
      expect(find.textContaining('first approved photo'), findsOneWidget);
    });

    testWidgets('at 320 dp and 200% text nothing overflows', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(
        t,
        MyPhotosScreen(
          photos: three,
          notApproved: const [NotApprovedPhoto(id: 'r', slot: 3)],
          onAdd: () {},
          onRemove: (_) {},
          onReplace: (_) {},
          onReorder: (_) {},
          onBack: () {},
        ),
        width: 320,
      );
      expect(t.takeException(), isNull);
    });
  });

  group('the controller', () {
    test(
      'make main and move send the full order, and the screen updates at once',
      () async {
        final s = _Server()..live = [...three];
        final c = ProfileController(client: s);
        await c.loadPhotos();
        await c.makeMainPhoto('c');
        expect(s.orders.last, ['c', 'a', 'b']);
        expect(c.photos.map((p) => p.id), ['c', 'a', 'b']);
        await c.movePhoto('b', -1);
        expect(s.orders.last, ['c', 'b', 'a']);
        expect(c.orderFailed, isFalse);
      },
    );

    test('a refused order is read back as it really is, and said', () async {
      final s = _Server()
        ..live = [...three]
        ..refuse = true;
      final c = ProfileController(client: s);
      await c.loadPhotos();
      await c.makeMainPhoto('c');
      expect(c.orderFailed, isTrue);
      expect(c.photos.map((p) => p.id), ['a', 'b', 'c']);
    });

    test('order changes no review state', () async {
      final s = _Server()..live = [...three];
      final c = ProfileController(client: s);
      await c.loadPhotos();
      await c.makeMainPhoto('b');
      expect(c.photos.first.state, MediaState.pendingReview);
    });
  });
}
