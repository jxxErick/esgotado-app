import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/repositories/database_pending_repository.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/pending_item.dart';

import '../../fakes/some_orders.dart';
import '../../fakes/some_pending.dart';

void main() {
  late AppDatabase database;
  late DatabasePendingRepository pending;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    pending = DatabasePendingRepository(database: database);
  });

  final kept = somePending(id: 'hold-1', kind: .hold);

  test('at first there is nothing', () async {
    expect(await pending.watch().first, isEmpty);
  });

  test('remembers each thing as it was', () async {
    await pending.keep(kept);
    await pending.keep(somePending(id: 'order-2', eventId: 'event-2'));

    // Another start of the app, with the same phone.
    final later = DatabasePendingRepository(database: database);
    expect(await later.watch().first, [
      kept,
      somePending(id: 'order-2', eventId: 'event-2'),
    ]);
  });

  test('what ends first comes first', () async {
    final second = somePending(
      id: 'order-2',
      expiresAt: DateTime.utc(2027, 1, 10, 13, 40),
    );
    final first = somePending(
      id: 'order-3',
      expiresAt: DateTime.utc(2027, 1, 10, 13, 30),
    );
    await pending.keep(second);
    await pending.keep(first);

    expect(await pending.watch().first, [first, second]);
  });

  test('an order takes the place of its hold, with nothing between', () async {
    await pending.keep(kept);
    final seen = <List<PendingItem>>[];
    final watching = pending.watch().listen(seen.add);
    addTearDown(watching.cancel);
    await pumpEventQueue();

    await pending.follow(someOrder());
    await pumpEventQueue();

    expect(seen, [
      [kept],
      [somePending()],
    ]);
  });

  test('an order that waits for nothing is not there', () async {
    await pending.keep(kept);
    await pending.follow(someOrder(status: .confirmed));

    expect(await pending.watch().first, isEmpty);
  });

  test('what is over leaves, and only that', () async {
    await pending.keep(kept);
    await pending.keep(somePending(id: 'order-2'));

    await pending.drop('hold-1');
    expect(await pending.watch().first, [somePending(id: 'order-2')]);

    await pending.forget();
    expect(await pending.watch().first, isEmpty);
  });

  group('the choices', () {
    const chosen = OrderDraft(
      holdId: 'hold-1',
      types: {'stalls-C7': .full, 'stalls-C8': .half},
      method: .card,
      coupon: 'ROCK10',
    );

    /// Another start of the app, with the same phone.
    Future<DatabasePendingRepository> startAgain() async {
      final later = DatabasePendingRepository(database: database);
      await later.restore();
      return later;
    }

    setUp(() => pending.keep(kept));

    test('are the ones of each hold', () async {
      expect(pending.draftOf('hold-1'), isNull);
      await pending.keepDraft(chosen);

      expect(pending.draftOf('hold-1'), chosen);
      expect(pending.draftOf('hold-2'), isNull);
    });

    test('are still there when the app starts again', () async {
      await pending.keepDraft(chosen);
      expect((await startAgain()).draftOf('hold-1'), chosen);

      const changed = OrderDraft(
        holdId: 'hold-1',
        types: {'stalls-C7': .half, 'stalls-C8': .full},
        method: .pix,
      );
      await pending.keepDraft(changed);
      expect((await startAgain()).draftOf('hold-1'), changed);
    });

    test('outlive the hold being kept again', () async {
      await pending.keepDraft(chosen);
      await pending.keep(kept);

      expect((await startAgain()).draftOf('hold-1'), chosen);
    });

    test('are gone with the hold, however it ends', () async {
      final ends = <Future<void> Function()>[
        () => pending.follow(someOrder()),
        () => pending.drop('hold-1'),
        () => pending.forget(),
      ];
      for (final end in ends) {
        await pending.keep(kept);
        await pending.keepDraft(chosen);
        await end();
        // The same hold does not come back, but the line of the table might.
        await pending.keep(kept);

        expect(pending.draftOf('hold-1'), isNull);
        expect((await startAgain()).draftOf('hold-1'), isNull);
      }
    });

    test('that this version does not know go back to the start', () async {
      await pending.keepDraft(chosen);
      Future<OrderDraft?> readFrom(String text) async {
        await database.customStatement('UPDATE pending_items SET draft = ?', [
          text,
        ]);
        return (await startAgain()).draftOf('hold-1');
      }

      expect(
        await readFrom(
          '{"types": {"stalls-C7": "senior"}, "method": "check", '
          '"coupon": null}',
        ),
        const OrderDraft(
          holdId: 'hold-1',
          types: {'stalls-C7': .full},
          method: .pix,
        ),
      );
      expect(await readFrom('{"seats": []}'), isNull);
      expect(await readFrom('not even this'), isNull);
    });
  });

  test('a kind that this version does not know is left alone', () async {
    await pending.keep(kept);
    await pending.keep(somePending(id: 'order-2'));
    await database.customStatement(
      "UPDATE pending_items SET kind = 'raffle' WHERE id = 'hold-1'",
    );

    expect(await pending.watch().first, [somePending(id: 'order-2')]);
  });

  test('a phone that does not cooperate does not stop the buying', () async {
    await database.customStatement('DROP TABLE pending_items');

    await pending.restore();
    await pending.keep(kept);
    await pending.keepDraft(
      const OrderDraft(holdId: 'hold-1', types: {}, method: .pix),
    );
    await pending.follow(someOrder());
    await pending.drop('hold-1');
    await pending.forget();
  });
}
