import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/seat_map.dart';

import '../../fakes/some_events.dart';
import '../../fakes/some_seats.dart';

void main() {
  final startsAt = DateTime.utc(2027, 1, 17);
  final before = startsAt.subtract(const Duration(seconds: 1));
  final free = SeatMap(
    sectors: [
      someSector('box', [.available]),
    ],
  );
  final soldOut = SeatMap(
    sectors: [
      someSector('box', [.sold]),
    ],
  );

  test('without a line, the seats are open', () {
    final event = someDetails(startsAt: startsAt);

    expect(event.situationAt(before, seats: free), EventSituation.open);
  });

  test('with one, the turn comes first', () {
    final event = someDetails(startsAt: startsAt, hasWaitingRoom: true);

    expect(event.situationAt(before, seats: free), EventSituation.hasLine);
  });

  test('for whoever has the pass, the line is over', () {
    final event = someDetails(startsAt: startsAt, hasWaitingRoom: true);

    expect(
      event.situationAt(before, seats: free, hasPass: true),
      EventSituation.open,
    );
  });

  test('with no seat left, a line leads nowhere', () {
    final event = someDetails(startsAt: startsAt, hasWaitingRoom: true);

    for (final hasPass in [false, true]) {
      expect(
        event.situationAt(before, seats: soldOut, hasPass: hasPass),
        EventSituation.soldOut,
      );
    }
  });

  test('while nobody knows of the seats, there may be one', () {
    final event = someDetails(startsAt: startsAt);

    expect(event.situationAt(before), EventSituation.open);
  });

  test('once it starts there is nothing to sell', () {
    final event = someDetails(startsAt: startsAt);

    expect(event.situationAt(startsAt, seats: free), EventSituation.over);
  });
}
