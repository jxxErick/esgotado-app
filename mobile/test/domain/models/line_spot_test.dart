import 'package:flutter_test/flutter_test.dart';

import '../../fakes/some_spots.dart';

void main() {
  final turnAt = DateTime.utc(2027, 1, 10, 13, 20);

  group('a place', () {
    test('counts who is ahead, and how much of the way is behind', () {
      final place = somePlace(position: 251, firstPosition: 1001);

      expect(place.ahead, 250);
      expect(place.moved, 750);
      expect(place.progress, 0.75);
    });

    test('at the end of the line has gone nowhere yet', () {
      final place = somePlace(position: 1001, firstPosition: 1001);

      expect(place.moved, 0);
      expect(place.progress, 0);
    });

    test('with nobody ahead is all the way there', () {
      final place = somePlace(position: 1, firstPosition: 1);

      expect(place.ahead, 0);
      expect(place.progress, 1);
    });

    test('is near when it is not worth leaving', () {
      final place = somePlace(turnAt: turnAt);
      bool isNear(Duration before) => place.isNearAt(turnAt.subtract(before));

      expect(isNear(const Duration(minutes: 2, seconds: 1)), isFalse);
      expect(isNear(const Duration(minutes: 2)), isTrue);
      expect(isNear(Duration.zero), isTrue);
      expect(isNear(const Duration(minutes: -1)), isTrue);
    });

    test('knows when to ask again, and until when the pass will be good', () {
      final place = somePlace(
        turnAt: turnAt,
        heardAt: turnAt.subtract(const Duration(minutes: 16)),
      );

      expect(place.askAgainAt, DateTime.utc(2027, 1, 10, 13, 4, 30));
      expect(place.passUntil, DateTime.utc(2027, 1, 10, 13, 35));
    });
  });

  test('a turn is lost with the time of its pass, and a place never is', () {
    final end = DateTime.utc(2027, 1, 10, 13, 35);
    final before = end.subtract(const Duration(seconds: 1));

    expect(somePass(expiresAt: end).isLostAt(before), isFalse);
    expect(somePass(expiresAt: end).isLostAt(end), isTrue);
    expect(someLostTurn().isLostAt(before), isTrue);
    expect(somePlace(turnAt: turnAt).isLostAt(end), isFalse);
  });
}
