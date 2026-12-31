import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/use_cases/schedule_turn_notice_use_case.dart';

import '../../fakes/fake_notice_repository.dart';
import '../../fakes/fake_pending_repository.dart';
import '../../fakes/fake_settings_repository.dart';
import '../../fakes/some_pending.dart';
import '../../fakes/some_spots.dart';
import '../../fakes/turn_notifier.dart';

void main() {
  const key = NoticeKey(kind: .turn, eventId: 'event-1');
  final later = DateTime.utc(2027, 1, 10, 13, 40);
  final place = somePendingPlace(somePlace());

  /// What the phone tells at the turn of [somePlace].
  final notice = TurnNotice(
    eventId: 'event-1',
    eventTitle: 'Noite do Rock',
    turnAt: somePlace().turnAt,
    passUntil: somePlace().passUntil,
  );

  late FakePendingRepository pending;
  late FakeSettingsRepository settings;
  late FakeNoticeRepository notices;
  late ScheduleTurnNoticeUseCase schedule;

  setUp(() {
    pending = FakePendingRepository(items: [place]);
    settings = FakeSettingsRepository();
    notices = FakeNoticeRepository();
    schedule = turnNotifier(
      pending: pending,
      settings: settings,
      notices: notices,
    );
  });

  test('nobody is called without having asked for it', () async {
    expect(await schedule(), NoticeStatus.off);
    await schedule.follow(place);

    expect(notices.scheduled, isEmpty);
    expect(notices.asked, isEmpty);
  });

  test('asks the phone when it is turned on, and calls at the turn', () async {
    notices
      ..allows = .denied
      ..allowsAfterAsking = .onTime;

    expect(await schedule.turnOn(), NoticeStatus.on);

    expect(notices.asked, ['to notify']);
    expect(notices.scheduled, {key: notice});
    expect(settings.notices, {NoticeKind.turn: true});
  });

  test('is one choice for all the lines', () async {
    final other = somePendingPlace(
      somePlace(eventId: 'event-2', turnAt: later),
      eventTitle: 'Riso Solto',
    );
    // There is no turn to wait for in the others.
    pending.items = [place, other, somePending(eventId: 'event-3')];

    await schedule.turnOn();
    expect(notices.scheduled.keys.map((it) => it.eventId), [
      'event-1',
      'event-2',
    ]);

    expect(await schedule.turnOff(), NoticeStatus.off);
    expect(notices.scheduled, isEmpty);
    expect(settings.notices, {NoticeKind.turn: false});
  });

  test('whoever says no to the phone is not called, and knows it', () async {
    notices.allows = .denied;

    expect(await schedule.turnOn(), NoticeStatus.blocked);
    expect(notices.scheduled, isEmpty);

    // The person may change their mind in the settings, at any time.
    notices.allows = .onTime;
    expect(await schedule(), NoticeStatus.on);
    expect(notices.scheduled, {key: notice});

    notices.allows = .denied;
    expect(await schedule(), NoticeStatus.blocked);
    expect(notices.scheduled, isEmpty);
  });

  test('without the exact hour it still calls, and may be late', () async {
    notices
      ..allows = .late
      ..allowsAfterAlarms = .onTime;

    expect(await schedule.turnOn(), NoticeStatus.late);
    expect(notices.scheduled, {key: notice});

    expect(await schedule.askToBeOnTime(), NoticeStatus.on);
    expect(notices.asked, ['to notify', 'to be on time']);
    expect(notices.scheduled, {key: notice});
  });

  group('along with the line', () {
    setUp(() => settings.notices[.turn] = true);

    test('the hour changes, and the notice with it', () async {
      await schedule.follow(place);
      await schedule.follow(somePendingPlace(somePlace(turnAt: later)));

      expect(notices.scheduled, {
        key: notice.copyWith(
          turnAt: later,
          passUntil: later.add(const Duration(minutes: 15)),
        ),
      });
    });

    test('when the turn comes, there is nothing left to tell', () async {
      await schedule.follow(place);
      await schedule.follow(somePendingPass(somePass()));

      expect(notices.scheduled, isEmpty);
    });

    test('nor when it will not come', () async {
      await schedule.follow(place);
      await schedule.cancel('event-1');

      expect(notices.scheduled, isEmpty);
    });
  });
}
