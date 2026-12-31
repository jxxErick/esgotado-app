import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// The other end of the package of the notices. It keeps what it is asked, and
/// says yes to it, unless the test wants another answer.
class NotifyingPhone(
  TargetPlatform platform, {
  Map<String, Object?> answers = const {},
}) {
  this {
    platform == .iOS
        ? IOSFlutterLocalNotificationsPlugin.registerWith()
        : AndroidFlutterLocalNotificationsPlugin.registerWith();
    _messenger.setMockMethodCallHandler(_channel, (call) async {
      heard.add(call);
      return switch (this.answers[call.method]) {
        final Exception refusal => throw refusal,
        final answer => answer,
      };
    });
    addTearDown(() => _messenger.setMockMethodCallHandler(_channel, null));
  }

  static const _channel = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );

  final heard = <MethodCall>[];

  /// By the name of the question. An exception is thrown.
  final Map<String, Object?> answers = {
    'initialize': true,
    'areNotificationsEnabled': true,
    'canScheduleExactNotifications': true,
    'requestNotificationsPermission': true,
    'requestExactAlarmsPermission': true,
    'requestPermissions': true,
    'openAppNotificationSettings': true,
    ...answers,
  };

  TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  List<MethodCall> named(String method) => [
    for (final call in heard)
      if (call.method == method) call,
  ];

  /// Somebody touches a notice, with the app open.
  Future<void> touch(String payload) async {
    const codec = StandardMethodCodec();
    await _messenger.handlePlatformMessage(
      _channel.name,
      codec.encodeMethodCall(
        MethodCall('didReceiveNotificationResponse', responseTo(payload)),
      ),
      null,
    );
  }

  static Map<String, Object?> responseTo(String payload) => {
    'notificationId': 1,
    'notificationResponseType': 0,
    'payload': payload,
  };
}
