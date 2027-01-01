import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/services/phone_service.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../fakes/fake_time.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('br.dev.erick.soldout/phone');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// What reached the phone, in order.
  late List<String> asked;

  /// How it is when the phone cannot do it.
  Exception? refusal;

  Future<void> hear(MethodCall call) async {
    asked.add([call.method, ?call.arguments].join(' '));
    if (refusal case final refusal?) throw refusal;
  }

  PhoneService serviceOn(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    return PhoneService(
      launch: (address, {mode = LaunchMode.platformDefault}) async {
        asked.add('open $address');
        return true;
      },
    );
  }

  setUp(() {
    asked = [];
    refusal = null;
    messenger
      ..setMockMethodCallHandler(channel, hear)
      ..setMockMethodCallHandler(SystemChannels.platform, hear);
  });
  tearDown(() {
    messenger
      ..setMockMethodCallHandler(channel, null)
      ..setMockMethodCallHandler(SystemChannels.platform, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('opens the settings of this app', () async {
    await serviceOn(.android).openSettings();
    await serviceOn(.iOS).openSettings();

    expect(asked, ['openSettings', 'open app-settings:']);
  });

  test('Android counts the shakes by itself', () async {
    await serviceOn(.android).vibrate(times: 2);

    expect(asked, ['vibrate 2']);
  });

  test(
    'an iPhone is asked for each, with a pause to tell them apart',
    () async {
      final time = FakeTime();
      final phone = serviceOn(.iOS);

      time.run(() => phone.vibrate(times: 2)).ignore();
      await time.pass(const Duration(milliseconds: 500));
      expect(asked, ['HapticFeedback.vibrate']);

      await time.pass(const Duration(milliseconds: 250));
      expect(asked, ['HapticFeedback.vibrate', 'HapticFeedback.vibrate']);

      await time.pass(const Duration(seconds: 5));
      expect(asked, hasLength(2));
    },
  );

  test('a phone that cannot shake stops nothing', () async {
    final said = <String>[];
    addTearDown(
      Logger.root.onRecord.listen((it) => said.add(it.message)).cancel,
    );
    refusal = PlatformException(code: 'nope');

    await serviceOn(.android).vibrate(times: 1);

    expect(said, ['The phone did not do it: PlatformException']);
  });
}
