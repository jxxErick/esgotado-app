import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/core/duration_words.dart';

void main() {
  test('is watched as a clock', () {
    expect(const Duration(minutes: 8, seconds: 41).clockWords, '8:41');
    expect(const Duration(minutes: 10).clockWords, '10:00');
    expect(const Duration(seconds: 9).clockWords, '0:09');
    expect(const Duration(hours: 1, minutes: 5).clockWords, '1:05:00');
  });

  test('is only zero when there is nothing left', () {
    expect(const Duration(milliseconds: 1).clockWords, '0:01');
    expect(const Duration(milliseconds: 1001).clockWords, '0:02');
    expect(Duration.zero.clockWords, '0:00');
    expect(const Duration(seconds: -3).clockWords, '0:00');
  });

  test('is heard with no hurry', () {
    expect(
      const Duration(minutes: 8, seconds: 41).aboutWords,
      'cerca de 9 minutos',
    );
    expect(const Duration(minutes: 5).aboutWords, 'cerca de 5 minutos');
    expect(
      const Duration(minutes: 4, seconds: 59).aboutWords,
      'cerca de 5 minutos',
    );
    expect(const Duration(seconds: 59).aboutWords, 'cerca de 1 minuto');
    expect(const Duration(seconds: 29).aboutWords, 'menos de 1 minuto');
    expect(Duration.zero.aboutWords, 'menos de 1 minuto');
  });
}
