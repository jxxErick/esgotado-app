import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/server_clock.dart';

void main() {
  final phone = DateTime.utc(2027, 1, 16, 21, 0, 0, 400);

  T at<T>(DateTime time, T Function() body) =>
      withClock(Clock.fixed(time), body);

  test('is the hour of the phone until the server says otherwise', () {
    expect(at(phone.toLocal(), ServerClock().now), phone);
  });

  test('does not move for an answer that agrees with it', () {
    final clock = ServerClock();

    at(phone, () {
      // 21:00:00.400 on the server too, written with no fraction.
      clock.learn(
        DateTime.utc(2027, 1, 16, 21),
        trip: const Duration(milliseconds: 80),
      );
      expect(clock.now(), phone);
    });
  });

  test('a long wait is no reason to move either', () {
    final clock = ServerClock();

    at(phone, () {
      // The server stamped it as it left, or half a minute ago: nobody knows.
      clock.learn(
        phone.subtract(const Duration(seconds: 25, milliseconds: 400)),
        trip: const Duration(seconds: 30),
      );
      expect(clock.now(), phone);
    });
  });

  test('an alarm goes by the clock of the phone', () {
    final clock = ServerClock();
    final turn = phone.add(const Duration(minutes: 16));
    expect(clock.onThisPhone(turn), turn);

    // The phone is ten minutes ahead, so it is there ten minutes sooner.
    const ahead = Duration(minutes: 10);
    at(phone, () => clock.learn(phone.subtract(ahead), trip: Duration.zero));
    final alarm = clock.onThisPhone(turn);

    expect(at(alarm, clock.now), turn);
    expect(alarm.difference(turn).inSeconds, closeTo(ahead.inSeconds, 1));
  });

  for (final (name, off) in [
    ('ahead', const Duration(minutes: 3, milliseconds: 250)),
    ('behind', -const Duration(hours: 1, milliseconds: 730)),
  ]) {
    test('on a phone that is $name, gets closer at each answer', () {
      final clock = ServerClock();
      final chance = Random(8040);
      var server = DateTime.utc(2027, 1, 16, 21);
      Duration error() =>
          at(server.add(off), clock.now).difference(server).abs();

      var last = error();
      for (var answer = 0; answer < 60; answer++) {
        final there = Duration(milliseconds: 10 + chance.nextInt(150));
        final back = Duration(milliseconds: 10 + chance.nextInt(150));
        server = server.add(Duration(milliseconds: chance.nextInt(9000)));
        final date = server.copyWith(millisecond: 0);
        server = server.add(back);
        at(server.add(off), () => clock.learn(date, trip: there + back));

        expect(error(), lessThanOrEqualTo(last));
        last = error();
        if (answer == 0) {
          expect(last, lessThan(const Duration(milliseconds: 1320)));
        }
      }

      // On a clock that shows seconds, nobody can tell.
      expect(last, lessThan(const Duration(milliseconds: 500)));
    });
  }
}
