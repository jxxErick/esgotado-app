import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/gate_post.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/widgets/labeled_field.dart';
import 'package:soldout/ui/features/gate/view_models/gate_view_model.dart';
import 'package:soldout/ui/features/gate/views/gate_screen.dart';

import '../../../../fakes/fake_check_in_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_settings_repository.dart';
import '../../../../fakes/some_check_ins.dart';
import '../../../for_everyone.dart';
import '../../../on_both_phones.dart';

Future<void> main() async {
  // In the hour of the phone, wherever this test runs.
  final now = DateTime(2027, 1, 16, 19, 2);
  final rock = aCheckInEvent(startsAt: DateTime(2027, 1, 16, 21));
  final events = [
    rock,
    aCheckInEvent(
      id: 'event-2',
      title: 'Sarau de Domingo',
      venueName: 'Casa das Artes',
      startsAt: DateTime(2027, 1, 24, 17),
    ),
    aCheckInEvent(
      id: 'event-3',
      title: 'Encontro Nacional de Contadores de Histórias do Sertão',
      venueName: 'Centro de Convenções Governador Eduardo Campos',
      startsAt: DateTime(2027, 2, 1, 9, 30),
    ),
  ];

  late FakeCheckInRepository checkIns;
  late FakeSettingsRepository settings;
  late List<GatePost> started;

  setUp(() {
    checkIns = FakeCheckInRepository(list: Ok(events));
    settings = FakeSettingsRepository();
    started = [];
  });

  Widget screenOf() {
    final viewModel = GateViewModel(
      checkIns: checkIns,
      sessions: FakeSessionRepository(whoIsIn: FakeSessionRepository.paula),
      settings: settings,
      clock: ServerClock()..learn(now, trip: Duration.zero),
    );
    addTearDown(viewModel.dispose);
    return GateScreen(viewModel: viewModel, onStart: started.add);
  }

  Widget many(int count) {
    checkIns.list = Ok([
      for (var i = 1; i <= count; i++)
        aCheckInEvent(id: 'event-$i', title: 'Noite $i'),
    ]);
    return screenOf();
  }

  final start = find.widgetWithText(TextButton, 'Começar a ler');
  bool canStart(WidgetTester tester) =>
      tester.widget<TextButton>(start).enabled;

  group('for everyone:', () {
    testForEveryone('the first time', screenOf);
    testForEveryone('filled in', () {
      settings.lastPost = (eventId: 'event-1', gate: 'Portão B');
      return screenOf();
    });
    testForEveryone('the event of the last time is over', () {
      settings.lastPost = (eventId: 'event-0', gate: 'Portão B');
      return screenOf();
    });
    testForEveryone('many events', () => many(50));
    testForEveryone('no event', () => many(0));
    testForEveryone('the wait', isMoving: true, () {
      checkIns.delay = Completer<void>().future;
      return screenOf();
    });
    testForEveryone('no internet', () {
      checkIns.list = const Failed(OfflineFailure());
      return screenOf();
    });
  });

  await goldenTest(
    'the gate, before the first ticket',
    fileName: 'gate_screen',
    builder: () {
      Widget remembering(String eventId, String gate) {
        settings = FakeSettingsRepository(
          lastPost: (eventId: eventId, gate: gate),
        );
        checkIns = FakeCheckInRepository(list: Ok(events));
        return screenOf();
      }

      return onBothPhones(width: 360, height: 760, {
        'the first time': remembering('', ''),
        'filled in': remembering('event-1', 'Portão B'),
        'over': remembering('event-0', 'Portão B'),
      });
    },
  );

  testWidgets('says what there is, when and where', (tester) async {
    final semantics = tester.ensureSemantics();
    settings.lastPost = (eventId: 'event-2', gate: '');
    await pumpScreen(tester, screenOf());

    expect(
      tester.getSemantics(find.text('Noite do Rock')),
      isSemantics(
        label: 'Noite do Rock\nHoje, 21:00, Arena Recife',
        isInMutuallyExclusiveGroup: true,
        isChecked: false,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Sarau de Domingo')),
      isSemantics(
        label:
            'Sarau de Domingo\n'
            'Domingo, 24 de janeiro, às 17:00, Casa das Artes',
        isChecked: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('tells what is missing, and then starts', (tester) async {
    await pumpScreen(tester, screenOf());
    expect(canStart(tester), isFalse);
    expect(find.text('Escolha o evento para começar.'), findsOneWidget);

    await tester.tap(find.text('Noite do Rock'));
    await tester.pumpAndSettle();
    expect(canStart(tester), isFalse);
    expect(find.text('Dê um nome ao portão para começar.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Portão B');
    await tester.pumpAndSettle();
    await tester.tap(start);

    expect(started, [GatePost(event: rock, gate: 'Portão B')]);
    expect(settings.lastPost, (eventId: 'event-1', gate: 'Portão B'));
  });

  testWidgets('from the second time on, takes one touch', (tester) async {
    settings.lastPost = (eventId: 'event-1', gate: 'Portão B');
    await pumpScreen(tester, screenOf());

    await tester.tap(start);

    expect(started, [GatePost(event: rock, gate: 'Portão B')]);
  });

  testWidgets('the name is never longer than the server takes', (tester) async {
    settings.lastPost = (eventId: 'event-1', gate: 'Portão');
    await pumpScreen(tester, screenOf());

    await tester.enterText(find.byType(TextField), 'P' * 41);
    await tester.pump();

    expect(find.text('Portão'), findsOneWidget);
    expect(find.byType(LabeledField), findsOneWidget);
  });

  testWidgets('of many events shows the first ones, and then all', (
    tester,
  ) async {
    await pumpScreen(tester, many(6));
    expect(find.text('Noite 3'), findsOneWidget);
    expect(find.text('Noite 4'), findsNothing);

    await tester.ensureVisible(find.text('Ver mais 3 eventos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver mais 3 eventos'));
    await tester.pumpAndSettle();

    expect(find.text('Noite 6'), findsOneWidget);
    expect(find.textContaining('Ver mais'), findsNothing);
  });

  testWidgets('with nothing to work at, there is nothing to start', (
    tester,
  ) async {
    await pumpScreen(tester, many(0));

    expect(find.text('Nenhum evento para conferir agora.'), findsOneWidget);
    expect(start, findsNothing);
  });

  testWidgets('with no internet, says so and tries again', (tester) async {
    checkIns.list = const Failed(OfflineFailure());
    await pumpScreen(tester, screenOf());
    expect(find.text('Sem internet'), findsOneWidget);
    expect(start, findsNothing);

    checkIns.list = Ok(events);
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();

    expect(find.text('Sem internet'), findsNothing);
    expect(find.text('Noite do Rock'), findsOneWidget);
  });
}
