import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/pending_item.dart';

/// What the person left halfway, kept on the phone.
abstract interface class PendingRepository {
  /// What is running now, and again at each change. What ends first comes
  /// first.
  Stream<List<PendingItem>> watch();

  Future<void> keep(PendingItem item);

  /// The order takes the place of the hold that it came from, for as long as it
  /// waits to be paid.
  Future<void> follow(Order order);

  /// It is over, whatever became of it.
  Future<void> drop(String id);

  /// Nothing of the person stays on this phone.
  Future<void> forget();
}
