import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_seats.dart';

/// A ticket of the demo: of whoever is trying it, or of somebody else.
class DemoTicket({
  required final String id,
  required final DemoEvent event,
  required final DemoSeat seat,

  /// FULL or HALF.
  required final String type,
}) {
  /// As long as a real one, to be as hard to read. Whoever points a camera at
  /// it gets words, and a real gate would not take them.
  String get code =>
      'Este ingresso é da demonstração do Esgotado, e não abre nenhuma porta. '
              '${event.title}, ${seat.sector}, fileira ${seat.row}, '
              'assento ${seat.number}.'
          .padRight(221);

  /// What the wallet and the gate say in the same way.
  Map<String, Object?> toJson(DateTime today) => {
    'ticketId': id,
    'eventId': event.id,
    'eventTitle': event.title,
    'startsAt': event.startsAt(today).toIso8601String(),
    'sectorName': seat.sector,
    'row': seat.row,
    'number': seat.number,
    'ticketType': type,
  };
}
