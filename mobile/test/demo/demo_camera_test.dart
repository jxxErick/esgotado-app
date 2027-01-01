import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/demo/demo_camera.dart';
import 'package:soldout/demo/demo_sample.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';

import '../ui/for_everyone.dart';
import '../ui/on_both_phones.dart';

Future<void> main() async {
  late DemoCamera camera;

  setUp(() {
    camera = DemoCamera();
    addTearDown(camera.dispose);
  });

  Widget screenOf(DemoCamera camera) => Scaffold(body: camera.picture);

  testForEveryone('the tickets to show', () => screenOf(camera));

  await goldenTest(
    'the tickets to show',
    fileName: 'demo_camera',
    builder: () => onBothPhones(width: 360, height: 280, {
      'in the place of the camera': screenOf(DemoCamera()),
    }),
  );

  testWidgets('has one of each, and holds up the one that is touched', (
    tester,
  ) async {
    final seen = <String>[];
    addTearDown(camera.codes.listen(seen.add).cancel);
    await pumpScreen(tester, screenOf(camera));
    expect(find.byType(ActionButton), findsNWidgets(DemoSample.values.length));

    await tester.tap(find.text('Meia'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 400));

    expect(seen.length, greaterThan(1), reason: 'as a camera does');
    expect(seen.toSet(), {DemoSample.half.code});
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a ticket is back when it can be read again', (tester) async {
    await pumpScreen(tester, screenOf(camera));
    VoidCallback? touchOn(String label) => tester
        .widget<ActionButton>(find.widgetWithText(ActionButton, label))
        .onPressed;

    await tester.tap(find.text('Inteira'));
    await tester.pump();
    expect(touchOn('Inteira'), isNull);
    expect(touchOn('Meia'), isNotNull);

    await tester.pump(const Duration(seconds: 3));
    expect(touchOn('Inteira'), isNull);

    await tester.pump(const Duration(seconds: 1));
    expect(touchOn('Inteira'), isNotNull);
  });

  testWidgets('leaves nothing behind', (tester) async {
    await pumpScreen(tester, screenOf(camera));

    await tester.tap(find.text('Falso'));
    await tester.pumpWidget(const SizedBox.shrink());

    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });
}
