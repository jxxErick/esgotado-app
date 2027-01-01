import 'package:soldout/data/repositories/check_in_repository.dart';
import 'package:soldout/data/repositories/hold_repository.dart';
import 'package:soldout/data/repositories/notice_repository.dart';
import 'package:soldout/data/repositories/order_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/seat_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/data/repositories/ticket_repository.dart';
import 'package:soldout/data/repositories/waiting_room_repository.dart';

/// Leaves nothing of the person on this phone. What the server keeps for them
/// is still there when they come back.
class const SignOutUseCase({
  required final SessionRepository _sessions,
  required final SeatRepository _seats,
  required final WaitingRoomRepository _line,
  required final HoldRepository _holds,
  required final OrderRepository _orders,
  required final PendingRepository _pending,
  required final TicketRepository _tickets,
  required final CheckInRepository _checkIns,
  required final NoticeRepository _notices,
}) {
  Future<void> call() async {
    _seats.forgetChoices();
    _line.forget();
    _holds.forget();
    _orders.forget();
    _checkIns.forget();
    // The login goes last. If the app dies halfway, the person is still in, and
    // sees that they have to leave again.
    await _pending.forget();
    await _tickets.forget();
    // Both were about to change them. What the person chose stays for the next.
    await _notices.cancelAll();
    await _sessions.signOut();
  }
}
