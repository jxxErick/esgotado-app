import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/domain/models/line_spot.dart';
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

  /// Brings back what had been chosen when the app was closed, and tells where
  /// the person was in each line.
  Future<List<PlaceInLine>> restore() async {
    final places = <PlaceInLine>[];
    await _try(() async {
      for (final row in await _database.select(_database.pendingItems).get()) {
        if (_draftIn(row) case final draft?) _drafts[row.id] = draft;
        if (_placeIn(row) case final place?) places.add(place);
      }
    });
    return places;
  }

  @override
  Stream<List<PendingItem>> watch() => _database
      .select(_database.pendingItems)
      .watch()
      .map((rows) => [for (final row in rows) ?_itemIn(row)].inOrder);

  @override
  Future<PendingItem?> find(String id) async {
    PendingItem? found;
    await _try(() async {
      final row = await (_database.select(
        _database.pendingItems,
      )..where((item) => item.id.equals(id))).getSingleOrNull();
      found = row == null ? null : _itemIn(row);
    });
    return found;
  }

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
              .write(PendingItemsCompanion(draft: Value(_writeDraft(draft)))),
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
      if (order.status == .confirmed) await _deletePassOf(order.eventId);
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
          place: Value(switch (item.place) {
            final place? => _writePlace(place),
            null => null,
          }),
        ),
      );

  Future<void> _delete(List<String> ids) {
    ids.forEach(_drafts.remove);
    return (_database.delete(
      _database.pendingItems,
    )..where((item) => item.id.isIn(ids))).go();
  }

  Future<void> _deletePassOf(String eventId) =>
      (_database.delete(_database.pendingItems)..where(
            (item) =>
                item.eventId.equals(eventId) &
                item.kind.equals(PendingKind.pass.name),
          ))
          .go();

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
      place: _placeIn(row),
    );
  }

  static String _writePlace(PlaceInLine place) => jsonEncode({
    'position': place.position,
    'firstPosition': place.firstPosition,
    'askAgainIn': place.askAgainIn.inSeconds,
    'heardAt': place.heardAt.toIso8601String(),
  });

  static PlaceInLine? _placeIn(PendingItemRow row) =>
      switch (_read(row.place)) {
        {
          'position': final int position,
          'firstPosition': final int firstPosition,
          'askAgainIn': final int askAgainIn,
          'heardAt': final String heardAt,
        } =>
          PlaceInLine(
            eventId: row.eventId,
            position: position,
            firstPosition: firstPosition,
            turnAt: row.expiresAt.toUtc(),
            askAgainIn: Duration(seconds: askAgainIn),
            heardAt: DateTime.parse(heardAt),
          ),
        _ => null,
      };

  static String _writeDraft(OrderDraft draft) => jsonEncode({
    'types': draft.types.map((seatId, type) => MapEntry(seatId, type.name)),
    'method': draft.method.name,
    'coupon': draft.coupon,
  });

  /// What this version does not know of goes back to how everybody starts.
  static OrderDraft? _draftIn(PendingItemRow row) => switch (_read(row.draft)) {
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

  /// One that cannot be read is as good as none, and is no reason to lose the
  /// others.
  static Object? _read(String? json) {
    try {
      return json == null ? null : jsonDecode(json);
    } on FormatException {
      return null;
    }
  }

  static Future<void> _try(Future<void> Function() ask) async {
    try {
      await ask();
    } on Exception catch (error) {
      _log.warning('What is pending is out of reach: ${error.runtimeType}');
    }
  }
}
