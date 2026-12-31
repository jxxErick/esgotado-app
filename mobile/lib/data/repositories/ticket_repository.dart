import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/wallet.dart';

/// The tickets of the person. The screens always read what the phone has, and
/// the internet only brings it up to date: with and without it, the way is the
/// same.
abstract interface class TicketRepository {
  /// What the phone has now, and again at each change.
  Stream<Wallet> watch();

  /// Asks the server. What it says goes to [watch]; without an answer, what
  /// the phone had is still there.
  Future<Result<void>> refresh();

  /// Nothing of the person stays on this phone.
  Future<void> forget();
}
