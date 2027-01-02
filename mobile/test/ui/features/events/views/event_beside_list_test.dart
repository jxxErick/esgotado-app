import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/features/events/view_models/event_view_model.dart';
import 'package:soldout/ui/features/events/view_models/events_view_model.dart';
import 'package:soldout/ui/features/events/views/event_beside_list.dart';
import 'package:soldout/ui/features/events/views/event_screen.dart';
import 'package:soldout/ui/features/events/views/events_screen.dart';

import '../../../../fakes/fake_event_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_seat_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_settings_repository.dart';
import '../../../../fakes/line_follower.dart';
import '../../../../fakes/some_events.dart';
import '../../../../fakes/some_seats.dart';
import '../../../for_everyone.dart';
import '../../../whole_screen.dart';

Future<void> main() async {
  const lying = Size(1280, 800);
  const list = ValueKey('the list');
  const event = ValueKey('the event');

  /// Only the places of the two, each with something in it.
  Widget screenOf({Widget? inEvent, Widget? inList}) => EventBesideList(
    event: ({required isBesideList}) => Scaffold(
      body: SizedBox.expand(key: event, child: inEvent),
    ),
    list: (_) => Scaffold(
      body: SizedBox.expand(key: list, child: inList),
    ),
  );

  testWidgets('the list is there where there is room for the two', (
    tester,
  ) async {
    Future<bool> hasListOn(Size size) async {
      await pumpScreen(tester, screenOf(), size: size);
      return tester.any(find.byKey(list));
    }

    expect(await hasListOn(const Size(840, 480)), isTrue);
    expect(await hasListOn(const Size(839, 900)), isFalse);
    expect(await hasListOn(const Size(915, 412)), isFalse);
  });

  testWidgets('the list is as wide as a phone, and the event has the rest', (
    tester,
  ) async {
    await pumpScreen(tester, screenOf(), size: lying);

    expect(
      tester.getRect(find.byKey(list)),
      const Rect.fromLTRB(0, 0, 360, 800),
    );
    expect(
      tester.getRect(find.byKey(event)),
      const Rect.fromLTRB(360, 0, 1280, 800),
    );
  });

  testWidgets('each side keeps clear of the edges that are its own', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(
      left: 36,
      top: 24,
      right: 36,
      bottom: 20,
    );
    const inList = ValueKey('in the list');
    const inEvent = ValueKey('in the event');
    await pumpScreen(
      tester,
      screenOf(
        inList: const SafeArea(child: SizedBox.expand(key: inList)),
        inEvent: const SafeArea(child: SizedBox.expand(key: inEvent)),
      ),
      size: lying,
    );

    expect(
      tester.getRect(find.byKey(inList)),
      const Rect.fromLTRB(36, 24, 36 + 360, 780),
    );
    expect(
      tester.getRect(find.byKey(inEvent)),
      const Rect.fromLTRB(36 + 360, 24, 1280 - 36, 780),
    );
    // The hour of the phone is white over the poster, and over the list too.
    final top = find.byWidgetPredicate(
      (it) => it is ColoredBox && it.color == AppColors.vermilion,
    );
    expect(tester.getRect(top), const Rect.fromLTRB(0, 0, 36 + 360, 24));
  });

  testWidgets('turning the tablet leaves the event as it was', (tester) async {
    await pumpScreen(tester, screenOf(inEvent: const TextField()), size: lying);
    await tester.enterText(find.byType(TextField), 'o que eu escrevia');

    tester.view.physicalSize = lying.flipped;
    await tester.pumpAndSettle();

    expect(find.byKey(list), findsNothing);
    expect(find.text('o que eu escrevia'), findsOneWidget);
  });

  testWidgets('what the app has to say is said once', (tester) async {
    await pumpScreen(
      tester,
      screenOf(
        inEvent: Builder(
          builder: (context) => TextButton(
            onPressed: () => showPassingNotice(context, 'Sem internet.'),
            child: const Text('Avisar'),
          ),
        ),
      ),
      size: lying,
    );
    await tester.tap(find.text('Avisar'));
    await tester.pumpAndSettle();

    expect(tester.getRect(find.byType(SnackBar)).left, 360);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  group('the event comes before the list', () {
    Widget button(String words) =>
        TextButton(onPressed: () {}, child: Text(words));
    Widget screen() => screenOf(
      inList: Column(children: [button('três'), button('quatro')]),
      inEvent: Column(children: [button('um'), button('dois')]),
    );

    testWidgets('for who listens', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(tester, screen(), size: lying);

      final heard = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((node) => node.label)
          .where((label) => label.isNotEmpty);
      expect(heard, ['um', 'dois', 'três', 'quatro']);
      semantics.dispose();
    });

    testWidgets('for who has a keyboard', (tester) async {
      await pumpScreen(tester, screen(), size: lying);

      final sides = <bool>[];
      for (var i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final focus = FocusManager.instance.primaryFocus;
        sides.add((focus?.rect.left ?? 0) < 360);
      }
      expect(sides, [false, false, true, true]);
    });
  });

  /// The two as the router opens them, some days before the event.
  Widget realScreen() {
    final some = [
      // In the hour of who looks, for the days to be the same everywhere.
      someEvent(
        0,
        title: 'Riso Solto',
        startsAt: DateTime(2027, 1, 15, 20, 30),
      ),
      someEvent(
        1,
        title: 'Noite do Rock',
        startsAt: DateTime(2027, 1, 16, 21),
        hasWaitingRoom: true,
      ),
      someEvent(
        2,
        title: 'Contadores de Histórias',
        startsAt: DateTime(2027, 1, 17, 17),
        city: 'Olinda',
      ),
    ];
    final events = FakeEventRepository(events: some)
      ..event = someDetails(
        startsAt: DateTime(2027, 1, 16, 21),
        description: 'Três bandas e um palco.',
        hasWaitingRoom: true,
      );
    final seats = FakeSeatRepository();
    final pending = FakePendingRepository();
    final clock = ServerClock()
      ..learn(DateTime(2027, 1, 10, 20), trip: Duration.zero);
    final list = EventsViewModel(
      events: events,
      settings: FakeSettingsRepository(),
      clock: clock,
    );
    final open = EventViewModel(
      eventId: 'event-1',
      events: events,
      seats: seats,
      sessions: FakeSessionRepository(),
      pending: pending,
      followLine: lineFollower(pending: pending),
      clock: clock,
    );
    addTearDown(list.dispose);
    addTearDown(open.dispose);
    unawaited(list.open.execute());
    unawaited(open.load.execute());
    seats.say(LiveSeats(isLive: true, map: someSeats()));
    return EventBesideList(
      event: ({required isBesideList}) => EventScreen(
        viewModel: open,
        onBack: () {},
        onShare: (_, _) {},
        onSeeOnMap: (_) async => true,
        onChooseSeats: (_) {},
        onJoinLine: () {},
        onContinue: (_) {},
        isBesideList: isBesideList,
      ),
      list: (_) => EventsScreen(
        viewModel: list,
        onOpenEvent: (_) {},
        onSeeTickets: () {},
        openId: 'event-1',
      ),
    );
  }

  testForEveryone('an event and the list', realScreen);

  for (final (name, platform) in const <(String, TargetPlatform)>[
    ('android', .android),
    ('iphone', .iOS),
  ]) {
    await screenGoldenTest(
      'the event beside the list, on a tablet',
      fileName: 'event_beside_list_$name',
      platform: platform,
      size: const Size(1000, 700),
      screen: realScreen,
    );
  }
}
