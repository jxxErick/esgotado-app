import 'dart:math';

import 'package:soldout/demo/demo_venue.dart';
import 'package:soldout/domain/models/plain_text.dart';

/// An event of the demo. It follows the calendar instead of having a date, so
/// that the demo never has only old events to show.
class const DemoEvent({
  /// The last two digits of its id: every one has its own.
  required final int number,
  required final String title,
  required final String category,
  required final DemoVenue venue,

  /// One for each sector of the [venue].
  required final List<double> prices,

  /// How many times the [weekday] comes round before the event.
  required final int week,

  /// As in [DateTime.saturday].
  required final int weekday,
  required final int hour,
  final int minute = 0,
  final String? description,
  final bool waitingRoomEnabled = false,
  final bool isSoldOut = false,

  /// The seats that the person has since before the demo.
  final List<({int sector, int row, int number})> bought = const [],
}) {
  static const maxSeatsPerOrder = 4;

  String get id => _idWith();

  /// The seats have ids like the ones of the API too.
  String sectorId(int sector) => _idWith(sector: sector + 1);

  String seatId({required int sector, required int row, required int number}) =>
      _idWith(sector: sector + 1, row: row + 1, seat: number);

  Set<String> get boughtSeatIds => {
    for (final (:sector, :row, :number) in bought)
      seatId(sector: sector, row: row, number: number),
  };

  /// Always after today, at the time that the clocks of the place will show.
  DateTime startsAt(DateTime today) {
    final wait = (weekday - today.weekday - 1) % DateTime.daysPerWeek + 1;
    final day = today.day + wait + (week - 1) * DateTime.daysPerWeek;
    return DateTime(today.year, today.month, day, hour, minute).toUtc();
  }

  /// The search does not mind accents and capitals, as in the catalog.
  bool isFoundBy({
    required String text,
    required String city,
    required String? category,
  }) =>
      (category == null || category == this.category) &&
      (city.isEmpty || city.plain == venue.city.plain) &&
      '$title ${venue.name} ${venue.city}'.plain.contains(text.plain);

  Map<String, Object?> toShowcaseJson(DateTime today) => {
    'id': id,
    'title': title,
    'category': category,
    'startsAt': startsAt(today).toIso8601String(),
    'venueName': venue.name,
    'city': venue.city,
    'priceFrom': prices.reduce(min),
    'waitingRoomEnabled': waitingRoomEnabled,
  };

  Map<String, Object?> toGateJson(DateTime today) => {
    'eventId': id,
    'title': title,
    'venueName': venue.name,
    'city': venue.city,
    'startsAt': startsAt(today).toIso8601String(),
  };

  Map<String, Object?> toDetailsJson(DateTime today) => {
    'id': id,
    'title': title,
    'description': description,
    'category': category,
    'startsAt': startsAt(today).toIso8601String(),
    'venueName': venue.name,
    'city': venue.city,
    'address': venue.address,
    'maxSeatsPerOrder': maxSeatsPerOrder,
    'waitingRoomEnabled': waitingRoomEnabled,
    'sectors': [
      for (final (index, sector) in venue.sectors.indexed)
        {
          'id': sectorId(index),
          'name': sector.name,
          'rowCount': sector.rows,
          'seatsPerRow': sector.seatsPerRow,
          'price': prices[index],
        },
    ],
  };

  String _idWith({int sector = 0, int row = 0, int seat = 0}) {
    String digits(int value, int count) => '$value'.padLeft(count, '0');
    return 'de30${digits(row, 4)}-${digits(seat, 4)}-4000-'
        '8${digits(sector, 3)}-${digits(number, 12)}';
  }
}
