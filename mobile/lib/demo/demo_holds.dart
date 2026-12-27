import 'dart:io';

import 'package:clock/clock.dart';
import 'package:soldout/demo/demo_answer.dart';
import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_seats.dart';

/// What the person holds in the demo, by the rules of the API: all of the seats
/// or none, one hold in each event, and ten minutes to pay.
class DemoHolds {
  static const _timeToPay = Duration(minutes: 10);

  final _holds = <_Hold>[];

  /// The same [key] gives the same hold, whatever became of it.
  DemoAnswer hold(
    DemoSeats seats,
    List<String> seatIds, {
    required String key,
  }) {
    endLate();
    if (_first((hold) => hold.key == key) case final before?) {
      return _made(before);
    }
    if (seatIds.length > DemoEvent.maxSeatsPerOrder) {
      return DemoAnswer.problem(
        HttpStatus.unprocessableEntity,
        type: 'business-rule',
        title: 'Não foi possível concluir',
        detail:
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
    final hold = _Hold(
      id: 'de30ffff-0000-4000-8000-${'${_holds.length + 1}'.padLeft(12, '0')}',
      key: key,
      from: seats,
      expiresAt: clock.now().toUtc().add(_timeToPay),
      seats: held,
    );
    _holds.add(hold);
    return _made(hold);
  }

  DemoAnswer find(String id) {
    endLate();
    final hold = _first((hold) => hold.id == id);
    return hold == null ? _notFound : DemoAnswer.json(hold.toJson());
  }

  DemoAnswer release(String id) {
    endLate();
    final hold = _first((hold) => hold.id == id);
    if (hold == null) return _notFound;
    if (!hold.isOpen) {
      return DemoAnswer.conflict('Essa reserva já foi encerrada.');
    }
    hold.end('RELEASED');
    return const DemoAnswer(HttpStatus.noContent);
  }

  /// Lets go of the seats that nobody paid for in time.
  void endLate() {
    final now = clock.now();
    for (final hold in _holds) {
      if (hold.isOpen && !now.isBefore(hold.expiresAt)) hold.end('EXPIRED');
    }
  }

  _Hold? _first(bool Function(_Hold hold) isIt) =>
      _holds.where(isIt).firstOrNull;

  static DemoAnswer _made(_Hold hold) =>
      DemoAnswer.json(hold.toJson(), status: HttpStatus.created);

  static DemoAnswer get _notFound =>
      DemoAnswer.notFound('Reserva não encontrada.');
}

class _Hold({
  required final String id,
  required final String key,
  required final DemoSeats from,
  required final DateTime expiresAt,
  required var List<DemoSeat> seats,
}) {
  String status = 'ACTIVE';

  bool get isOpen => status == 'ACTIVE';

  void end(String status) {
    this.status = status;
    from.turn(seats, .available);
    seats = const [];
  }

  Map<String, Object?> toJson() => {
    'holdId': id,
    'eventId': from.event.id,
    'status': status,
    'expiresAt': expiresAt.toIso8601String(),
    'seats': [
      for (final seat in seats)
        {
          'seatId': seat.id,
          'sectorName': seat.sector,
          'row': seat.row,
          'number': seat.number,
          'price': seat.price,
          'options': [
            _option('FULL', seat.price),
            _option('HALF', seat.price / 2),
          ],
        },
    ],
    'total': seats.fold<double>(0, (sum, seat) => sum + seat.price),
    'coupon': null,
  };

  /// The fee is a tenth of the price.
  static Map<String, Object?> _option(String type, double price) => {
    'type': type,
    'unitPrice': price,
    'serviceFee': price / 10,
    'total': price * 1.1,
  };
}
