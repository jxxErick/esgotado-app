import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/services/link_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// What is asked of the system itself. On Android, PhoneCalls.kt answers.
class const PhoneService({final Launch _launch = launchUrl}) {
  static const _android = MethodChannel('br.dev.erick.soldout/phone');
  static final _log = Logger('PhoneService');

  /// Of an iPhone, from the start of one to the start of the next. Each one
  /// takes 400 ms.
  static const _pace = Duration(milliseconds: 600);

  /// The page of this app in the settings, where the person says what it may
  /// use.
  Future<void> openSettings() => _try(
    () => switch (defaultTargetPlatform) {
      .iOS => _launch(Uri.parse('app-settings:')),
      _ => _android.invokeMethod<void>('openSettings'),
    },
  );

  /// Strong enough for a hand that holds it while the eyes are elsewhere.
  Future<void> vibrate({required int times}) => _try(
    () => switch (defaultTargetPlatform) {
      .iOS => _vibrateIphone(times),
      _ => _android.invokeMethod<void>('vibrate', times),
    },
  );

  static Future<void> _vibrateIphone(int times) async {
    for (var time = 1; time <= times; time++) {
      await HapticFeedback.vibrate();
      if (time < times) await Future<void>.delayed(_pace);
    }
  }

  /// What the app has to say is on the screen too.
  static Future<void> _try(Future<void> Function() ask) async {
    try {
      await ask();
    } on Exception catch (error) {
      _log.warning('The phone did not do it: ${error.runtimeType}');
    }
  }
}
