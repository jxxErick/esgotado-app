/// Dates as people say them, in the hour of the phone.
///
/// The names are here because they are few and never change. The ones of `intl`
/// have to be loaded first, and come as "segunda-feira" and "jan.".
extension DateWords on DateTime {
  static const _weekdays = [
    'Segunda',
    'Terça',
    'Quarta',
    'Quinta',
    'Sexta',
    'Sábado',
    'Domingo',
  ];

  static const _months = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];

  /// "16"
  String get dayNumber => '${toLocal().day}';

  /// "jan"
  String get shortMonth => _months[toLocal().month - 1].substring(0, 3);

  /// "21:00"
  String get hourWords => exactHourWords.substring(0, 5);

  /// "21:00:07"
  String get exactHourWords {
    final DateTime(:hour, :minute, :second) = toLocal();
    return [
      for (final number in [hour, minute, second]) '$number'.padLeft(2, '0'),
    ].join(':');
  }

  /// "Sábado, 16 de janeiro", and "de 2035" when it is far away.
  String dayWords({required DateTime now}) => [
    '$_weekday, $_dayOfTheMonth',
    if (_isFarFrom(now)) 'de ${toLocal().year}',
  ].join(' ');

  /// "Sábado, 16 de janeiro, às 21:00"
  String whenWords({required DateTime now}) =>
      '${dayWords(now: now)}, às $hourWords';

  /// "Hoje" on the day itself, and [dayWords] on the others.
  String nearDayWords({required DateTime now}) =>
      isOnDayOf(now) ? 'Hoje' : dayWords(now: now);

  /// "Hoje, 21:00" on the day itself, and [whenWords] on the others.
  String nearWhenWords({required DateTime now}) =>
      isOnDayOf(now) ? 'Hoje, $hourWords' : whenWords(now: now);

  /// "Sáb 16 jan", for where there is little room.
  String shortDayWords({required DateTime now}) => [
    _weekday.substring(0, 3),
    dayNumber,
    shortMonth,
    if (_isFarFrom(now)) '${toLocal().year}',
  ].join(' ');

  /// "hoje às 18:02", "ontem às 18:02" or "23 de dezembro às 18:02".
  String momentWords({required DateTime now}) =>
      '${pastDayWords(now: now)} às $hourWords';

  /// "hoje", "ontem", "23 de dezembro" or "24 de dezembro de 2025".
  String pastDayWords({required DateTime now}) {
    final DateTime(:year, :month, :day) = now.toLocal();
    return switch (this) {
      _ when !isBefore(DateTime(year, month, day)) => 'hoje',
      _ when !isBefore(DateTime(year, month, day - 1)) => 'ontem',
      _ when _isFarFrom(now) => '$_dayOfTheMonth de ${toLocal().year}',
      _ => _dayOfTheMonth,
    };
  }

  /// The days are the ones of the phone.
  bool isOnDayOf(DateTime now) {
    final DateTime(:year, :month, :day) = now.toLocal();
    final own = toLocal();
    return own.year == year && own.month == month && own.day == day;
  }

  String get _weekday => _weekdays[toLocal().weekday - 1];

  /// More than a year, when the same day could be of another one.
  bool _isFarFrom(DateTime now) {
    final DateTime(:year, :month, :day) = now.toLocal();
    return isBefore(DateTime(year - 1, month, day)) ||
        !isBefore(DateTime(year + 1, month, day + 1));
  }

  /// The first day of a month is "1º", and only the first.
  String get _dayOfTheMonth {
    final DateTime(:month, :day) = toLocal();
    return '$day${day == 1 ? 'º' : ''} de ${_months[month - 1]}';
  }
}
