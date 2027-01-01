import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:soldout/ui/features/gate/views/phone_camera.dart';
import 'package:soldout/ui/features/gate/views/qr_camera.dart';

import '../../../../fakes/fake_scanner.dart';
import '../../../for_everyone.dart';

void main() {
  late FakeScanner phone;
  late PhoneCamera camera;

  setUp(() {
    final before = MobileScannerPlatform.instance;
    MobileScannerPlatform.instance = phone = FakeScanner();
    camera = PhoneCamera();
    addTearDown(() {
      camera.dispose();
      MobileScannerPlatform.instance = before;
    });
  });

  /// On the screen, and on.
  Future<void> open(WidgetTester tester) async {
    await pumpScreen(tester, camera.picture);
    await camera.turnOn();
    await tester.pumpAndSettle();
  }

  Barcode qrAt(Offset middle, String code) => Barcode(
    rawValue: code,
    format: .qrCode,
    corners: [
      for (final (x, y) in const [(-9, -9), (9, -9), (9, 9), (-9, 9)])
        middle.translate(x.toDouble(), y.toDouble()),
    ],
  );

  testWidgets('is the one at the back, and only looks for QRs', (tester) async {
    await open(tester);

    expect(phone.options?.cameraDirection, CameraFacing.back);
    expect(phone.options?.formats, [BarcodeFormat.qrCode]);
    expect(camera.state.value, (problem: null, isLit: false));
  });

  testWidgets('tells each time what it sees', (tester) async {
    await open(tester);
    final codes = <String>[];
    addTearDown(camera.codes.listen(codes.add).cancel);

    phone
      ..see([qrAt(const Offset(500, 900), 'QR-1')])
      ..see([qrAt(const Offset(500, 900), 'QR-1')])
      // Not all that looks like a QR can be read.
      ..see([const Barcode(format: .qrCode)])
      ..see([const Barcode(format: .qrCode, rawValue: '')])
      // Where it is, the phone may not know.
      ..see([const Barcode(format: .qrCode, rawValue: 'QR-2')]);
    await tester.pump();

    expect(codes, ['QR-1', 'QR-1', 'QR-2']);
  });

  testWidgets('of two it is the one in the middle', (tester) async {
    await open(tester);

    unawaited(expectLater(camera.codes, emits('QR-2')));
    phone.see([
      qrAt(const Offset(200, 300), 'QR-1'),
      qrAt(const Offset(560, 940), 'QR-2'),
      qrAt(const Offset(540, 1500), 'QR-3'),
    ]);
  });

  testWidgets('and the same when the phone is lying down', (tester) async {
    phone.orientation = .landscapeLeft;
    await open(tester);

    unawaited(expectLater(camera.codes, emits('QR-2')));
    phone.see([
      // The middle of a phone that stands.
      qrAt(const Offset(540, 960), 'QR-1'),
      qrAt(const Offset(1000, 560), 'QR-2'),
    ]);
  });

  testWidgets('only reads what it shows', (tester) async {
    await pumpScreen(
      tester,
      Align(
        alignment: .topLeft,
        child: SizedBox.fromSize(
          size: const Size(360, 320),
          child: camera.picture,
        ),
      ),
    );
    await camera.turnOn();
    await tester.pumpAndSettle();

    // All of the width. Of the height, 320 of the 640 that it takes.
    expect(phone.window, const Rect.fromLTRB(0, .25, 1, .75));
  });

  testWidgets('a picture that is lost does not stop it', (tester) async {
    await open(tester);

    unawaited(expectLater(camera.codes, emits('QR-1')));
    phone
      ..stumble()
      ..see([qrAt(const Offset(540, 960), 'QR-1')]);
  });

  group('when it does not open', () {
    for (final (code, problem) in <(MobileScannerErrorCode, CameraProblem)>[
      (.permissionDenied, .denied),
      (.unsupported, .missing),
      (.genericError, .broken),
    ]) {
      testWidgets('says that it is ${problem.name}', (tester) async {
        phone.refusal = code;
        await open(tester);

        expect(camera.state.value, (problem: problem, isLit: null));
      });
    }

    testWidgets('opens as soon as the person allows it', (tester) async {
      phone.refusal = .permissionDenied;
      await open(tester);
      final states = <CameraState>[];
      camera.state.addListener(() => states.add(camera.state.value));

      phone.refusal = null;
      await camera.turnOn();

      // It did not say that all was well before it was.
      expect(states, [(problem: null, isLit: false)]);
    });
  });

  testWidgets('the person is asked for it once', (tester) async {
    final question = Completer<void>();
    phone.question = question.future;
    await pumpScreen(tester, camera.picture);

    final first = camera.turnOn();
    await tester.pump();
    await camera.turnOn();
    question.complete();
    await first;

    expect(phone.asked, ['start']);
  });

  testWidgets('whoever left before it opened does not leave it on', (
    tester,
  ) async {
    final question = Completer<void>();
    phone.question = question.future;
    await pumpScreen(tester, camera.picture);

    final first = camera.turnOn();
    await tester.pump();
    await camera.turnOff();
    question.complete();
    await first;

    expect(phone.asked, ['start', 'stop']);
  });

  testWidgets('rests, and goes on', (tester) async {
    await open(tester);

    await camera.turnOff();
    await camera.turnOn();

    expect(phone.asked, ['start', 'stop', 'start']);
  });

  testWidgets('turns its light on and off', (tester) async {
    await open(tester);

    await camera.switchLight();
    expect(camera.state.value.isLit, isTrue);

    await camera.switchLight();
    expect(camera.state.value.isLit, isFalse);
  });

  testWidgets('a phone with no light has nothing to turn on', (tester) async {
    phone.light = .unavailable;
    await open(tester);
    expect(camera.state.value.isLit, isNull);

    await camera.switchLight();

    expect(camera.state.value.isLit, isNull);
  });
}
