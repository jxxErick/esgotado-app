import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/services/screen_reader_service.dart';

void main() {
  const channel = EventChannel('br.dev.erick.soldout/screen_reader');
  final phone =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  var questions = 0;

  setUp(() {
    questions = 0;
    phone.setMockStreamHandler(
      channel,
      MockStreamHandler.inline(
        onListen: (_, events) {
          questions++;
          events
            ..success(false)
            ..success(true);
        },
      ),
    );
  });
  tearDown(() {
    phone.setMockStreamHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('on Android it is what the phone says, as it changes', () async {
    debugDefaultTargetPlatformOverride = .android;

    await expectLater(
      const ScreenReaderService().watch(),
      emitsInOrder([false, true]),
    );
  });

  test('on an iPhone it has nothing to add to what Flutter says', () async {
    debugDefaultTargetPlatformOverride = .iOS;

    await expectLater(const ScreenReaderService().watch(), emitsDone);

    expect(questions, 0);
  });
}
