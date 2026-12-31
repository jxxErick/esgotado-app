import 'dart:async';

import 'package:soldout/data/repositories/ticket_repository.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/tickets/view_models/event_tickets_state.dart';

/// The tickets for one event. It asks nothing to the server, so nothing here
/// can go wrong at the door.
class EventTicketsViewModel({
  required final String _eventId,
  required final TicketRepository _tickets,
  required final ServerClock _clock,
}) extends StateNotifier<EventTicketsState> {
  this : super(EventTicketsState(now: _clock.now())) {
    _reading = _tickets.watch().listen(_onWallet);
  }

  StreamSubscription<Wallet>? _reading;

  void resume() => state = state.copyWith(now: _clock.now());

  @override
  void dispose() {
    unawaited(_reading?.cancel());
    super.dispose();
  }

  void _onWallet(Wallet wallet) => state = EventTicketsState(
    now: _clock.now(),
    event: wallet.of(_eventId),
    isRead: true,
  );
}
