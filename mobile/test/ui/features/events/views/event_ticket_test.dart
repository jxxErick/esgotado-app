import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/event.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/ui/core/widgets/even_line.dart';
import 'package:soldout/ui/features/events/views/event_ticket.dart';

import '../../../../fakes/some_events.dart';
import '../../../for_everyone.dart';
import '../../../on_both_phones.dart';

Future<void> main() async {
  final now = DateTime(2026, 12, 25, 10);
  void touch() {}
  EventTicket ticketOf(Event event) =>
      EventTicket(event: event, now: now, onTap: touch);
  final rock = someEvent(
    0,
    title: 'Noite do Rock',
    startsAt: DateTime(2027, 1, 16, 21),
    hasWaitingRoom: true,
  );
  final soiree = someEvent(
    1,
    title: 'Sarau de Domingo',
    startsAt: DateTime(2027, 1, 24, 17),
    city: 'Olinda',
    priceFrom: const Money(3000),
  );

  await goldenTest(
    'the ticket of an event',
    fileName: 'event_ticket',
    builder: () => onBothPhones({
      'with a line': ticketOf(rock),
      'a longer title': ticketOf(soiree),
      'no price yet': ticketOf(someEvent(2, priceFrom: null)),
      'larger letters': MediaQuery.withClampedTextScaling(
        minScaleFactor: 1.6,
        child: ticketOf(rock),
      ),
      'still coming': const BlankTickets(),
    }, height: 540),
  );

  await goldenTest(
    'the ticket beside a taller one',
    fileName: 'event_ticket_in_columns',
    builder: () => onBothPhones(
      {
        'in columns': EvenLine(
          columns: 2,
          children: [ticketOf(rock), ticketOf(soiree)],
        ),
      },
      width: 760,
      height: 220,
    ),
  );

  await goldenTest(
    'the ticket under the finger',
    fileName: 'event_ticket_pressed',
    whilePerforming: press(find.byType(EventTicket)),
    builder: () => onBothPhones({'pressed': ticketOf(rock)}, height: 240),
  );

  await goldenTest(
    'the ticket that the keyboard is on',
    fileName: 'event_ticket_focused',
    whilePerforming: (tester) async {
      final piece = find.text('Sábado, 16 de janeiro').first;
      Focus.of(tester.element(piece)).requestFocus();
      await tester.pumpAndSettle();
      return null;
    },
    builder: () => onBothPhones({'focused': ticketOf(rock)}, height: 240),
  );

  testWidgets('is one button, that says it all', (tester) async {
    var touches = 0;
    await pumpScreen(
      tester,
      Scaffold(
        body: EventTicket(event: rock, now: now, onTap: () => touches++),
      ),
    );

    expect(
      tester.getSemantics(find.byType(EventTicket)),
      isSemantics(
        label:
            'Noite do Rock, Sábado, 16 de janeiro, às 21:00, '
            'Arena Recife, Recife, a partir de R\$\u00a0120,00, com fila',
        isButton: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.byType(EventTicket));
    expect(touches, 1);
  });
}
