import 'package:drift/drift.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/pending_item.dart';

/// Keeps each one in a line of the database. The server has them all anyway:
/// when the phone does not cooperate, buying goes on without the reminder.
class DatabasePendingRepository({required final AppDatabase _database})
    implements PendingRepository {
  static final _log = Logger('DatabasePendingRepository');

  @override
  Stream<List<PendingItem>> watch() =>
      (_database.select(_database.pendingItems)
            ..orderBy([(item) => OrderingTerm.asc(item.expiresAt)]))
          .watch()
          .map((rows) => [for (final row in rows) ?_itemIn(row)]);

  @override
  Future<void> keep(PendingItem item) => _try(() => _put(item));

  @override
  Future<void> follow(Order order) => _try(
    // The two are never there at the same time, nor are they both gone.
    () => _database.transaction(() async {
      await _delete([order.holdId, order.id]);
      if (order.status == .awaitingPayment) {
        await _put(PendingItem.ofOrder(order));
      }
    }),
  );

  @override
  Future<void> drop(String id) => _try(() => _delete([id]));

  @override
  Future<void> forget() =>
      _try(() => _database.delete(_database.pendingItems).go());

  Future<void> _put(PendingItem item) => _database
      .into(_database.pendingItems)
      .insertOnConflictUpdate(
        PendingItemsCompanion.insert(
          id: item.id,
          kind: item.kind.name,
          eventId: item.eventId,
          eventTitle: item.eventTitle,
          seatCount: item.seatCount,
          totalInCents: Value(item.total?.cents),
          expiresAt: item.expiresAt,
        ),
      );

  Future<void> _delete(List<String> ids) => (_database.delete(
    _database.pendingItems,
  )..where((item) => item.id.isIn(ids))).go();

  /// Null for one that a newer version of the app left here.
  static PendingItem? _itemIn(PendingItemRow row) {
    final kind = PendingKind.values.asNameMap()[row.kind];
    if (kind == null) return null;
    return PendingItem(
      id: row.id,
      kind: kind,
      eventId: row.eventId,
      eventTitle: row.eventTitle,
      seatCount: row.seatCount,
      expiresAt: row.expiresAt.toUtc(),
      total: switch (row.totalInCents) {
        final cents? => Money(cents),
        null => null,
      },
    );
  }

  static Future<void> _try(Future<void> Function() write) async {
    try {
      await write();
    } on Exception catch (error) {
      _log.warning('What is pending was not kept: ${error.runtimeType}');
    }
  }
}
