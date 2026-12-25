import 'package:soldout/domain/models/event.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/sector.dart';

/// Events to test with, all different, one a day from January 16th, 2027 on.
Event someEvent(
  int number, {
  String? title,
  String city = 'Recife',
  bool hasWaitingRoom = false,
  DateTime? startsAt,
  Money? priceFrom = const Money(12000),
}) => Event(
  id: 'event-$number',
  title: title ?? 'Noite $number',
  startsAt: startsAt ?? DateTime.utc(2027, 1, 16 + number),
  venueName: 'Arena Recife',
  city: city,
  hasWaitingRoom: hasWaitingRoom,
  priceFrom: priceFrom,
);

EventDetails someDetails({
  String title = 'Noite do Rock',
  DateTime? startsAt,
  String? description,
  bool hasWaitingRoom = false,
  List<Sector> sectors = const [
    Sector(id: 'box', name: 'Camarote', price: Money(32000)),
    Sector(id: 'stalls', name: 'Cadeira Inferior', price: Money(18000)),
  ],
}) => EventDetails(
  id: 'event-1',
  title: title,
  startsAt: startsAt ?? DateTime.utc(2027, 1, 17),
  venueName: 'Arena Recife',
  address: 'Av. do Cais, 500',
  city: 'Recife',
  maxSeatsPerOrder: 4,
  hasWaitingRoom: hasWaitingRoom,
  description: description,
  sectors: sectors,
);
