import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// What the phone copies to a cloud, or to the next phone, has no use there
/// without the key that stays in this one (ADR 0008).
void main() {
  const resources = 'android/app/src/main';

  test('Android copies nothing of the app', () {
    final manifest = File('$resources/AndroidManifest.xml').readAsStringSync();

    expect(manifest, contains('android:allowBackup="false"'));
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
  });

  for (final copy in ['cloud-backup', 'device-transfer']) {
    test('not even in a $copy', () {
      final rules = File('$resources/res/xml/data_extraction_rules.xml')
          .readAsStringSync();
      final [_, section, _] = rules.split(RegExp('</?$copy>'));

      expect(
        RegExp(r'<exclude domain="(\w+)" path="\."/>')
            .allMatches(section)
            .map((it) => it.group(1)),
        unorderedEquals([
          for (final place in ['root', 'file', 'database', 'sharedpref']) ...[
            place,
            // What an app keeps for before the phone is unlocked.
            'device_$place',
          ],
          'external',
        ]),
      );
      expect(section, isNot(contains('<include')));
    });
  }
}
