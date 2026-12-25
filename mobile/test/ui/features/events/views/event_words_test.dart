import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/features/events/views/event_words.dart';

import '../../../../fakes/some_events.dart';

void main() {
  final now = DateTime(2027, 1, 10);
  final event = someDetails(startsAt: DateTime(2027, 1, 16, 21));

  test('the invitation says what, when, where, and how to buy', () {
    final page = Uri.parse('https://esgotado.invalid/eventos/event-1');

    expect(event.invitation(now: now, page: page), '''
Noite do Rock
Sábado, 16 de janeiro, às 21:00
Arena Recife, Recife
https://esgotado.invalid/eventos/event-1''');
  });

  test('the one of the demo has no address, for there is no page', () {
    expect(event.invitation(now: now), endsWith('Arena Recife, Recife'));
  });

  test('the map gets the name of the place too', () {
    expect(event.placeOnMap, 'Arena Recife, Av. do Cais, 500, Recife');
  });

  test('a ticket says only what it has', () {
    final ticket = someEvent(1, startsAt: event.startsAt, priceFrom: null);

    expect(
      ticket.spoken(now: now),
      'Noite 1, Sábado, 16 de janeiro, às 21:00, Arena Recife, Recife',
    );
  });
}
