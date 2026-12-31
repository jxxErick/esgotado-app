import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/features/tickets/view_models/tickets_view_model.dart';
import 'package:soldout/ui/features/tickets/views/tickets_at_hand.dart';

import '../../../../fakes/event_reminder.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_ticket_repository.dart';

void main() {
  testWidgets('in any tab, asks each time that the app comes back', (
    tester,
  ) async {
    final tickets = FakeTicketRepository();
    final viewModel = TicketsViewModel(
      tickets: tickets,
      sessions: FakeSessionRepository(whoIsIn: FakeSessionRepository.ana),
      remindOfEvents: eventReminder(tickets: tickets),
      clock: ServerClock(),
    );
    addTearDown(viewModel.dispose);
    await tester.pumpWidget(
      TicketsAtHand(viewModel: viewModel, child: const SizedBox.expand()),
    );
    expect(tickets.questions, 1);

    Future<void> be(AppLifecycleState state) async {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }

    await be(.inactive);
    await be(.resumed);
    expect(tickets.questions, 1, reason: 'It was in sight all the time');

    await be(.inactive);
    await be(.hidden);
    await be(.paused);
    expect(tickets.questions, 1, reason: 'Nobody asks in the background');

    await be(.hidden);
    await be(.inactive);
    await be(.resumed);
    expect(tickets.questions, 2);
  });
}
