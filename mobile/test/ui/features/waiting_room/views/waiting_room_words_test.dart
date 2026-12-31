import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/features/waiting_room/views/waiting_room_words.dart';

void main() {
  test('says about how long it takes, for whoever wants to leave', () {
    for (final (left, words) in const [
      (Duration(hours: -1), 'em instantes'),
      (Duration(seconds: 29), 'em instantes'),
      (Duration(seconds: 80), 'daqui a 1 minuto'),
      (Duration(minutes: 2), 'daqui a uns 2 minutos'),
      (Duration(minutes: 15, seconds: 48), 'daqui a uns 16 minutos'),
      (Duration(minutes: 59), 'daqui a uns 59 minutos'),
      (Duration(minutes: 60), 'daqui a cerca de 1 hora'),
      (Duration(minutes: 89), 'daqui a cerca de 1 hora'),
      (Duration(minutes: 90), 'daqui a umas 2 horas'),
      (Duration(hours: 3), 'daqui a umas 3 horas'),
    ]) {
      expect(left.awayWords, words, reason: '$left');
    }
  });
}
