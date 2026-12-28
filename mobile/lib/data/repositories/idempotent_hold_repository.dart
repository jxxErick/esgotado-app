import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:soldout/data/models/hold_api_model.dart';
import 'package:soldout/data/models/hold_status_api_model.dart';
import 'package:soldout/data/repositories/hold_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/domain/models/coupon.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/priced_hold.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/ticket_price.dart';
import 'package:uuid/uuid.dart';

/// Never holds twice what was asked once. An answer may get lost on its way
/// back, so the same seats go again with the same key until one is heard.
class IdempotentHoldRepository({
  required final BookingApiService _booking,
  required final ServerClock _clock,
}) implements HoldRepository {
  final _open = ValueNotifier<Map<String, Hold>>(const {});
  final _requests = <String, _Request>{};

  @override
  ValueListenable<Map<String, Hold>> get open => _open;

  @override
  Set<String> awaitedIn(String eventId) =>
      _requests[eventId]?.seatIds ?? const {};

  @override
  Future<Result<Hold>> hold(String eventId, List<String> seatIds) async {
    final last = _requests[eventId];
    final isRepeated = last != null && last.isFor(seatIds);
    final request = isRepeated ? last : _Request(seatIds: {...seatIds});
    _requests[eventId] = request;
    switch (await _booking.hold(eventId, seatIds, key: request.key)) {
      case Ok(:final value):
        _forgetRequest(eventId, request);
        final hold = _keep(_holdOf(value));
        // The answer that got lost was a yes, and its time is already up.
        return isRepeated && !hold.isOpen
            ? await this.hold(eventId, seatIds)
            : Ok(hold);
      case Failed(:final failure):
        if (failure is NoAnswerFailure) {
          request.isInDoubt = true;
        } else if (!request.isInDoubt || _settles(failure)) {
          _forgetRequest(eventId, request);
        }
        return Failed(failure);
    }
  }

  @override
  Future<Result<Hold>> find(String holdId) async =>
      switch (await _booking.findHold(holdId)) {
        Ok(:final value) => Ok(_keep(_holdOf(value))),
        Failed(:final failure) => Failed(failure),
      };

  @override
  Future<Result<PricedHold>> price(String holdId, {String? coupon}) async =>
      switch (await _booking.findHold(holdId, coupon: coupon)) {
        Ok(:final value) => Ok(
          PricedHold(
            hold: _keep(_holdOf(value)),
            prices: {
              for (final seat in value.seats)
                seat.seatId: {
                  for (final option in seat.options)
                    if (option.type != .unknown)
                      option.type.type: _priceOf(option),
                },
            },
            coupon: _couponOf(value.coupon),
          ),
        ),
        Failed(:final failure) => Failed(failure),
      };

  @override
  Future<Hold> refresh(Hold hold) async =>
      _keep(switch (await _booking.findHold(hold.id)) {
        Ok(:final value) => _holdOf(value),
        // It is of whoever was in before.
        Failed(failure: ServerFailure(status: 403 || 404)) => hold.copyWith(
          status: .unknown,
          seats: const [],
        ),
        Failed() => hold,
      });

  @override
  Future<Result<HoldStatus>> release(Hold hold) async {
    switch (await _booking.release(hold.id)) {
      case Ok():
        _drop(hold);
        return const Ok(.released);
      case Failed(:final failure):
        // Either there is nothing left to release, or it has become an order.
        if (failure case ServerFailure(status: 409)) {
          final now = await refresh(hold);
          if (!now.isOpen) return Ok(now.status);
        }
        return Failed(failure);
    }
  }

  @override
  void forget() {
    _open.value = const {};
    _requests.clear();
  }

  /// Whether the server looked at the seats and said no. Any other failure says
  /// nothing of a request that went before it.
  static bool _settles(Failure failure) => switch (failure) {
    ServerFailure(:final status) => status < 500 && status != 429,
    _ => false,
  };

  /// Another choice may have been sent in the meantime.
  void _forgetRequest(String eventId, _Request request) {
    if (_requests[eventId] == request) _requests.remove(eventId);
  }

  /// The hold as of now, which is open to everybody or to nobody.
  Hold _keep(Hold hold) {
    final now = hold.at(_clock.now());
    if (now.isOpen) {
      _open.value = {..._open.value, now.eventId: now};
    } else {
      _drop(now);
    }
    return now;
  }

  void _drop(Hold hold) {
    if (_open.value[hold.eventId]?.id != hold.id) return;
    _open.value = {..._open.value}..remove(hold.eventId);
  }

  static Hold _holdOf(HoldApiModel hold) => Hold(
    id: hold.holdId,
    eventId: hold.eventId,
    status: _statusOf(hold.status),
    expiresAt: hold.expiresAt.toUtc(),
    seats: [
      for (final seat in hold.seats)
        NamedSeat(
          id: seat.seatId,
          sector: seat.sectorName,
          row: seat.row,
          number: seat.number,
          price: Money.fromReais(seat.price),
        ),
    ],
  );

  static TicketPrice _priceOf(TicketOptionApiModel option) => TicketPrice(
    price: Money.fromReais(option.unitPrice),
    fee: Money.fromReais(option.serviceFee),
    total: Money.fromReais(option.total),
  );

  static Coupon? _couponOf(CouponApiModel? coupon) => coupon == null
      ? null
      : Coupon(code: coupon.code, percentOff: coupon.percentOff);

  static HoldStatus _statusOf(HoldStatusApiModel status) => switch (status) {
    .active => .open,
    .converted => .paid,
    .released => .released,
    .expired => .expired,
    .unknown => .unknown,
  };
}

/// A request for some seats, however many times it has to be sent.
class _Request({required final Set<String> seatIds}) {
  final String key = const Uuid().v4();

  /// It went out at least once with no answer: the server may have said yes.
  bool isInDoubt = false;

  bool isFor(List<String> others) =>
      const SetEquality<String>().equals(seatIds, others.toSet());
}
