import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/repositories/database_pending_repository.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/pending_item.dart';

import '../../fakes/some_orders.dart';
import '../../fakes/some_pending.dart';
import '../../fakes/some_spots.dart';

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

  test('one of them is found by its id', () async {
    await pending.keep(kept);

    expect(await pending.find('hold-1'), kept);
    expect(await pending.find('hold-2'), isNull);
  });

  group('a line', () {
    final place = somePendingPlace(somePlace());
    final pass = somePendingPass(somePass());

    /// Another start of the app, with the same phone.
    Future<List<PlaceInLine>> startAgain() =>
        DatabasePendingRepository(database: database).restore();

    test('is as it was when the app starts again', () async {
      await pending.keep(kept);
      await pending.keep(place);

      expect(await startAgain(), [somePlace()]);
      expect(await pending.watch().first, [kept, place]);
    });

    test('has one thing at a time: the place, and then the pass', () async {
      await pending.keep(place);
      await pending.keep(pass);

      expect(await pending.watch().first, [pass]);
      expect(await startAgain(), isEmpty);
    });

    test('does not leave the pass on the disk, only its hour', () async {
      await pending.keep(pass);

      final row = await database.select(database.pendingItems).getSingle();
      expect('${row.toJson()}', isNot(contains(somePass().code)));
    });

    test('is over for whoever has the tickets, and only there', () async {
      final elsewhere = somePendingPass(
        somePass(eventId: 'event-2', expiresAt: DateTime.utc(2027, 1, 10, 14)),
      );
      await pending.keep(pass);
      await pending.keep(elsewhere);

      await pending.follow(someOrder(status: .refused));
      expect(await pending.watch().first, [pass, elsewhere]);

      await pending.follow(someOrder(status: .confirmed));
      expect(await pending.watch().first, [elsewhere]);
    });

    test('that this version cannot read has no place in it', () async {
      await pending.keep(place);
      await pending.keep(somePending());
      for (final text in ['{"position": "last"}', 'not even this']) {
        await database.customStatement('UPDATE pending_items SET place = ?', [
          text,
        ]);

        expect(await startAgain(), isEmpty);
        expect(await pending.watch().first, [
          somePending(),
          place.copyWith(place: null),
        ]);
      }
    });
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

    expect(await pending.restore(), isEmpty);
    expect(await pending.find('hold-1'), isNull);
    await pending.keep(kept);
    await pending.keepDraft(
      const OrderDraft(holdId: 'hold-1', types: {}, method: .pix),
    );
    await pending.follow(someOrder());
    await pending.drop('hold-1');
    await pending.forget();
  });
}
