import 'package:soldout/data/repositories/hold_repository.dart';
import 'package:soldout/data/repositories/order_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/seat_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';

/// Leaves nothing of the person on this phone. What the server keeps for them
/// is still there when they come back.
class const SignOutUseCase({
  required final SessionRepository _sessions,
  required final SeatRepository _seats,
  required final HoldRepository _holds,
  required final OrderRepository _orders,
  required final PendingRepository _pending,
}) {
  Future<void> call() async {
    _seats.forgetChoices();
    _holds.forget();
    _orders.forget();
    await _pending.forget();
    await _sessions.signOut();
  }
}
