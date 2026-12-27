import 'package:soldout/data/repositories/hold_repository.dart';
import 'package:soldout/data/repositories/seat_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';

/// Leaves nothing of the person on this phone. What the server keeps for them
/// is still there when they come back.
class const SignOutUseCase({
  required final SessionRepository _sessions,
  required final HoldRepository _holds,
  required final SeatRepository _seats,
}) {
  Future<void> call() async {
    _holds.forget();
    _seats.forgetChoices();
    await _sessions.signOut();
  }
}
