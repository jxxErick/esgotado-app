import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/domain/use_cases/remind_of_events_use_case.dart';

import '../../fakes/event_reminder.dart';
import '../../fakes/fake_notice_repository.dart';
import '../../fakes/fake_settings_repository.dart';
import '../../fakes/fake_ticket_repository.dart';
import '../../fakes/some_tickets.dart';

void main() {
  final now = DateTime.utc(2027, 1, 10);
  final rock = someTickets();
  final comedy = someTickets(
    eventId: 'event-2',
    title: 'Riso Solto',
    startsAt: DateTime.utc(2027, 1, 29, 23, 30),
  );
  final past = someTickets(eventId: 'event-9', startsAt: DateTime.utc(2026));

  late FakeTicketRepository tickets;
  late FakeSettingsRepository settings;
  late FakeNoticeRepository notices;
  late RemindOfEventsUseCase remind;

  setUp(() {
    tickets = FakeTicketRepository(
      wallet: Wallet(events: [past, rock, comedy]),
    );
    settings = FakeSettingsRepository();
    notices = FakeNoticeRepository();
    remind = eventReminder(
      tickets: tickets,
      settings: settings,
      notices: notices,
      clock: ServerClock()..learn(now, trip: Duration.zero),
    );
  });

  test('on a phone that may notify, nobody has to ask for it', () async {
    expect(await remind(), NoticeStatus.on);

    expect(notices.scheduled.values, [rock.reminder, comedy.reminder]);
    expect(notices.asked, isEmpty);
  });

  test('on another one, waits for the person to want it', () async {
    notices
      ..allows = .denied
      ..allowsAfterAsking = .onTime;
    expect(await remind(), NoticeStatus.unasked);
    expect(notices.scheduled, isEmpty);
    expect(notices.asked, isEmpty);

    expect(await remind.turnOn(), NoticeStatus.on);
    expect(notices.asked, ['to notify']);
    expect(notices.scheduled, hasLength(2));
  });

  test('a no is a no, and is remembered', () async {
    await remind();

    expect(await remind.turnOff(), NoticeStatus.off);

    expect(notices.scheduled, isEmpty);
    expect(settings.notices, {NoticeKind.eventDay: false});
    expect(await remind(), NoticeStatus.off);
  });

  test('goes along with the tickets', () async {
    await remind();
    final inside = [aTicket('C7', usedAt: now), aTicket('C8', usedAt: now)];
    final postponed = DateTime.utc(2027, 2, 3, 23);
    tickets.wallet = Wallet(
      events: [
        rock.copyWith(tickets: inside),
        comedy.copyWith(startsAt: postponed),
      ],
    );

    await remind();

    expect(notices.scheduled.values, [
      comedy.copyWith(startsAt: postponed).reminder,
    ]);
  });
}
