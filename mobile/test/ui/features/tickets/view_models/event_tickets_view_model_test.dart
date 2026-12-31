import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/features/tickets/view_models/event_tickets_view_model.dart';

import '../../../../fakes/fake_ticket_repository.dart';
import '../../../../fakes/fake_time.dart';
import '../../../../fakes/some_tickets.dart';

void main() {
  const moment = Duration(seconds: 1);
  final starts = DateTime.utc(2027, 1, 17);
  final rock = someTickets(startsAt: starts);

  late FakeTime time;
  late FakeTicketRepository tickets;
  late ServerClock clock;

  setUp(() {
    time = FakeTime();
    clock = time.run(ServerClock.new)
      ..learn(starts.subtract(const Duration(hours: 1)), trip: Duration.zero);
    tickets = FakeTicketRepository(wallet: Wallet(events: [rock]));
  });

  EventTicketsViewModel open([String eventId = 'event-1']) {
    final viewModel = time.run(
      () => EventTicketsViewModel(
        eventId: eventId,
        tickets: tickets,
        clock: clock,
      ),
    );
    addTearDown(viewModel.dispose);
    return viewModel;
  }

  test('has what the phone has, and asks nothing to the server', () async {
    final viewModel = open();
    expect(viewModel.state.isRead, isFalse);
    expect(viewModel.state.event, isNull);

    await time.pass(moment);

    expect(viewModel.state.isRead, isTrue);
    expect(viewModel.state.event, rock);
    expect(tickets.questions, 0);
  });

  test('without tickets for the event, there is nothing to open', () async {
    final viewModel = open('event-9');
    await time.pass(moment);

    expect(viewModel.state.isRead, isTrue);
    expect(viewModel.state.event, isNull);
    expect(viewModel.state.isOfUse, isFalse);
  });

  test('sees that somebody went in', () async {
    final viewModel = open();
    await time.pass(moment);

    final inside = rock.copyWith(
      tickets: [
        aTicket('C7', usedAt: starts),
        aTicket('C8'),
      ],
    );
    tickets.next = Wallet(events: [inside]);
    await tickets.refresh();
    await time.pass(moment);

    expect(viewModel.state.event, inside);
  });

  test('is of use until long after it starts', () async {
    final viewModel = open();
    await time.pass(moment);
    expect(viewModel.state.isOfUse, isTrue);

    await time.pass(const Duration(hours: 5));
    time.run(viewModel.resume);
    expect(viewModel.state.isOfUse, isTrue);

    await time.pass(const Duration(hours: 9));
    time.run(viewModel.resume);
    expect(viewModel.state.isOfUse, isFalse);
  });
}
