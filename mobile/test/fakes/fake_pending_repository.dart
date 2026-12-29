import 'dart:async';

import 'package:collection/collection.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/pending_item.dart';

/// Remembers for as long as the test lasts.
class FakePendingRepository({var List<PendingItem> items = const []})
    implements PendingRepository {
  final _changes = StreamController<List<PendingItem>>.broadcast(sync: true);

  @override
  Stream<List<PendingItem>> watch() => Stream.multi((listener) {
    listener.add(items);
    final changes = _changes.stream.listen(listener.add);
    listener.onCancel = changes.cancel;
  });

  @override
  Future<void> keep(PendingItem item) async =>
      _change([..._without(item.id), item]);

  @override
  Future<void> follow(Order order) async => _change([
    for (final item in _without(order.holdId))
      if (item.id != order.id) item,
    if (order.status == .awaitingPayment) PendingItem.ofOrder(order),
  ]);

  @override
  Future<void> drop(String id) async => _change([..._without(id)]);

  @override
  Future<void> forget() async => _change(const []);

  Iterable<PendingItem> _without(String id) =>
      items.where((item) => item.id != id);

  void _change(List<PendingItem> now) {
    items = now.sortedBy((item) => item.expiresAt);
    _changes.add(items);
  }
}
