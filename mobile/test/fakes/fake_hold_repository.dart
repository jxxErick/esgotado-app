import 'package:flutter/foundation.dart';
import 'package:soldout/data/repositories/hold_repository.dart';
import 'package:soldout/domain/models/coupon.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/priced_hold.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/ticket_price.dart';

import 'some_seats.dart';

/// Holds whatever it is asked to, unless the test says otherwise.
class FakeHoldRepository({Hold? open}) implements HoldRepository {
  @override
  final ValueNotifier<Map<String, Hold>> open = ValueNotifier({
    ?open?.eventId: ?open,
  });

  /// The seats of each request.
  final asked = <List<String>>[];
  final released = <String>[];
  int refreshes = 0;

  /// The coupon that the prices were asked with, each time.
  final priced = <String?>[];

  /// What the next prices get, one each. After them, all goes well.
  final priceFailures = <Failure>[];

  /// What the next requests get, one each. After them, all goes well.
  final failures = <Failure>[];

  /// While there is one, the answers wait for it.
  Future<void>? delay;

  /// The seats by their names, for the hold to have them.
  Map<String, NamedSeat> seats = {
    for (final name in ['C1', 'C4', 'C5', 'C6', 'C7', 'C8'])
      'stalls-$name': aSeat(name),
  };

  /// How the server has the holds, when it is not how the phone does.
  Hold? truth;
  Failure? releaseFailure;

  /// How the hold that is let go ended: it may have been over by then.
  HoldStatus releaseStatus = .released;
  Set<String> awaited = const {};

  @override
  Set<String> awaitedIn(String eventId) => awaited;

  @override
  Future<Result<Hold>> hold(String eventId, List<String> seatIds) async {
    asked.add(seatIds);
    awaited = {...seatIds};
    await delay;
    if (failures.isNotEmpty) {
      final failure = failures.removeAt(0);
      if (failure is! NoAnswerFailure) awaited = const {};
      return Failed(failure);
    }
    awaited = const {};
    return Ok(
      _keep(
        someHold(
          id: 'hold-${asked.length}',
          seats: [for (final id in seatIds) ?seats[id]],
        ),
      ),
    );
  }

  @override
  Future<Result<Hold>> find(String holdId) async => switch (truth) {
    final hold? => Ok(_keep(hold)),
    null => const Failed(OfflineFailure()),
  };

  /// The prices of the drawings: R$ 180,00 a seat, a tenth of it for the fee,
  /// and `ROCK10` for a tenth less.
  @override
  Future<Result<PricedHold>> price(String holdId, {String? coupon}) async {
    priced.add(coupon);
    await delay;
    if (priceFailures.isNotEmpty) return Failed(priceFailures.removeAt(0));
    final hold = truth ?? open.value.values.firstOrNull;
    if (hold == null) return const Failed(OfflineFailure());
    if (coupon != null && coupon.toUpperCase() != 'ROCK10') {
      return Failed(
        ServerFailure(
          status: 422,
          type: 'urn:soldout:problem:business-rule',
          title: 'Não foi possível concluir',
          detail: 'O cupom $coupon não vale para este evento.',
        ),
      );
    }
    return Ok(
      PricedHold(
        hold: _keep(hold),
        prices: {
          for (final seat in hold.seats)
            if (seat.price case Money(:final cents))
              seat.id: {
                .full: _priceOf(cents, hasCoupon: coupon != null),
                .half: _priceOf(cents ~/ 2, hasCoupon: coupon != null),
              },
        },
        coupon: coupon == null
            ? null
            : const Coupon(code: 'ROCK10', percentOff: 10),
      ),
    );
  }

  static TicketPrice _priceOf(int cents, {required bool hasCoupon}) {
    final price = hasCoupon ? cents * 9 ~/ 10 : cents;
    return TicketPrice(
      price: Money(price),
      fee: Money(price ~/ 10),
      total: Money(price + price ~/ 10),
    );
  }

  @override
  Future<Hold> refresh(Hold hold) async {
    refreshes++;
    await delay;
    return _keep(truth ?? hold);
  }

  @override
  Future<Result<HoldStatus>> release(Hold hold) async {
    await delay;
    if (releaseFailure case final failure?) return Failed(failure);
    released.add(hold.id);
    open.value = {...open.value}..remove(hold.eventId);
    return Ok(releaseStatus);
  }

  @override
  void forget() => open.value = const {};

  Hold _keep(Hold hold) {
    open.value = {
      for (final other in open.value.values)
        if (other.eventId != hold.eventId) other.eventId: other,
      if (hold.isOpen) hold.eventId: hold,
    };
    return hold;
  }
}
