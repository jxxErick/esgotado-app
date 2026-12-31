import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/ticket.dart';
import 'package:soldout/ui/features/tickets/views/ticket_words.dart';

import '../../../../fakes/some_tickets.dart';

void main() {
  final starts = DateTime(2027, 1, 16, 21);
  final arrived = DateTime(2027, 1, 16, 20, 14);

  String? usedWordsOf(List<Ticket> tickets) =>
      someTickets(tickets: tickets).usedWords;

  test('counts the tickets', () {
    expect(someTickets().countWords, '2 ingressos');
    expect(someTickets(tickets: [aTicket('C7')]).countWords, '1 ingresso');
  });

  test('says who is already in', () {
    final c7 = aTicket('C7', usedAt: arrived);
    final c8 = aTicket('C8', usedAt: arrived);

    expect(usedWordsOf([aTicket('C7')]), isNull);
    expect(usedWordsOf([c7]), 'Entrou às 20:14');
    expect(usedWordsOf([c7, aTicket('C8')]), '1 de 2 já entrou');
    expect(usedWordsOf([c7, c8]), 'Os 2 já entraram');
    expect(usedWordsOf([c7, c8, aTicket('C9')]), '2 de 3 já entraram');
  });

  test('without the hour, says that it was used all the same', () {
    final used = aTicket('C7').copyWith(status: .used);

    expect(usedWordsOf([used]), 'Já entrou');
  });

  test('a screen reader hears the day, and who is in', () {
    final event = someTickets(
      startsAt: starts,
      tickets: [
        aTicket('C7', usedAt: arrived),
        aTicket('C8'),
      ],
    );

    expect(
      event.spoken(now: DateTime(2027, 1, 16, 20, 15)),
      'Noite do Rock, Hoje, às 21:00, Arena Recife, Recife, 2 ingressos, '
      '1 de 2 já entrou',
    );
    expect(
      someTickets(startsAt: starts).spoken(now: DateTime(2027, 1, 15, 23)),
      'Noite do Rock, Sábado, 16 de janeiro, às 21:00, Arena Recife, Recife, '
      '2 ingressos',
    );
  });
}
