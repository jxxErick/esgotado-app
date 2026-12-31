import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/pending_item.dart';

/// What the person left halfway, kept on the phone.
abstract interface class PendingRepository {
  /// What is running now, in order, and again at each change.
  Stream<List<PendingItem>> watch();

  Future<PendingItem?> find(String id);

  Future<void> keep(PendingItem item);

  /// What was chosen for a hold that is not an order yet: who pays half, how,
  /// and the coupon. Whoever comes back finds it as it was.
  OrderDraft? draftOf(String holdId);
  Future<void> keepDraft(OrderDraft draft);

  /// The order takes the place of the hold that it came from, for as long as it
  /// waits to be paid. Once it is, nobody has to be called to the seats
  /// anymore.
  Future<void> follow(Order order);

  /// It is over, whatever became of it, and so are the choices.
  Future<void> drop(String id);

  /// Nothing of the person stays on this phone.
  Future<void> forget();
}
