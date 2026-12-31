import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/services/notice_service.dart';

/// Half of a notice is written in files that no compiler compares. When one of
/// them is wrong nothing fails: the phone just stays silent.
void main() {
  const main = 'android/app/src/main';

  group('Android', () {
    final manifest = File('$main/AndroidManifest.xml').readAsStringSync();

    test('may be asked for the exact hour, and is not taken for granted', () {
      expect(manifest, contains('"android.permission.SCHEDULE_EXACT_ALARM"'));
      // This one is for clocks and calendars, and no store takes it from us.
      expect(manifest, isNot(contains('USE_EXACT_ALARM')));
    });

    test('rings with the app closed, and after the phone was off', () {
      const package = 'com.dexterous.flutterlocalnotifications';
      for (final name in [
        'ScheduledNotificationReceiver',
        'ScheduledNotificationBootReceiver',
      ]) {
        expect(
          manifest,
          matches(
            RegExp(
              '<receiver\\s+android:name="$package.$name"'
              r'\s+android:exported="false"',
            ),
          ),
        );
      }
      expect(manifest, contains('"android.permission.RECEIVE_BOOT_COMPLETED"'));
      expect(manifest, contains('"android.intent.action.BOOT_COMPLETED"'));
      // An update of the app drops the alarms too.
      expect(manifest, contains('"android.intent.action.MY_PACKAGE_REPLACED"'));
    });

    test('still has the icon in the release', () {
      const icon = NoticeService.icon;

      expect(File('$main/res/drawable/$icon.xml').existsSync(), isTrue);
      expect(
        File('$main/res/raw/keep.xml').readAsStringSync(),
        contains('tools:keep="@drawable/$icon"'),
      );
    });
  });

  test('an iPhone gives the touch to the app', () {
    expect(
      File('ios/Runner/AppDelegate.swift').readAsStringSync(),
      contains('UNUserNotificationCenter.current().delegate = self'),
    );
  });
}
