import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/long_wait_note.dart';
import 'package:soldout/ui/core/widgets/ticket_half.dart';
import 'package:soldout/ui/features/waiting_room/view_models/waiting_room_state.dart';
import 'package:soldout/ui/features/waiting_room/view_models/waiting_room_view_model.dart';
import 'package:soldout/ui/features/waiting_room/views/place_number.dart';
import 'package:soldout/ui/features/waiting_room/views/queue_slip.dart';
import 'package:soldout/ui/features/waiting_room/views/turn_notice_area.dart';
import 'package:soldout/ui/features/waiting_room/views/waiting_room_screen.dart';

import '../../../../fakes/fake_event_repository.dart';
import '../../../../fakes/fake_notice_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_settings_repository.dart';
import '../../../../fakes/fake_waiting_room_repository.dart';
import '../../../../fakes/line_follower.dart';
import '../../../../fakes/some_events.dart';
import '../../../../fakes/some_spots.dart';
import '../../../../fakes/turn_notifier.dart';
import '../../../for_everyone.dart';
import '../../../listening_reader.dart';
import '../../../on_both_phones.dart';

Future<void> main() async {
  /// As in the drawing, 16 minutes before the turn.
  final now = DateTime.utc(2027, 1, 10, 13, 4);
  final near = somePlace(
    position: 212,
    turnAt: now.add(const Duration(seconds: 80)),
  );
  Future<void> never() => Completer<void>().future;

  late FakeWaitingRoomRepository line;
  late FakeEventRepository events;
  late FakeSettingsRepository settings;
  late FakeNoticeRepository notices;
  late FakeSessionRepository sessions;
  late List<String> asked;

  /// What the phone was asked to do in the hand of the person.
  late List<Object?> vibrations;

  setUp(() {
    line = FakeWaitingRoomRepository()..answers = [Ok(somePlace())];
    events = FakeEventRepository()..seenBefore = someDetails();
    settings = FakeSettingsRepository();
    notices = FakeNoticeRepository();
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
    asked = [];
    vibrations = [];
    final phone =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              vibrations.add(call.arguments);
            }
            return null;
          });
    addTearDown(
      () => phone.setMockMethodCallHandler(SystemChannels.platform, null),
    );
  });

  Widget screenOf({bool isJoining = false, LineSpot? known}) {
    if (known != null) line.spots.value = {known.eventId: known};
    final pending = FakePendingRepository();
    final viewModel = WaitingRoomViewModel(
      eventId: 'event-1',
      isJoining: isJoining,
      line: line,
      followLine: lineFollower(
        line: line,
        events: events,
        pending: pending,
        settings: settings,
        notices: notices,
      ),
      scheduleNotice: turnNotifier(
        pending: pending,
        settings: settings,
        notices: notices,
      ),
      notices: notices,
      events: events,
      pending: pending,
      sessions: sessions,
      clock: ServerClock()..learn(now, trip: Duration.zero),
    );
    addTearDown(viewModel.dispose);
    unawaited(viewModel.load.execute());
    return WaitingRoomScreen(
      viewModel: viewModel,
      onBack: () => asked.add('back'),
      onTurn: () => asked.add('turn'),
    );
  }

  TurnNoticeArea noticeArea(
    NoticeStatus status, {
    required PlaceInLine place,
  }) => TurnNoticeArea(
    status: status,
    hour: place.turnAt.hourWords,
    isAsking: false,
    onTurnOn: () {},
    onTurnOff: () {},
    onBeOnTime: () {},
    onOpenSettings: () {},
  );

  /// The screen asks again by itself, and the hour of the turn gets closer, so
  /// it never settles.
  Future<void> show(
    WidgetTester tester, {
    bool isJoining = false,
    LineSpot? known,
  }) => pumpScreen(
    tester,
    screenOf(isJoining: isJoining, known: known),
    isMoving: true,
  );

  Future<void> change(
    WidgetTester tester,
    List<AppLifecycleState> states,
  ) async {
    states.forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pump();
  }

  Future<void> touch(WidgetTester tester, String words) async {
    await tester.ensureVisible(find.text(words));
    await tester.pump();
    await tester.tap(find.text(words));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  group('for everyone:', () {
    testForEveryone('with a place', isMoving: true, screenOf);
    testForEveryone(
      'with a long name, and a place far away',
      isMoving: true,
      () {
        events.seenBefore = someDetails(
          title: 'Encontro Nacional de Contadores de Histórias do Sertão',
          startsAt: DateTime.utc(2028, 12, 24),
        );
        line.answers = [
          Ok(
            somePlace(
              position: 48120,
              firstPosition: 50000,
              turnAt: now.add(const Duration(hours: 3)),
            ),
          ),
        ];
        return screenOf();
      },
    );
    for (final (name, allows) in const <(String, NoticeAccess)>[
      ('with the notice on', .onTime),
      ('with a notice that may be late', .late),
      ('with the notices blocked', .denied),
    ]) {
      testForEveryone(name, isMoving: true, () {
        settings.notices[.turn] = true;
        notices.allows = allows;
        return screenOf();
      });
    }
    testForEveryone('with the turn at the door', isMoving: true, () {
      line.answers = [Ok(near)];
      return screenOf();
    });
    testForEveryone('coming in', isMoving: true, () {
      line.delay = never();
      return screenOf(isJoining: true);
    });
    testForEveryone('looking for the place, with no name', isMoving: true, () {
      events
        ..seenBefore = null
        ..failure = const OfflineFailure();
      line.delay = never();
      return screenOf();
    });
    testForEveryone(
      'with no internet, and the last number',
      isMoving: true,
      () {
        line.answers = [const Failed(OfflineFailure())];
        return screenOf(known: somePlace());
      },
    );
    testForEveryone('with no answer, and the last number', isMoving: true, () {
      line.answers = [const Failed(NoAnswerFailure())];
      return screenOf(known: somePlace());
    });
    testForEveryone('with no internet, and no number', isMoving: true, () {
      line.answers = [const Failed(OfflineFailure())];
      return screenOf(isJoining: true);
    });
    testForEveryone('with nobody in', () {
      sessions = FakeSessionRepository();
      return screenOf();
    });
    testForEveryone('after a turn that was lost', () {
      line.answers = [Ok(someLostTurn())];
      return screenOf();
    });
    testForEveryone('out of the line', () {
      line.answers = [const Failed(notInLine)];
      return screenOf();
    });
    testForEveryone('of a line that closed', () {
      line.answers = [const Failed(salesOver)];
      return screenOf(isJoining: true);
    });
  });

  await goldenTest(
    'the number of the person, as wide as the paper',
    fileName: 'queue_slip',
    builder: () => onBothPhones(width: 402, height: 720, {
      for (final (name, place, failure) in <(String, PlaceInLine, Failure?)>[
        ('a place', somePlace(), null),
        ('the turn at the door', near, null),
        ('no internet', somePlace(), const OfflineFailure()),
      ])
        name: QueueSlip(
          state: WaitingRoomState(
            title: 'Noite do Rock',
            startsAt: DateTime(2027, 1, 16, 21),
            spot: place,
            failure: failure,
          ),
          now: () => now,
          noticeOf: (place) => noticeArea(.off, place: place),
        ),
    }),
  );

  await goldenTest(
    'what the phone does about the turn',
    fileName: 'turn_notice_area',
    builder: () => onBothPhones(width: 402, height: 208, {
      for (final status in NoticeStatus.values)
        if (status != .unasked)
          status.name: Padding(
            padding: const .all(AppSpacing.lg),
            child: noticeArea(status, place: somePlace()),
          ),
    }),
  );

  testWidgets('tells the place, how it goes, and the hour of the turn', (
    tester,
  ) async {
    await show(tester);

    expect(find.text('4.812º'), findsOneWidget);
    expect(find.text('4.811 pessoas na sua frente'), findsOneWidget);
    expect(find.text('andou 188'), findsOneWidget);
    expect(find.text(somePlace().turnAt.hourWords), findsOneWidget);
    expect(find.text('daqui a uns 16 minutos'), findsOneWidget);
    expect(
      find.text('Pode fechar o app: seu lugar continua guardado.'),
      findsOneWidget,
    );
  });

  group('the notice of the turn', () {
    final hour = somePlace().turnAt.hourWords;

    testWidgets('is turned on and off with a touch', (tester) async {
      await show(tester);

      await touch(tester, 'Avise quando for a minha vez');
      expect(find.text('Aviso ligado para as $hour'), findsOneWidget);
      expect(find.text('Avise quando for a minha vez'), findsNothing);
      expect(notices.scheduled, hasLength(1));

      await touch(tester, 'Desligar');
      expect(find.text('Avise quando for a minha vez'), findsOneWidget);
      expect(notices.scheduled, isEmpty);
    });

    testWidgets('keeps the screen reader on the button, whatever it says', (
      tester,
    ) async {
      int nodeOf(String words) => tester.getSemantics(find.text(words)).id;
      await show(tester);
      final button = nodeOf('Avise quando for a minha vez');

      await touch(tester, 'Avise quando for a minha vez');
      expect(nodeOf('Desligar'), button);

      await touch(tester, 'Desligar');
      expect(nodeOf('Avise quando for a minha vez'), button);
    });

    testWidgets('takes no other touch while the phone asks', (tester) async {
      final question = Completer<void>();
      notices.delay = question.future;
      await show(tester);

      await touch(tester, 'Avise quando for a minha vez');
      await touch(tester, 'Ligando o aviso…');
      expect(notices.asked, ['to notify']);

      question.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text('Aviso ligado para as $hour'), findsOneWidget);
    });

    testWidgets('says why Android has one more thing to ask', (tester) async {
      notices
        ..allows = .late
        ..allowsAfterAlarms = .onTime;
      await show(tester);

      await touch(tester, 'Avise quando for a minha vez');
      expect(find.text('Falta uma permissão'), findsOneWidget);
      expect(notices.asked, ['to notify']);

      await touch(tester, 'Abrir os ajustes');
      await tester.pump();
      expect(notices.asked, ['to notify', 'to be on time']);
      expect(find.text('Aviso ligado para as $hour'), findsOneWidget);
      expect(find.textContaining('pode atrasar'), findsNothing);
    });

    testWidgets('may be left as it is, and changed later', (tester) async {
      notices
        ..allows = .late
        ..allowsAfterAlarms = .onTime;
      await show(tester);
      await touch(tester, 'Avise quando for a minha vez');

      await touch(tester, 'Deixar assim');
      expect(find.text('Falta uma permissão'), findsNothing);
      expect(find.text('Aviso ligado para as $hour'), findsOneWidget);
      expect(
        find.textContaining('pode atrasar o aviso em 1 hora ou mais'),
        findsOneWidget,
      );
      expect(notices.asked, ['to notify']);

      // Whoever touches this one has already read why.
      await touch(tester, 'Deixar avisar na hora');
      expect(notices.asked, ['to notify', 'to be on time']);
      expect(find.textContaining('pode atrasar'), findsNothing);
    });

    testWidgets('that the person refused leaves the hour to them', (
      tester,
    ) async {
      notices.allows = .denied;
      await show(tester);

      await touch(tester, 'Avise quando for a minha vez');
      expect(
        find.text(
          'Os avisos estão bloqueados neste aparelho. Volte às $hour, ou deixe '
          'o app aberto nesta tela.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Pode fechar o app'), findsNothing);

      await touch(tester, 'Abrir os ajustes');
      expect(notices.asked, ['to notify', 'for the settings']);
    });

    testWidgets('is only heard when it changes', (tester) async {
      settings.notices[.turn] = true;
      await show(tester);
      final reader = ListeningReader(tester);
      expect(reader.heard(), isEmpty);

      await touch(tester, 'Desligar');
      expect(reader.heard(), [
        'Aviso desligado. Pode fechar o app: seu lugar continua guardado.',
      ]);

      await touch(tester, 'Avise quando for a minha vez');
      expect(reader.heard(), ['Aviso ligado para as $hour']);
    });

    testWidgets('is heard when the question of Android is over', (
      tester,
    ) async {
      notices.allows = .late;
      await show(tester);
      await touch(tester, 'Avise quando for a minha vez');
      final reader = ListeningReader(tester)..heard();

      await touch(tester, 'Deixar assim');
      await tester.pumpAndSettle();
      expect(reader.heard(), isEmpty);

      await tester.pump(const Duration(seconds: 2));
      expect(reader.heard(), ['Aviso ligado para as $hour']);
    });

    // Both change on the way back, and a reader only tells the last one.
    testWidgets('is heard after the place, back from the settings', (
      tester,
    ) async {
      settings.notices[.turn] = true;
      notices.allows = .late;
      await show(tester);
      final reader = ListeningReader(tester);

      await change(tester, [.inactive, .hidden, .paused]);
      notices.allows = .onTime;
      line.answers = [Ok(somePlace(position: 4512))];
      await change(tester, [.hidden, .inactive, .resumed]);
      expect(reader.heard(), isEmpty);
      await tester.pump(const Duration(seconds: 1));
      expect(reader.heard(), [startsWith('Você é o número 4.512 da fila.')]);

      await tester.pump(const Duration(seconds: 1));
      expect(reader.heard(), ['Aviso ligado para as $hour']);
    });

    testWidgets('is not offered to who has nowhere to go', (tester) async {
      line.answers = [Ok(near)];
      await show(tester);

      expect(find.text('Avise quando for a minha vez'), findsNothing);
    });
  });

  testWidgets('the paper ends before the page does', (tester) async {
    const bar = 48.0;
    const size = Size(402, 874);
    tester.view.padding = const FakeViewPadding(bottom: bar);
    addTearDown(tester.view.resetPadding);
    await pumpScreen(tester, screenOf(), size: size, isMoving: true);

    final stub = tester.getRect(find.byType(TicketHalf).last);
    expect(stub.bottom, size.height - bar - AppSpacing.xl);
    final page = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(page.position.maxScrollExtent, 0);
  });

  testWidgets('whoever comes in now has walked nothing yet', (tester) async {
    line.answers = [Ok(somePlace(firstPosition: 4812))];
    await show(tester, isJoining: true);

    expect(find.text('4.812º'), findsOneWidget);
    expect(find.textContaining('andou'), findsNothing);
  });

  testWidgets('is heard as a whole, and again only when the line goes', (
    tester,
  ) async {
    Matcher isThePlace(String label, {required bool isSaid}) =>
        isSemantics(label: label, isLiveRegion: isSaid);
    final semantics = tester.ensureSemantics();
    await show(tester);
    final number = find.byType(PlaceNumber);
    expect(
      tester.getSemantics(number),
      isThePlace(
        'Você é o número 4.812 da fila. 4.811 pessoas na sua frente. '
        'andou 188',
        isSaid: false,
      ),
    );

    line.answers = [Ok(somePlace(position: 4512))];
    await tester.pump(const Duration(seconds: 28));
    await tester.pump();
    expect(
      tester.getSemantics(number),
      isThePlace(
        'Você é o número 4.512 da fila. 4.511 pessoas na sua frente. '
        'andou 488',
        isSaid: true,
      ),
    );
    semantics.dispose();
  });

  // The server lets the phone ask every few seconds then, and each place takes
  // almost ten to be said.
  testWidgets(
    'close to the turn it is heard once, to leave room for the turn',
    (tester) async {
      PlaceInLine placeAt(int position, {required int left}) => somePlace(
        position: position,
        turnAt: now.add(const Duration(seconds: 118)),
        heardAt: now.add(Duration(seconds: 118 - left)),
        askAgainIn: const Duration(seconds: 10),
      );
      line.answers = [
        Ok(somePlace(position: 912)),
        for (final left in [90, 80, 70]) Ok(placeAt(left, left: left)),
      ];
      await show(tester);
      final reader = ListeningReader(tester)..heard();

      await tester.pump(const Duration(seconds: 30));
      await tester.pump();
      expect(reader.heard(), [startsWith('Falta pouco\nVocê é o número 90 ')]);

      for (final position in [80, 70]) {
        await tester.pump(const Duration(seconds: 10));
        await tester.pump();
        expect(find.text('$positionº'), findsOneWidget);
        expect(reader.heard(), isEmpty);
      }
    },
  );

  testWidgets('the hour comes after its words, at any size of letter', (
    tester,
  ) async {
    for (final scale in [1.0, 2.0]) {
      await pumpScreen(
        tester,
        screenOf(),
        size: const Size(360, 1280),
        isMoving: true,
        scale: scale,
      );

      final words = tester.getRect(find.text('Sua vez, por volta das'));
      final hour = tester.getRect(find.text(somePlace().turnAt.hourWords));
      final away = tester.getRect(find.textContaining('daqui a'));
      expect(away.top, greaterThanOrEqualTo(words.bottom));
      if (scale == 1) {
        expect(hour.left, greaterThan(words.left));
      } else {
        expect(hour.top, greaterThanOrEqualTo(words.bottom));
        expect(away.top, greaterThanOrEqualTo(hour.bottom));
      }
    }
  });

  testWidgets('close to the turn, nobody should leave', (tester) async {
    line.answers = [Ok(near)];
    await show(tester);

    expect(find.text('Falta pouco. Fique por aqui.'), findsOneWidget);
    expect(find.textContaining('Pode fechar o app'), findsNothing);
  });

  testWidgets('the turn is felt in the hand, and opens the seats, once', (
    tester,
  ) async {
    final itCame = find.text('Chegou a sua vez. Escolha seus assentos.');
    line.answers = [Ok(near), Ok(somePass())];
    await show(tester);
    expect(asked, isEmpty);
    expect(vibrations, isEmpty);
    expect(itCame, findsNothing);

    await tester.pump(const Duration(seconds: 30));
    await tester.pump();

    expect(asked, ['turn']);
    expect(itCame, findsOneWidget);
    expect(vibrations, ['HapticFeedbackType.successNotification']);
    await tester.pump(const Duration(minutes: 1));
    expect(asked, ['turn']);
  });

  testWidgets('says what it is waiting for', (tester) async {
    line.delay = never();
    await show(tester, isJoining: true);

    expect(find.text('Entrando na fila…'), findsOneWidget);
    expect(find.text('NOITE DO ROCK'), findsOneWidget);
    expect(find.byType(LongWaitNote), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(LongWaitNote), findsOneWidget);
  });

  testWidgets('with no internet, the last number says of when it is', (
    tester,
  ) async {
    line.answers = [const Failed(OfflineFailure())];
    await show(tester, known: somePlace());

    expect(find.text('4.812º'), findsOneWidget);
    expect(find.text('Sem internet'), findsOneWidget);
    final heardAt = somePlace().heardAt.hourWords;
    expect(
      find.text('Este número é das $heardAt. Seu lugar continua guardado.'),
      findsOneWidget,
    );

    line.answers = [Ok(somePlace())];
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('Sem internet'), findsNothing);
  });

  testWidgets('with nothing to show, tries again when asked', (tester) async {
    line.answers = [const Failed(OfflineFailure())];
    await show(tester, isJoining: true);
    expect(find.text('Sem internet'), findsOneWidget);

    line.answers = [Ok(somePlace())];
    await touch(tester, 'Tentar de novo');

    expect(find.text('4.812º'), findsOneWidget);
    expect(line.joined, hasLength(2));
  });

  testWidgets('a turn that was lost may start over, at the end', (
    tester,
  ) async {
    line.answers = [Ok(someLostTurn())];
    await show(tester);
    final endedAt = someLostTurn().endedAt.hourWords;
    expect(find.text('Seu passe venceu às $endedAt'), findsOneWidget);
    expect(line.joined, isEmpty);

    line.answers = [Ok(somePlace(position: 5000))];
    await touch(tester, 'Entrar na fila de novo');

    expect(line.joined, ['event-1']);
    expect(find.text('5.000º'), findsOneWidget);
  });

  testWidgets('whoever is not in the line may come in', (tester) async {
    line.answers = [const Failed(notInLine)];
    await show(tester);
    expect(find.text('Você não está na fila deste evento'), findsOneWidget);

    line.answers = [Ok(somePlace())];
    await touch(tester, 'Entrar na fila');

    expect(find.text('4.812º'), findsOneWidget);
  });

  testWidgets('a line that closed leads back to the event', (tester) async {
    line.answers = [const Failed(salesOver)];
    await show(tester, isJoining: true);
    expect(find.text(salesOver.detail), findsOneWidget);
    expect(find.byType(ActionButton), findsOneWidget);

    await touch(tester, 'Voltar ao evento');

    expect(asked, ['back']);
  });

  testWidgets('the login comes first, and the place after it', (tester) async {
    sessions = FakeSessionRepository();
    await show(tester, isJoining: true);
    expect(line.questions, 0);

    await touch(tester, 'Entrar');

    expect(line.joined, ['event-1']);
    expect(find.text('4.812º'), findsOneWidget);
  });

  testWidgets('asks only while somebody looks', (tester) async {
    await show(tester);
    await change(tester, [.inactive, .hidden, .paused]);
    await tester.pump(const Duration(minutes: 5));
    expect(line.questions, 1);

    await change(tester, [.hidden, .inactive, .resumed]);
    expect(line.questions, 2);
  });

  testWidgets('goes back', (tester) async {
    await show(tester);

    await tester.tap(find.byTooltip('Voltar'));

    expect(asked, ['back']);
  });
}
