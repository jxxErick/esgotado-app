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

  test('finds the tickets of an event', () {
    expect(wallet.of('event-2'), after);
    expect(wallet.of('event-9'), isNull);
  });
}
