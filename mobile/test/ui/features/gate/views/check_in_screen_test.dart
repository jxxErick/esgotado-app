import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/domain/models/gate_post.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/widgets/qr_drawing.dart';
import 'package:soldout/ui/features/gate/view_models/check_in_view_model.dart';
import 'package:soldout/ui/features/gate/views/answer_area.dart';
import 'package:soldout/ui/features/gate/views/check_in_screen.dart';
import 'package:soldout/ui/features/gate/views/qr_camera.dart';
import 'package:soldout/ui/features/gate/views/viewfinder.dart';

import '../../../../fakes/fake_check_in_repository.dart';
import '../../../../fakes/fake_qr_camera.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/some_check_ins.dart';
import '../../../../fakes/some_readings.dart';
import '../../../for_everyone.dart';
import '../../../on_both_phones.dart';

Future<void> main() async {
  late FakeCheckInRepository checkIns;
  late FakeQrCamera camera;

  /// What the page asked of the phone, in the order that it did.
  late List<String> asked;

  setUp(() {
    checkIns = FakeCheckInRepository();
    camera = FakeQrCamera();
    asked = [];
  });

  Widget screenOf({String gate = 'Portão B'}) {
    final viewModel = CheckInViewModel(
      post: GatePost(event: aCheckInEvent(), gate: gate),
      checkIns: checkIns,
      sessions: FakeSessionRepository(whoIsIn: FakeSessionRepository.paula),
      clock: ServerClock()
        ..learn(DateTime(2027, 1, 16, 20, 15, 32), trip: Duration.zero),
    );
    addTearDown(viewModel.dispose);
    return CheckInScreen(
      viewModel: viewModel,
      camera: camera,
      onClose: () => asked.add('close'),
      onOpenSettings: () => asked.add('settings'),
      onVibrate: (times) => asked.add('vibrate $times'),
      onStayAwake: () => asked.add('stay awake'),
      onMaySleep: () => asked.add('may sleep'),
    );
  }

  /// With a ticket already read, that is worth what the [reading] says.
  Widget after(String reading) {
    if (someReadings[reading]?.answer case final answer?) {
      checkIns.answers['QR-1'] = [Ok(answer)];
    }
    // In an image there are many, each with its own.
    final FakeQrCamera(:see) = camera;
    WidgetsBinding.instance.addPostFrameCallback((_) => see('QR-1'));
    return screenOf();
  }

  group('for everyone:', () {
    testForEveryone('before the first one', screenOf);
    testForEveryone('a name of a gate that is too long', () {
      camera = FakeQrCamera(isLit: true);
      return screenOf(gate: 'Portão dos Fundos, ao Lado do Estacionam');
    });
    testForEveryone('the wait', isMoving: true, () {
      checkIns.delay = Completer<void>().future;
      return after('valid');
    });
    testForEveryone('after one', () => after('in doubt'));
    for (final problem in CameraProblem.values) {
      testForEveryone('the camera is ${problem.name}', () {
        camera = FakeQrCamera(problem: problem, isLit: null);
        return screenOf();
      });
    }
  });

  /// Somebody holds up a phone.
  Widget reading(String name) {
    camera = FakeQrCamera()
      ..seen = Center(
        child: Transform.rotate(
          angle: -.08,
          child: const ColoredBox(
            color: Color(0xffdcdcda),
            child: SizedBox.square(
              dimension: 150,
              child: QrDrawing(data: 'https://esgotado.test', label: 'QR'),
            ),
          ),
        ),
      );
    checkIns = FakeCheckInRepository();
    return after(name);
  }

  await goldenTest(
    'the gate at work',
    fileName: 'check_in_screen',
    builder: () {
      Widget without(CameraProblem problem) {
        camera = FakeQrCamera(problem: problem, isLit: null);
        return screenOf();
      }

      asked = [];
      return onBothPhones(width: 360, height: 760, {
        'valid': reading('valid, a half'),
        'already used': reading('already used'),
        'denied': without(.denied),
        'missing': without(.missing),
        'broken': without(.broken),
      });
    },
  );

  await goldenTest(
    'the gate at work, lying down',
    fileName: 'check_in_screen_wide',
    builder: () {
      asked = [];
      return onBothPhones(width: 760, height: 360, {
        'already used': reading('already used'),
        'in doubt': reading('in doubt'),
      });
    },
  );

  testWidgets('each ticket in front of the camera gets its answer', (
    tester,
  ) async {
    checkIns.answers['QR-2'] = [Ok(someReadings['already used']!.answer)];
    await pumpScreen(tester, screenOf());

    camera.see('QR-1');
    await tester.pumpAndSettle();
    expect(find.text('VÁLIDO'), findsOneWidget);

    camera.see('QR-2');
    await tester.pumpAndSettle();
    expect(find.text('JÁ USADO'), findsOneWidget);
    expect(find.text('VÁLIDO'), findsNothing);
  });

  testWidgets('the hand feels a good one once, and any other twice', (
    tester,
  ) async {
    await pumpScreen(tester, screenOf());
    asked.clear();

    for (final (place, (:answer, at: _)) in someReadings.values.indexed) {
      checkIns.answers['QR-$place'] = [Ok(answer)];
      camera.see('QR-$place');
      await tester.pumpAndSettle();

      expect(asked, [
        if (answer is ValidCheckIn) 'vibrate 1' else 'vibrate 2',
      ], reason: '$answer');
      asked.clear();
    }
  });

  testWidgets('the same answer is felt only once', (tester) async {
    await pumpScreen(tester, screenOf());
    camera.see('QR-1');
    await tester.pumpAndSettle();
    asked.clear();

    camera.see('QR-1');
    await tester.pumpAndSettle();

    expect(asked, isEmpty);
  });

  testWidgets('the screen stays on for as long as it is open', (tester) async {
    await pumpScreen(tester, screenOf());
    expect(asked, ['stay awake']);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(asked, ['stay awake', 'may sleep']);
  });

  testWidgets('the camera rests while nobody is looking', (tester) async {
    await pumpScreen(tester, screenOf());
    expect(camera.turned, ['on']);

    const <AppLifecycleState>[
      .inactive,
      .hidden,
      .paused,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    expect(camera.turned, ['on', 'off']);

    const <AppLifecycleState>[
      .hidden,
      .inactive,
      .resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    expect(camera.turned, ['on', 'off', 'on']);
  });

  testWidgets('what it sees on the way out is not read', (tester) async {
    await pumpScreen(tester, const SizedBox.shrink());
    final pages = tester.state<NavigatorState>(find.byType(Navigator))
      ..push(MaterialPageRoute<void>(builder: (_) => screenOf()));
    await tester.pumpAndSettle();

    pages.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(CheckInScreen), findsOneWidget);
    camera.see('QR-1');

    await tester.pumpAndSettle();
    expect(checkIns.asked, isEmpty);
  });

  testWidgets('the light says if it is on', (tester) async {
    await pumpScreen(tester, screenOf());
    final light = find.byTooltip('Lanterna');
    expect(
      tester.getSemantics(light),
      isSemantics(
        tooltip: 'Lanterna',
        isButton: true,
        hasToggledState: true,
        isToggled: false,
      ),
    );

    await tester.tap(light);
    await tester.pumpAndSettle();

    expect(tester.getSemantics(light), isSemantics(isToggled: true));
  });

  testWidgets('and is not there when the phone has none', (tester) async {
    camera = FakeQrCamera(isLit: null);
    await pumpScreen(tester, screenOf());

    expect(find.byTooltip('Lanterna'), findsNothing);
  });

  testWidgets('the icons of the system stand out, above and below', (
    tester,
  ) async {
    (Brightness?, Brightness?) icons() {
      final bars = SystemChrome.latestStyle;
      return (
        bars?.statusBarIconBrightness,
        bars?.systemNavigationBarIconBrightness,
      );
    }

    await pumpScreen(tester, screenOf());
    expect(icons(), (Brightness.light, Brightness.light));

    // Under the black bar there is paper now.
    camera.state.value = (problem: .denied, isLit: null);
    await tester.pumpAndSettle();
    expect(icons(), (Brightness.light, Brightness.dark));
  });

  testWidgets('without the camera, leads to where it is allowed', (
    tester,
  ) async {
    camera = FakeQrCamera(problem: .denied, isLit: null);
    await pumpScreen(tester, screenOf());
    asked.clear();

    await tester.tap(find.text('Abrir os ajustes'));

    expect(asked, ['settings']);
    expect(
      find.semantics.byLabel(RegExp('Aponte a câmera')),
      findsNothing,
      reason: 'there is none to point',
    );
  });

  testWidgets('a camera that did not open may be tried again', (tester) async {
    camera = FakeQrCamera(problem: .broken, isLit: null);
    await pumpScreen(tester, screenOf());

    await tester.tap(find.text('Tentar de novo'));

    expect(camera.turned, ['on', 'on']);
  });

  testWidgets('turning the phone keeps the picture that it has', (
    tester,
  ) async {
    camera.seen = const _Picture();
    await pumpScreen(tester, screenOf());
    final picture = tester.state(find.byType(_Picture));
    expect(
      tester.getTopLeft(find.byType(AnswerArea)).dy,
      tester.getBottomLeft(find.byType(Viewfinder)).dy,
    );

    tester.view.physicalSize = const Size(640, 360);
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.byType(AnswerArea)).dx,
      tester.getTopRight(find.byType(Viewfinder)).dx,
    );
    expect(tester.state(find.byType(_Picture)), same(picture));

    camera.state.value = (problem: .broken, isLit: null);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(_Picture)), same(picture));
  });

  testWidgets('closes', (tester) async {
    await pumpScreen(tester, screenOf());

    await tester.tap(find.byTooltip('Fechar'));

    expect(asked, contains('close'));
  });
}

/// Opening the camera again takes a while, and it goes dark.
class const _Picture() extends StatefulWidget {
  @override
  State<_Picture> createState() => _PictureState();
}

class _PictureState extends State<_Picture> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
