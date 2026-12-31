import 'dart:io';

import 'package:clock/clock.dart';
import 'package:soldout/demo/demo_answer.dart';
import 'package:soldout/demo/demo_coupon.dart';
import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_hold.dart';
import 'package:soldout/demo/demo_seats.dart';

/// What the person holds in the demo, by the rules of the API: all of the seats
/// or none, one hold in each event, and ten minutes to pay.
class DemoHolds {
  static const _timeToPay = Duration(minutes: 10);

  final _holds = <DemoHold>[];

  /// The same [key] gives the same hold, whatever became of it. Null when it
  /// was never sent before.
  DemoAnswer? again(String key) => switch (_first((hold) => hold.key == key)) {
    final before? => _made(before),
    null => null,
  };

  DemoAnswer hold(
    DemoSeats seats,
    List<String> seatIds, {
    required String key,
  }) {
    if (seatIds.length > DemoEvent.maxSeatsPerOrder) {
      return DemoAnswer.broken(
        'Neste evento dá para segurar até ${DemoEvent.maxSeatsPerOrder} '
        'assentos por vez.',
      );
    }
    if (_first((hold) => hold.isOpen && hold.from == seats) case final open?) {
      return DemoAnswer.conflict(
        'Você já tem assentos seguros neste evento. Solte-os ou feche o pedido '
        'antes de escolher outros.',
        type: 'active-hold',
        extras: {'holdId': open.id},
      );
    }
    final held = seats.hold(seatIds);
    if (held == null) {
      return DemoAnswer.conflict(
        'Alguém acabou de segurar um dos assentos escolhidos. Escolha outros.',
        type: 'seat-unavailable',
      );
    }
    final hold = DemoHold(
      number: (_holds.lastOrNull?.number ?? 0) + 1,
      key: key,
      from: seats,
      expiresAt: clock.now().toUtc().add(_timeToPay),
      seats: held,
    );
    _holds.add(hold);
    return _made(hold);
  }

  /// Looking at the prices with a [coupon] takes nothing from it.
  DemoAnswer find(String id, {String? coupon}) {
    final hold = withId(id);
    if (hold == null) return notFound;
    if (coupon != null && !DemoCoupon.isIt(coupon)) return refused(coupon);
    return DemoAnswer.json(hold.toJson(hasCoupon: coupon != null));
  }

  DemoAnswer release(String id) {
    final hold = withId(id);
    if (hold == null) return notFound;
    if (!hold.isOpen) return over;
    if (hold.hasOrder) {
      return DemoAnswer.conflict('Essa reserva já virou um pedido.');
    }
    hold.end('RELEASED');
    return const DemoAnswer(HttpStatus.noContent);
  }

  /// Lets go of the seats that nobody paid for in time.
  void endLate() {
    final now = clock.now();
    for (final hold in _holds) {
      if (hold.isOpen && hold.isPastDueAt(now)) hold.end('EXPIRED');
    }
  }

  List<Object?> toMemory() => [for (final hold in _holds) hold.toMemory()];

  /// The ones from before the app closed. What time did to them meanwhile is
  /// seen at the next question.
  void recall(
    List<Object?> memory, {
    required DemoSeats? Function(String eventId) seatsOf,
  }) {
    for (final hold in memory) {
      if (hold case {
        'number': final int number,
        'key': final String key,
        'eventId': final String eventId,
        'expiresAt': final String expiresAt,
        'seatIds': final List<Object?> seatIds,
        'status': final String status,
        'hasOrder': final bool hasOrder,
      }) {
        final from = seatsOf(eventId);
        if (from == null) continue;
        _holds.add(
          DemoHold(
              number: number,
              key: key,
              from: from,
              expiresAt: DateTime.parse(expiresAt),
              seats: from.giveBack(seatIds.cast(), .held),
            )
            ..status = status
            ..hasOrder = hasOrder,
        );
      }
    }
  }

  DemoHold? withId(String id) => _first((hold) => hold.id == id);

  DemoHold? _first(bool Function(DemoHold hold) isIt) =>
      _holds.where(isIt).firstOrNull;

  static DemoAnswer _made(DemoHold hold) =>
      DemoAnswer.json(hold.toJson(), status: HttpStatus.created);

  static DemoAnswer get notFound =>
      DemoAnswer.notFound('Reserva não encontrada.');

  static DemoAnswer get over =>
      DemoAnswer.conflict('Essa reserva já foi encerrada.');

  static DemoAnswer refused(String coupon) => DemoAnswer.broken(
    'O cupom ${DemoCoupon.normal(coupon)} não vale para este evento.',
  );
}
