import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/repositories/local_notice_repository.dart';
import 'package:soldout/data/services/notice_service.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/server_clock.dart';

import '../../fakes/notifying_phone.dart';

void main() {
  final now = DateTime.utc(2027, 1, 10, 13, 4);

  TurnNotice turnOf(String eventId, {DateTime? turnAt}) => TurnNotice(
    eventId: eventId,
    eventTitle: 'Noite do Rock',
    turnAt: turnAt ?? DateTime.utc(2027, 1, 10, 13, 20),
    passUntil: DateTime.utc(2027, 1, 10, 13, 35),
  );
  final day = EventDayNotice(
    eventId: 'event-1',
    eventTitle: 'Noite do Rock',
    venueName: 'Arena Recife',
    startsAt: DateTime.utc(2027, 1, 17),
  );

  late ServerClock serverClock;

  setUp(() {
    debugDefaultTargetPlatformOverride = .android;
    serverClock = ServerClock();
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  LocalNoticeRepository open() => LocalNoticeRepository(
    service: NoticeService(color: const Color(0xFFDE3A17)),
    clock: serverClock,
    textOf: (notice) => (title: notice.eventTitle, body: notice.kind.name),
    channelOf: (kind) => (
      id: kind.name,
      name: kind.name,
      detail: kind.name,
      button: kind.name,
      isUrgent: !kind.mayBeLate,
    ),
  );

  Future<T> atNow<T>(Future<T> Function() body) =>
      withClock(Clock.fixed(now), body);

  Object? whatOf(MethodCall call, String name) => (call.arguments as Map)[name];

  group('what the phone lets it do', () {
    for (final (name, isOn, isExact, turn, eventDay)
        in const <(String, bool, bool, NoticeAccess, NoticeAccess)>[
          ('nothing', false, true, .denied, .denied),
          ('to notify, and not at the hour', true, false, .late, .onTime),
          ('everything', true, true, .onTime, .onTime),
        ]) {
      test(name, () async {
        NotifyingPhone(
          .android,
          answers: {
            'areNotificationsEnabled': isOn,
            'canScheduleExactNotifications': isExact,
          },
        );
        final notices = open();

        expect(await notices.access(.turn), turn);
        expect(await notices.access(.eventDay), eventDay);
      });
    }
  });

  test(
    'says it with the words of the app, at the hour of the notice',
    () async {
      final phone = NotifyingPhone(.android);

      await atNow(() => open().schedule(turnOf('event-1')));

      final scheduled = phone.named('zonedSchedule').single;
      expect(whatOf(scheduled, 'title'), 'Noite do Rock');
      expect(whatOf(scheduled, 'body'), 'turn');
      expect(whatOf(scheduled, 'scheduledDateTime'), '2027-01-10T13:20:03');
    },
  );

  test('on a phone that is ahead, the alarm goes by its clock', () async {
    final phone = NotifyingPhone(.android);
    // Ten o'clock on the server, and ten past ten here.
    withClock(
      Clock.fixed(now),
      () => serverClock.learn(
        now.subtract(const Duration(minutes: 10)),
        trip: Duration.zero,
      ),
    );

    await atNow(() => open().schedule(turnOf('event-1')));

    expect(
      whatOf(phone.named('zonedSchedule').single, 'scheduledDateTime'),
      startsWith('2027-01-10T13:30:0'),
    );
  });

  test('only the turn needs the exact hour', () async {
    final phone = NotifyingPhone(.android);
    final notices = open();

    await atNow(() async {
      await notices.schedule(turnOf('event-1'));
      await notices.schedule(day);
    });

    expect(
      [
        for (final call in phone.named('zonedSchedule'))
          (whatOf(call, 'platformSpecifics')! as Map)['scheduleMode'],
      ],
      ['exactAllowWhileIdle', 'inexactAllowWhileIdle'],
    );
  });

  test('each kind of each event has a place, and keeps it', () async {
    final phone = NotifyingPhone(.android);
    final notices = open();

    await atNow(() async {
      await notices.schedule(turnOf('event-1'));
      await notices.schedule(turnOf('event-2'));
      await notices.schedule(day);
      // Another hour, and the app was closed in the meantime.
      await open().schedule(
        turnOf('event-1', turnAt: DateTime.utc(2027, 1, 10, 13, 40)),
      );
      await open().cancel(day.key);
    });

    final [first, second, third, again] = [
      for (final call in phone.named('zonedSchedule'))
        whatOf(call, 'id')! as int,
    ];
    expect({first, second, third}, hasLength(3));
    expect(again, first);
    expect(whatOf(phone.named('cancel').single, 'id'), third);
    // What fits in the number of Android.
    for (final id in [first, second, third]) {
      expect(id, inInclusiveRange(0, 0x7fffffff));
    }
  });

  test('an hour that has passed is not for telling', () async {
    final phone = NotifyingPhone(.android);

    await atNow(
      () => open().schedule(turnOf('event-1', turnAt: DateTime.utc(2027))),
    );

    expect(phone.named('zonedSchedule'), isEmpty);
    // There may be one from before.
    expect(phone.named('cancel'), hasLength(1));
  });

  group('a touch', () {
    test('comes back as what was scheduled', () async {
      final phone = NotifyingPhone(.android);
      final notices = open();
      await notices.open();
      expect(notices.opening, isNull);
      final touched = <NoticeKey>[];
      notices.touched.listen(touched.add);

      await atNow(() async {
        await notices.schedule(turnOf('event-1'));
        await notices.schedule(day);
      });
      for (final call in phone.named('zonedSchedule')) {
        await phone.touch(whatOf(call, 'payload')! as String);
      }
      await pumpEventQueue();

      expect(touched, [turnOf('event-1').key, day.key]);
    });

    test('that comes too soon waits for somebody to hear it', () async {
      final phone = NotifyingPhone(.android);
      final notices = open();
      await notices.open();

      await phone.touch('eventDay:event-1');
      await pumpEventQueue();

      await expectLater(notices.touched, emits(day.key));
    });

    test('may be what opened the app', () async {
      NotifyingPhone(
        .android,
        answers: {
          'getNotificationAppLaunchDetails': {
            'notificationLaunchedApp': true,
            'notificationResponse': NotifyingPhone.responseTo(
              'eventDay:event-1',
            ),
          },
        },
      );
      final notices = open();

      await notices.open();

      expect(notices.opening, day.key);
    });

    test('of another version of the app leads nowhere', () async {
      for (final payload in ['', 'turn', 'party:event-1', 'turn:event-1:2']) {
        final phone = NotifyingPhone(
          .android,
          answers: {
            'getNotificationAppLaunchDetails': {
              'notificationLaunchedApp': true,
              'notificationResponse': NotifyingPhone.responseTo(payload),
            },
          },
        );
        final notices = open();
        await notices.open();
        notices.touched.listen((key) => fail('$payload led to $key'));

        await phone.touch(payload);
        await pumpEventQueue();

        expect(notices.opening, isNull, reason: payload);
      }
    });
  });
}
