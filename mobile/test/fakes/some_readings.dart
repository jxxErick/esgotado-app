import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/ui/features/gate/view_models/check_in_state.dart';

import 'some_check_ins.dart';

/// One of each, in the hour of the phone, wherever the test runs.
final someReadings = <String, Reading>{
  'valid': _read(const ValidCheckIn(ticket: seatC8)),
  'valid, a half': _read(ValidCheckIn(ticket: seatC8.copyWith(type: .half))),
  'already used': _read(
    AlreadyUsedCheckIn(
      ticket: seatC8,
      enteredAt: DateTime(2027, 1, 16, 20, 14),
      gate: 'Portão A',
    ),
  ),
  'false': _read(
    const InvalidCheckIn(
      reason:
          'Este QR não é um ingresso do Esgotado: pode ser falso ou ter '
          'sido alterado.',
    ),
  ),
  'of another event': _read(
    InvalidCheckIn(
      reason: 'Este ingresso é de outro evento.',
      otherEvent: (
        title: 'Sarau de Domingo',
        startsAt: DateTime(2027, 1, 24, 17),
      ),
    ),
  ),
  'no answer': _read(const UnansweredCheckIn()),
  'the server is down': _read(
    const UnansweredCheckIn(
      reason: 'O serviço está fora do ar. Tente de novo em instantes.',
    ),
  ),
  'in doubt': _read(
    DoubtfulCheckIn(
      ticket: seatC8.copyWith(type: .half),
      readAt: DateTime(2027, 1, 16, 20, 14),
    ),
  ),
};

Reading _read(CheckIn answer) =>
    (answer: answer, at: DateTime(2027, 1, 16, 20, 15, 32));
