import 'package:soldout/demo/demo_holds.dart';
import 'package:soldout/demo/demo_lines.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/demo/demo_orders.dart';
import 'package:soldout/demo/demo_seats.dart';

/// What the server of the demo keeps of one person.
class DemoAccount(final DemoLogin who) {
  final lines = DemoLines();
  final holds = DemoHolds();
  late final orders = DemoOrders(
    holds,
    email: who.email,
    numbersTaken: who.index * 1000,
  );

  /// What was bound to happen since somebody last asked.
  void catchUp() {
    orders.settle();
    holds.endLate();
  }

  Map<String, Object?> toMemory() => {
    'lines': lines.toMemory(),
    'holds': holds.toMemory(),
    'orders': orders.toMemory(),
  };

  /// What there was before the app closed.
  void recall(
    Object? memory, {
    required DemoSeats? Function(String eventId) seatsOf,
  }) {
    if (memory case {
      'lines': final Map<String, Object?> lines,
      'holds': final List<Object?> holds,
      'orders': final List<Object?> orders,
    }) {
      this.lines.recall(lines);
      this.holds.recall(holds, seatsOf: seatsOf);
      this.orders.recall(orders, seatsOf: seatsOf);
    }
  }
}
