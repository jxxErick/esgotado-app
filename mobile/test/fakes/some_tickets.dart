import 'package:soldout/domain/models/ticket.dart';
import 'package:soldout/domain/models/ticket_type.dart';
import 'package:soldout/domain/models/wallet.dart';

/// The tickets of the drawings: C7 whole and C8 half.
EventTickets someTickets({
  String eventId = 'event-1',
  String title = 'Noite do Rock',
  String venueName = 'Arena Recife',
  String city = 'Recife',
  DateTime? startsAt,
  List<Ticket>? tickets,
}) => EventTickets(
  eventId: eventId,
  title: title,
  venueName: venueName,
  city: city,
  startsAt: startsAt ?? DateTime.utc(2027, 1, 17),
  tickets: tickets ?? [aTicket('C7'), aTicket('C8', type: .half)],
);

/// The [seat] is a letter and a number. It is used if it says when.
Ticket aTicket(
  String seat, {
  String sector = 'Cadeira Inferior',
  TicketType type = .full,
  DateTime? usedAt,
}) => Ticket(
  id: 'ticket-$seat',
  sector: sector,
  row: seat.replaceAll(RegExp(r'\d'), ''),
  number: int.parse(seat.replaceAll(RegExp(r'\D'), '')),
  type: type,
  status: usedAt == null ? .valid : .used,
  code: codeOf(seat),
  usedAt: usedAt,
);

/// As long as a real one: 134 letters of claims, a dot, and 86 of signature.
String codeOf(String seat) =>
    '${'eyJ0aWNrZXRJZCI6IjdhMWMifQ$seat'.padRight(134, 'x')}.'
    '${seat.padRight(86, 'S')}';
