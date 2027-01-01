import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/services/screen_service.dart';

void main() {
  late List<String> asked;
  late bool isBrightnessOfOthers;

  setUp(() {
    asked = [];
    isBrightnessOfOthers = false;
  });

  ScreenService service() => ScreenService(
    brightness: ({required enable}) async {
      asked.add(enable ? 'bright' : 'as it was');
      if (isBrightnessOfOthers) throw PlatformException(code: '-1');
    },
    wakelock: ({required enable}) async =>
        asked.add(enable ? 'awake' : 'may sleep'),
  );

  test('lights the screen and keeps it on, and gives both back', () async {
    final screen = service();

    await screen.light();
    expect(asked, ['bright', 'awake']);

    await screen.dim();
    expect(asked, ['bright', 'awake', 'as it was', 'may sleep']);
  });

  test('keeps it on with the light that it has', () async {
    final screen = service();

    await screen.stayAwake();
    await screen.maySleep();

    expect(asked, ['awake', 'may sleep']);
  });

  test('whoever leaves at once leaves the screen as it was', () async {
    final screen = service();

    await Future.wait([screen.light(), screen.dim()]);

    expect(asked, ['bright', 'awake', 'as it was', 'may sleep']);
  });

  test('a phone that keeps its light still stays awake', () async {
    final said = <String>[];
    final listening = Logger.root.onRecord.listen((it) => said.add(it.message));
    addTearDown(listening.cancel);
    isBrightnessOfOthers = true;

    await service().light();

    expect(asked, ['bright', 'awake']);
    expect(said, ['The screen stays as it was: PlatformException']);
  });
}
