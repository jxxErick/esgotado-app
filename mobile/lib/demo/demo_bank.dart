import 'package:clock/clock.dart';
import 'package:soldout/demo/demo_order.dart';
import 'package:soldout/domain/models/money.dart';

enum DemoChargeStatus { open, paid, over }

/// A Pix as the bank shows it to whoever is about to pay.
typedef DemoCharge = ({
  Money amount,
  DateTime expiresAt,
  DemoChargeStatus status,
});

/// The bank of the demo. As with a real one, a Pix waits for the person.
class const DemoBank({
  required final DemoOrder? Function(String chargeId) _orderOf,

  /// The app may close right after the money is sent.
  required final void Function() _onPaid,
}) {
  /// Null for a charge that it never made.
  DemoCharge? find(String chargeId) => switch (_orderOf(chargeId)) {
    final order? => (
      amount: order.total,
      expiresAt: order.expiresAt,
      status: _statusOf(order),
    ),
    null => null,
  };

  /// The store hears of it a moment later.
  void pay(String chargeId) {
    final order = _orderOf(chargeId);
    if (order == null || _statusOf(order) != .open) return;
    order.sentAt = clock.now().toUtc();
    _onPaid();
  }

  static DemoChargeStatus _statusOf(DemoOrder order) {
    if (order.sentAt != null) return .paid;
    final isOver = !clock.now().isBefore(order.expiresAt);
    return isOver || !order.isPending ? .over : .open;
  }
}
