import 'dart:async';

import 'package:soldout/data/repositories/hold_repository.dart';
import 'package:soldout/data/repositories/order_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/ticket_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/pending_end.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/follow_line_use_case.dart';

/// Asks the server what became of something that was left halfway: a lot may
/// have happened to it on the site, at the bank or while the app was closed.
class const CheckPendingUseCase({
  required final PendingRepository _pending,
  required final HoldRepository _holds,
  required final OrderRepository _orders,
  required final TicketRepository _tickets,
  required final FollowLineUseCase _followLine,
  required final ServerClock _clock,
}) {
  /// How it ended, and then it is not pending anymore. Null while it goes on:
  /// with no internet, what the phone knew is still what there is.
  Future<PendingEnd?> call(PendingItem item) async {
    final end = await switch (item.kind) {
      .hold => _checkSeats(item),
      .pix || .card => _checkOrder(item),
      .pass || .line => _checkLine(item),
    };
    // There may be no internet when the person goes looking for them.
    if (end?.outcome == .paid) unawaited(_tickets.refresh());
    return end;
  }

  Future<PendingEnd?> _checkSeats(PendingItem item) async {
    // They may have an order, made on the site or in an answer that got lost.
    if (await _orders.ofHold(item.id) case Ok(value: final order?)) {
      return await _follow(order);
    }
    final answer = await _holds.find(item.id);
    final isOver = switch (answer) {
      Ok(value: final hold) => !hold.isOpen,
      Failed(:final failure) => _isGone(failure),
    };
    if (!isOver && !item.isPastDueAt(_clock.now())) return null;
    await _pending.drop(item.id);
    final outcome = switch (answer) {
      Ok(value: Hold(status: .paid)) => PendingOutcome.paid,
      Ok(value: Hold(status: .released)) => PendingOutcome.released,
      Ok(value: Hold(status: .unknown)) => null,
      Failed(:final failure) when _isGone(failure) => null,
      // The server takes a moment to end the ones that are past it.
      Ok() || Failed() => PendingOutcome.timeOver,
    };
    return outcome == null ? null : PendingEnd(item: item, outcome: outcome);
  }

  /// Being late does not end an order: the money may have come in time.
  Future<PendingEnd?> _checkOrder(PendingItem item) async {
    switch (await _orders.find(item.id)) {
      case Ok(value: final order) when order.status != .awaitingPayment:
        return await _follow(order);
      case Failed(:final failure) when _isGone(failure):
        await _pending.drop(item.id);
      case Ok() || Failed():
        break;
    }
    return null;
  }

  /// Whoever is still in the line, or has the pass, goes on as the server says.
  Future<PendingEnd?> _checkLine(PendingItem item) async {
    final outcome = switch (await _followLine.find(item.eventId)) {
      Ok(value: LostTurn()) => PendingOutcome.turnLost,
      Failed(failure: ServerFailure(status: 422)) => PendingOutcome.lineClosed,
      // The phone knows it by itself, with no internet too.
      Failed() when item.isPastDueAt(_clock.now()) => PendingOutcome.turnLost,
      Ok() || Failed() => null,
    };
    if (outcome == null) return null;
    await _pending.drop(item.id);
    return PendingEnd(item: item, outcome: outcome);
  }

  Future<PendingEnd?> _follow(Order order) async {
    await _pending.follow(order);
    final outcome = switch (order.status) {
      .confirmed => PendingOutcome.paid,
      .refused => PendingOutcome.refused,
      .expired => PendingOutcome.timeOver,
      .refunding => PendingOutcome.paidTooLate,
      .refunded => PendingOutcome.refunded,
      .awaitingPayment || .unknown => null,
    };
    if (outcome == null) return null;
    return PendingEnd(item: PendingItem.ofOrder(order), outcome: outcome);
  }

  /// It is of somebody else, or was never there.
  static bool _isGone(Failure failure) =>
      failure is ServerFailure && const [403, 404].contains(failure.status);
}
