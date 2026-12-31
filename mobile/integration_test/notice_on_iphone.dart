import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/config/notices.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/main_demo.dart' as demo;

import 'support/on_the_phone.dart';
import 'support/photographer.dart';

/// The two things of the iPhone that no other test sees: it rings at the hour,
/// and it asks the person first.
///
/// Not on Android. There scripts/photograph-mobile.mjs touches the windows of
/// the system from outside, and goes all the way.
void noticeOnIphone() {
  testWidgets(
    'the iPhone takes a notice, and shows it at the hour',
    skip: !Platform.isIOS,
    (tester) async {
      final iPhone = FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      // Nobody is there to say yes. A quiet one needs no yes: it goes to the
      // list of notices, and does not ring.
      await iPhone?.requestPermissions(alert: true, provisional: true);
      final notices = await openNotices(ServerClock());
      await notices.cancelAll();
      final turnAt = DateTime.now().toUtc().add(const Duration(seconds: 2));
      final notice = TurnNotice(
        eventId: 'event-1',
        eventTitle: 'Noite do Rock',
        turnAt: turnAt,
        passUntil: turnAt.add(const Duration(minutes: 15)),
      );

      await notices.schedule(notice);

      Future<List<String?>> shown() async => [
        for (final it
            in await iPhone?.getActiveNotifications() ??
                const <ActiveNotification>[])
          it.title,
      ];
      expect(await iPhone?.pendingNotificationRequests(), hasLength(1));
      expect(await shown(), isEmpty);
      await waitUntil('the notice', () async => (await shown()).isNotEmpty);
      expect(DateTime.now().toUtc().isBefore(notice.ringsAt), isFalse);
      expect(await shown(), ['Chegou a sua vez: Noite do Rock']);
      // The iPhone takes it away when it can, and does not tell.
      await notices.cancel(notice.key);
      await waitUntil('a clean list', () async => (await shown()).isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  // The last of all: nothing here can touch the window, and it stays there.
  testWidgets(
    'the iPhone asks the person before the first notice',
    skip: !Platform.isIOS,
    (tester) async {
      await cleanPhone();
      await demo.main();
      await touch(tester, named('Noite do Rock'));
      await touch(tester, find.text('Entrar na fila'));
      await touch(tester, find.text('Avise quando for a minha vez'));
      await waitFor(find.text('Ligando o aviso…'));
      await photoOfScreen('aviso-permissao');
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
