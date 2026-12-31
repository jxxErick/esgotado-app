import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/core/date_words.dart';

void main() {
  // All of them in the hour of the phone, wherever this test runs.
  final now = DateTime(2026, 12, 25, 18, 2);

  test('says the day as people do', () {
    expect(
      DateTime(2027, 1, 16, 21).dayWords(now: now),
      'Sábado, 16 de janeiro',
    );
    expect(DateTime(2027, 3, 1, 21).dayWords(now: now), 'Segunda, 1º de março');
  });

  test('says the year only when it is not the next one', () {
    expect(
      DateTime(2027, 12, 25, 23, 59).dayWords(now: now),
      'Sábado, 25 de dezembro',
    );
    expect(
      DateTime(2027, 12, 26).dayWords(now: now),
      'Domingo, 26 de dezembro de 2027',
    );
    expect(
      DateTime(2035, 3, 17, 22).dayWords(now: now),
      'Sábado, 17 de março de 2035',
    );
  });

  test('gives the pieces of the date for the stub', () {
    final day = DateTime(2027, 1, 6, 9, 5);

    expect(day.dayNumber, '6');
    expect(day.shortMonth, 'jan');
    expect(day.hourWords, '09:05');
  });

  test('says the day in little room', () {
    expect(DateTime(2027, 1, 6, 9).shortDayWords(now: now), 'Qua 6 jan');
    expect(DateTime(2035, 3, 17).shortDayWords(now: now), 'Sáb 17 mar 2035');
  });

  test('of the day that is today, says so', () {
    final show = DateTime(2026, 12, 25, 21);
    final after = DateTime(2026, 12, 26);

    expect(show.nearDayWords(now: now), 'Hoje');
    expect(show.nearWhenWords(now: now), 'Hoje, 21:00');
    expect(show.nearDayWords(now: after), 'Sexta, 25 de dezembro');
    expect(after.nearDayWords(now: now), 'Sábado, 26 de dezembro');
    expect(after.nearWhenWords(now: now), 'Sábado, 26 de dezembro, às 00:00');
    expect(show.toUtc().nearDayWords(now: now.toUtc()), 'Hoje');
  });

  test('says when something was, from the day that is today', () {
    expect(now.momentWords(now: now), 'hoje às 18:02');
    expect(DateTime(2026, 12, 25).momentWords(now: now), 'hoje às 00:00');
    expect(
      DateTime(2026, 12, 24, 23, 59).momentWords(now: now),
      'ontem às 23:59',
    );
    expect(
      DateTime(2026, 12, 23, 12).momentWords(now: now),
      '23 de dezembro às 12:00',
    );
    expect(
      DateTime(2026, 12, 31, 12).momentWords(now: DateTime(2027, 1, 1, 8)),
      'ontem às 12:00',
    );
  });

  test('of what is long gone, says the year', () {
    expect(
      DateTime(2025, 12, 25).momentWords(now: now),
      '25 de dezembro às 00:00',
    );
    expect(
      DateTime(2025, 12, 24, 23, 59).momentWords(now: now),
      '24 de dezembro de 2025 às 23:59',
    );
    expect(
      DateTime(2025, 3, 1, 21).dayWords(now: now),
      'Sábado, 1º de março de 2025',
    );
  });

  test('a date in UTC is said in the hour of the phone', () {
    final day = DateTime(2027, 1, 16, 21);

    expect(day.toUtc().dayWords(now: now.toUtc()), day.dayWords(now: now));
    expect(day.toUtc().hourWords, '21:00');
    expect(now.toUtc().momentWords(now: now.toUtc()), 'hoje às 18:02');
  });
}
