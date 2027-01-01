import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/domain/models/check_in_event.dart';

/// The show of the drawings, or another one.
CheckInEvent aCheckInEvent({
  String id = 'event-1',
  String title = 'Noite do Rock',
  String venueName = 'Arena Recife',
  String city = 'Recife',
  DateTime? startsAt,
}) => CheckInEvent(
  id: id,
  title: title,
  venueName: venueName,
  city: city,
  startsAt: startsAt ?? DateTime.utc(2027, 1, 17),
);

/// The ticket of the drawings.
const seatC8 = CheckedTicket(
  sector: 'Cadeira Inferior',
  row: 'C',
  number: 8,
  type: .full,
);
