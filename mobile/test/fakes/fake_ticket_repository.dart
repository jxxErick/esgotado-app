import 'dart:async';

import 'package:soldout/data/repositories/ticket_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/wallet.dart';

/// A phone with some tickets, and a server that may have others.
class FakeTicketRepository({
  /// What the phone has.
  var Wallet wallet = const Wallet(),

  /// What the server gives when it is asked. Without it, the same as before.
  var Wallet? next,
}) implements TicketRepository {
  final _changes = StreamController<Wallet>.broadcast(sync: true);
  int questions = 0;

  /// What the next questions get, one each. After them, all goes well.
  final failures = <Failure>[];

  /// While there is one, the answers wait for it.
  Future<void>? delay;

  @override
  Stream<Wallet> watch() => Stream.multi((listener) {
    listener.add(wallet);
    final changes = _changes.stream.listen(listener.add);
    listener.onCancel = changes.cancel;
  });

  @override
  Future<Result<void>> refresh() async {
    questions++;
    await delay;
    if (failures.isNotEmpty) return Failed(failures.removeAt(0));
    _change(next ?? wallet);
    return const Ok(null);
  }

  @override
  Future<void> forget() async => _change(const Wallet());

  void _change(Wallet now) => _changes.add(wallet = now);
}
