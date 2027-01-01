import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/domain/use_cases/sign_out_use_case.dart';

import '../../fakes/fake_check_in_repository.dart';
import '../../fakes/fake_hold_repository.dart';
import '../../fakes/fake_notice_repository.dart';
import '../../fakes/fake_order_repository.dart';
import '../../fakes/fake_pending_repository.dart';
import '../../fakes/fake_seat_repository.dart';
import '../../fakes/fake_session_repository.dart';
import '../../fakes/fake_ticket_repository.dart';
import '../../fakes/fake_waiting_room_repository.dart';
import '../../fakes/some_orders.dart';
import '../../fakes/some_pending.dart';
import '../../fakes/some_seats.dart';
import '../../fakes/some_spots.dart';
import '../../fakes/some_tickets.dart';

void main() {
  test('nothing of the person stays on the phone', () async {
    final sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
    final holds = FakeHoldRepository(open: someHold());
    final seats = FakeSeatRepository()..keepChoice('event-2', [aSeat('C7')]);
    final line = FakeWaitingRoomRepository(known: [somePass()]);
    final orders = FakeOrderRepository(orders: [someOrder()]);
    await orders.mine();
    final pending = FakePendingRepository(items: [somePending()]);
    final tickets = FakeTicketRepository(
      wallet: Wallet(events: [someTickets()], updatedAt: DateTime.utc(2027)),
    );

    final checkIns = FakeCheckInRepository();
    final notices = FakeNoticeRepository();
    await notices.schedule(
      TurnNotice(
        eventId: 'event-1',
        eventTitle: 'Noite do Rock',
        turnAt: DateTime.utc(2027),
        passUntil: DateTime.utc(2027),
      ),
    );

    await SignOutUseCase(
      sessions: sessions,
      seats: seats,
      line: line,
      holds: holds,
      orders: orders,
      pending: pending,
      tickets: tickets,
      checkIns: checkIns,
      notices: notices,
    )();

    expect(sessions.session.value, isNull);
    expect(seats.choiceIn('event-2'), isEmpty);
    expect(line.spots.value, isEmpty);
    expect(holds.open.value, isEmpty);
    expect(orders.seen('order-1'), isNull);
    expect(pending.items, isEmpty);
    expect(tickets.wallet, const Wallet());
    expect(checkIns.isForgotten, isTrue);
    expect(notices.scheduled, isEmpty);
    // The seats are still kept for them: it is only this phone that forgets.
    expect(holds.released, isEmpty);
  });
}
