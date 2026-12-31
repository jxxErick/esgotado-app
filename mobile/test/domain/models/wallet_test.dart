import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/wallet.dart';

import '../../fakes/some_tickets.dart';

void main() {
  final starts = DateTime.utc(2027, 1, 17);
  final tonight = someTickets(startsAt: starts);
  final before = someTickets(
    eventId: 'event-0',
    startsAt: starts.subtract(const Duration(days: 9)),
  );
  final after = someTickets(
    eventId: 'event-2',
    startsAt: starts.add(const Duration(days: 12)),
  );
  final wallet = Wallet(events: [before, tonight, after]);

  test('an event is still ahead of whoever is late for it', () {
    final late = starts.add(const Duration(hours: 3));

    expect(wallet.aheadOf(late), [tonight, after]);
    expect(wallet.behind(late), [before]);
  });

  test('the morning after, it is over', () {
    final morning = starts.add(const Duration(hours: 12));

    expect(wallet.aheadOf(morning), [after]);
    expect(wallet.behind(morning), [tonight, before]);
  });

  test('counts the tickets that may still open a door', () {
    final alone = someTickets(
      startsAt: starts,
      tickets: [
        aTicket('C7', usedAt: starts),
        aTicket('C8'),
      ],
    );

    expect(wallet.countOfUse(starts), 4);
    expect(Wallet(events: [before, alone]).countOfUse(starts), 1);
    expect(const Wallet().countOfUse(starts), 0);
  });

  test('opens at the first ticket that nobody used', () {
    int firstOf(List<bool> used) => someTickets(
      tickets: [
        for (final (index, isUsed) in used.indexed)
          aTicket('C$index', usedAt: isUsed ? starts : null),
      ],
    ).firstOfUse;

    expect(firstOf([false, false]), 0);
    expect(firstOf([true, true, false]), 2);
    expect(firstOf([true, true]), 0);
  });

  test('finds the tickets of an event', () {
    expect(wallet.of('event-2'), after);
    expect(wallet.of('event-9'), isNull);
  });
}
