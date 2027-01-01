import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Nothing says that one of these is missing, until somebody works at a gate
/// with it. An iPhone closes the app that does not say what the camera is for.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();

  test('Android may be asked for the camera, and to shake', () {
    expect(manifest, contains('"android.permission.CAMERA"'));
    expect(manifest, contains('"android.permission.VIBRATE"'));
  });

  test('and a phone without one still has the app in the store', () {
    for (final feature in ['camera', 'camera.autofocus']) {
      expect(
        manifest,
        contains('"android.hardware.$feature" android:required="false"'),
      );
    }
  });

  test('the iPhone says what it is for', () {
    expect(
      File('ios/Runner/Info.plist').readAsStringSync(),
      matches(
        RegExp(
          r'<key>NSCameraUsageDescription</key>\s*'
          '<string>É com a câmera que a portaria lê .*</string>',
        ),
      ),
    );
  });
}
