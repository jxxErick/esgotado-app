/// An event of the demo. It follows the calendar instead of having a date, so
/// that the demo never has only old events to show.
class const DemoEvent({
  required final String id,
  required final String title,
  required final String category,
  required final String venueName,
  required final String city,
  required final double priceFrom,

  /// How many times the [weekday] comes round before the event.
  required final int week,

  /// As in [DateTime.saturday].
  required final int weekday,
  required final int hour,
  final int minute = 0,
  final bool waitingRoomEnabled = false,
}) {
  /// Always after today, at the time that the clocks of the place will show.
  DateTime startsAt(DateTime today) {
    final wait = (weekday - today.weekday - 1) % DateTime.daysPerWeek + 1;
    final day = today.day + wait + (week - 1) * DateTime.daysPerWeek;
    return DateTime(today.year, today.month, day, hour, minute).toUtc();
  }

  Map<String, Object?> toShowcaseJson(DateTime today) => {
    'id': id,
    'title': title,
    'category': category,
    'startsAt': startsAt(today).toIso8601String(),
    'venueName': venueName,
    'city': city,
    'priceFrom': priceFrom,
    'waitingRoomEnabled': waitingRoomEnabled,
  };
}
