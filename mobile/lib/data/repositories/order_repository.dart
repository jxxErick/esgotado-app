import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/pix_charge.dart';
import 'package:soldout/domain/models/result.dart';

/// What the person bought, or is about to.
abstract interface class OrderRepository {
  /// Turns the hold into an order. It has only one: asking again, when no
  /// answer came, gives back the one that there is.
  Future<Result<Order>> place(OrderDraft draft);

  /// All that the person ever bought, the newest first.
  Future<Result<List<Order>>> mine();

  Future<Result<Order>> find(String orderId);

  /// The order that a hold became. Null while it is only a hold.
  Future<Result<Order?>> ofHold(String holdId);

  /// The choices for a hold that is not an order yet. They are here for as long
  /// as the app is open: going back takes nothing from the person.
  OrderDraft? draftOf(String holdId);
  void keepDraft(OrderDraft draft);

  /// The order as this phone saw it last, until the server says how it is now.
  Order? seen(String orderId);

  /// Null while the bank does not give one: it takes a moment.
  Future<Result<PixCharge?>> pixOf(String orderId);

  /// Nothing of the person stays on this phone.
  void forget();
}
