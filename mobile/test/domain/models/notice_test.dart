import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/notice.dart';

import '../../fakes/some_tickets.dart';

void main() {
  final turn = TurnNotice(
    eventId: 'event-1',
    eventTitle: 'Noite do Rock',
    turnAt: DateTime.utc(2027, 1, 10, 13, 20),
    passUntil: DateTime.utc(2027, 1, 10, 13, 35),
  );

  test('the one of the turn rings when the door is already open', () {
    expect(turn.ringsAt, DateTime.utc(2027, 1, 10, 13, 20, 3));
  });

  test('the one of the event leaves time to get there', () {
    final reminder = someTickets(startsAt: DateTime.utc(2027, 1, 17)).reminder;

    expect(reminder?.ringsAt, DateTime.utc(2027, 1, 16, 21));
    expect(reminder?.venueName, 'Arena Recife');
  });

  test('with everybody already in, there is nothing to remind of', () {
    final inside = aTicket('C7', usedAt: DateTime.utc(2027, 1, 16, 23));

    expect(someTickets(tickets: [inside]).reminder, isNull);
    expect(someTickets(tickets: [inside, aTicket('C8')]).reminder, isNotNull);
  });

  test('an event has one of each kind, whatever the hour', () {
    final later = turn.copyWith(turnAt: DateTime.utc(2027, 1, 10, 14));

    expect(later.key, turn.key);
    expect(turn.key, isNot(someTickets().reminder?.key));
    expect(turn.key, isNot(const NoticeKey(kind: .turn, eventId: 'event-2')));
  });
}
