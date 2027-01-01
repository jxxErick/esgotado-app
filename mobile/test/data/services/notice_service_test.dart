import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/services/notice_service.dart';

import '../../fakes/notifying_phone.dart';

void main() {
  const urgent = (
    id: 'turn',
    name: 'A sua vez',
    detail: 'Toca na hora',
    button: 'Escolher',
    isUrgent: true,
  );
  const calm = (
    id: 'day',
    name: 'O dia',
    detail: 'Toca antes',
    button: 'Abrir',
    isUrgent: false,
  );
  final refusal = PlatformException(code: 'nope');
  late NoticeService service;

  setUp(() => service = NoticeService(color: const Color(0xFFDE3A17)));
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  NotifyingPhone phoneOf(
    TargetPlatform platform, {
    Map<String, Object?> answers = const {},
  }) {
    debugDefaultTargetPlatformOverride = platform;
    return NotifyingPhone(platform, answers: answers);
  }

  Future<String?> open({ValueChanged<String>? onTouched}) =>
      service.open(channels: [urgent, calm], onTouched: onTouched ?? (_) {});

  Future<void> schedule({
    bool isOnTime = true,
    Duration over = Duration.zero,
  }) => service.schedule(
    7,
    at: DateTime.utc(2027, 1, 10, 13, 20, 3).add(over),
    title: 'Chegou a sua vez',
    body: 'Você tem até as 10:35.',
    payload: 'turn:event-1',
    channel: urgent,
    isOnTime: isOnTime,
  );

  /// What was scheduled, without the details that only the package knows.
  Object? modeOf(MethodCall call) => switch (call.arguments) {
    {'platformSpecifics': {'scheduleMode': final mode}} => mode,
    _ => null,
  };

  group('on both systems', () {
    for (final platform in const <TargetPlatform>[.android, .iOS]) {
      test('${platform.name} opens with no question to the person', () async {
        final phone = phoneOf(platform);

        expect(await open(), isNull);

        expect(
          phone.heard.map((call) => call.method),
          isNot(anyElement(startsWith('request'))),
        );
        // The iPhone asks by itself while it opens, unless told not to.
        final settings = phone.named('initialize').single.arguments as Map;
        expect([
          for (final MapEntry(:key, :value) in settings.entries)
            if ('$key'.startsWith('request')) value,
        ], everyElement(isFalse));
      });

      test('${platform.name} tells what opened the app', () async {
        phoneOf(
          platform,
          answers: {
            'getNotificationAppLaunchDetails': {
              'notificationLaunchedApp': true,
              'notificationResponse': NotifyingPhone.responseTo('turn:event-1'),
            },
          },
        );

        expect(await open(), 'turn:event-1');
      });

      test('${platform.name} tells what is touched while it is open', () async {
        final touched = <String>[];
        final phone = phoneOf(platform);
        await open(onTouched: touched.add);

        await phone.touch('day:event-2');

        expect(touched, ['day:event-2']);
      });

      test('${platform.name} keeps the hour, whatever the zone', () async {
        final phone = phoneOf(platform);

        await schedule();

        expect(
          phone.named('zonedSchedule').single.arguments,
          allOf(
            containsPair('id', 7),
            containsPair('title', 'Chegou a sua vez'),
            containsPair('body', 'Você tem até as 10:35.'),
            containsPair('payload', 'turn:event-1'),
            containsPair('scheduledDateTime', '2027-01-10T13:20:03'),
            containsPair('timeZoneName', endsWith('UTC')),
          ),
        );
      });

      test('${platform.name} does not ring before the hour', () async {
        final phone = phoneOf(platform);

        await schedule(over: const Duration(microseconds: 1));
        await schedule(over: const Duration(milliseconds: 999));

        expect(
          phone.named('zonedSchedule').map((it) => it.arguments),
          everyElement(
            containsPair('scheduledDateTime', '2027-01-10T13:20:04'),
          ),
        );
      });

      test('${platform.name} takes one back, or all of them', () async {
        final phone = phoneOf(platform);

        await service.cancel(7);
        await service.cancelAll();

        expect(phone.heard.map((call) => call.method), ['cancel', 'cancelAll']);
        expect('${phone.heard.first.arguments}', contains('7'));
      });

      test('${platform.name} may refuse it all, and the app goes on', () async {
        phoneOf(
          platform,
          answers: {
            for (final question in [
              'initialize',
              'areNotificationsEnabled',
              'canScheduleExactNotifications',
              'checkPermissions',
              'requestNotificationsPermission',
              'requestExactAlarmsPermission',
              'requestPermissions',
              'openAppNotificationSettings',
              'zonedSchedule',
              'cancel',
              'cancelAll',
            ])
              question: refusal,
          },
        );

        expect(await open(), isNull);
        expect(await service.isAllowed(urgent), isFalse);
        await service.askToNotify();
        await service.askToBeOnTime();
        await service.openSettings();
        await schedule();
        await service.cancel(7);
        await service.cancelAll();
      });
    }
  });

  group('on Android', () {
    test(
      'each kind has a channel, and the urgent one shows over all',
      () async {
        final phone = phoneOf(.android);

        await open();

        expect(
          phone.named('createNotificationChannel').map((it) => it.arguments),
          [
            allOf(
              containsPair('id', 'turn'),
              containsPair('name', 'A sua vez'),
              containsPair('description', 'Toca na hora'),
              containsPair('importance', 5),
            ),
            allOf(containsPair('id', 'day'), containsPair('importance', 3)),
          ],
        );
      },
    );

    test('the person may silence all of them, or only one', () async {
      Future<List<bool>> allowedBy(Map<String, Object?> answers) async {
        phoneOf(.android, answers: answers);
        return [await service.isAllowed(urgent), await service.isAllowed(calm)];
      }

      Map<String, Object?> channel(String id, {required int importance}) => {
        'id': id,
        'name': id,
        'importance': importance,
        'bypassDnd': false,
        'playSound': true,
        'enableVibration': true,
        'showBadge': true,
        'enableLights': false,
        'ledColor': 0,
      };
      List<Map<String, Object?>> channels({required int importance}) => [
        channel('turn', importance: importance),
        channel('day', importance: 3),
      ];

      expect(await allowedBy({'areNotificationsEnabled': false}), [
        false,
        false,
      ]);
      expect(
        await allowedBy({'getNotificationChannels': channels(importance: 0)}),
        [false, true],
      );
      expect(
        await allowedBy({'getNotificationChannels': channels(importance: 5)}),
        [true, true],
      );
      // Before Android 8 there were no channels.
      expect(await allowedBy({'getNotificationChannels': null}), [true, true]);
    });

    test('there are two permissions, and each is asked in its time', () async {
      final phone = phoneOf(
        .android,
        answers: {'canScheduleExactNotifications': false},
      );

      expect(await service.canBeOnTime(), isFalse);
      await service.askToNotify();
      await service.askToBeOnTime();

      expect(phone.heard.map((call) => call.method), [
        'canScheduleExactNotifications',
        'requestNotificationsPermission',
        'requestExactAlarmsPermission',
      ]);
    });

    test('rings at the hour, when it may', () async {
      final phone = phoneOf(.android);

      await schedule();
      await schedule(isOnTime: false);

      expect(phone.named('zonedSchedule').map(modeOf), [
        'exactAllowWhileIdle',
        'inexactAllowWhileIdle',
      ]);
    });

    test('has a button, that opens the app', () async {
      final phone = phoneOf(.android);

      await schedule();

      expect(phone.named('zonedSchedule').single.arguments, {
        ...phone.named('zonedSchedule').single.arguments as Map,
        'platformSpecifics': allOf(
          containsPair('channelId', 'turn'),
          containsPair('actions', [
            allOf(
              containsPair('title', 'Escolher'),
              containsPair('showsUserInterface', true),
            ),
          ]),
        ),
      });
    });

    test('late is better than never', () async {
      final phone = phoneOf(
        .android,
        answers: {
          'zonedSchedule': PlatformException(
            code: 'exact_alarms_not_permitted',
          ),
        },
      );

      await schedule();

      expect(phone.named('zonedSchedule').map(modeOf), [
        'exactAllowWhileIdle',
        'inexactAllowWhileIdle',
      ]);
    });
  });

  group('on an iPhone', () {
    test('there is one permission, and it is always on time', () async {
      final phone = phoneOf(.iOS);

      expect(await service.canBeOnTime(), isTrue);
      await service.askToNotify();
      await service.askToBeOnTime();

      final question = phone.heard.single;
      expect(question.method, 'requestPermissions');
      expect(
        question.arguments,
        allOf(containsPair('alert', true), containsPair('sound', true)),
      );
    });

    test('has a button, that opens the app', () async {
      final phone = phoneOf(.iOS);

      await open();
      await schedule();

      expect(
        phone.named('initialize').single.arguments,
        containsPair('notificationCategories', [
          for (final (id, button) in [('turn', 'Escolher'), ('day', 'Abrir')])
            allOf(
              containsPair('identifier', id),
              containsPair('actions', [containsPair('title', button)]),
            ),
        ]),
      );
      expect(
        phone.named('zonedSchedule').single.arguments,
        containsPair(
          'platformSpecifics',
          containsPair('categoryIdentifier', 'turn'),
        ),
      );
    });

    test('the settings say if it may notify', () async {
      for (final isEnabled in [true, false]) {
        phoneOf(
          .iOS,
          answers: {
            'checkPermissions': {
              'isEnabled': isEnabled,
              'isSoundEnabled': isEnabled,
              'isAlertEnabled': isEnabled,
              'isBadgeEnabled': isEnabled,
              'isProvisionalEnabled': false,
              'isCriticalEnabled': false,
            },
          },
        );

        expect(await service.isAllowed(urgent), isEnabled);
      }
    });
  });
}
