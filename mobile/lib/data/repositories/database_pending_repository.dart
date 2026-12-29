import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/payment_method.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/ticket_type.dart';

/// Keeps each one in a line of the database. The server has them all anyway:
/// when the phone does not cooperate, buying goes on without the reminder.
class DatabasePendingRepository({required final AppDatabase _database})
    implements PendingRepository {
  static final _log = Logger('DatabasePendingRepository');

  final _drafts = <String, OrderDraft>{};

  /// Brings back what had been chosen when the app was closed.
  Future<void> restore() => _try(() async {
    for (final row in await _database.select(_database.pendingItems).get()) {
      if (_draftIn(row) case final draft?) _drafts[row.id] = draft;
    }
  });

  @override
  Stream<List<PendingItem>> watch() =>
      (_database.select(_database.pendingItems)
            ..orderBy([(item) => OrderingTerm.asc(item.expiresAt)]))
          .watch()
          .map((rows) => [for (final row in rows) ?_itemIn(row)]);

  @override
  Future<void> keep(PendingItem item) => _try(() => _put(item));

  @override
  OrderDraft? draftOf(String holdId) => _drafts[holdId];

  @override
  Future<void> keepDraft(OrderDraft draft) {
    _drafts[draft.holdId] = draft;
    return _try(
      () =>
          (_database.update(_database.pendingItems)
                ..where((item) => item.id.equals(draft.holdId)))
              .write(PendingItemsCompanion(draft: Value(_write(draft)))),
    );
  }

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
  Future<void> forget() {
    _drafts.clear();
    return _try(() => _database.delete(_database.pendingItems).go());
  }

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

  Future<void> _delete(List<String> ids) {
    ids.forEach(_drafts.remove);
    return (_database.delete(
      _database.pendingItems,
    )..where((item) => item.id.isIn(ids))).go();
  }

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

  static String _write(OrderDraft draft) => jsonEncode({
    'types': draft.types.map((seatId, type) => MapEntry(seatId, type.name)),
    'method': draft.method.name,
    'coupon': draft.coupon,
  });

  /// What this version does not know of goes back to how everybody starts.
  static OrderDraft? _draftIn(PendingItemRow row) =>
      switch (jsonDecode(row.draft ?? 'null')) {
        {
          'types': final Map<String, Object?> types,
          'method': final method,
          'coupon': final String? coupon,
        } =>
          OrderDraft(
            holdId: row.id,
            types: {
              for (final MapEntry(key: seatId, value: type) in types.entries)
                seatId: TicketType.values.asNameMap()[type] ?? .full,
            },
            method: PaymentMethod.values.asNameMap()[method] ?? .pix,
            coupon: coupon,
          ),
        _ => null,
      };

  static Future<void> _try(Future<void> Function() ask) async {
    try {
      await ask();
    } on Exception catch (error) {
      _log.warning('What is pending was not kept: ${error.runtimeType}');
    }
  }
}
