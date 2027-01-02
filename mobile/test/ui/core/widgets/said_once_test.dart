import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';

import '../../for_everyone.dart';
import '../../listening_reader.dart';

void main() {
  Future<void> show(WidgetTester tester, String? news) =>
      pumpScreen(tester, SaidOnce(news: news, child: Text(news ?? 'nada')));

  /// Frame by frame, as a phone does: news only lasts for a second.
  Future<void> wait(WidgetTester tester) async {
    for (var frame = 0; frame < 50; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('what was there from the start is not news', (tester) async {
    await show(tester, 'C7 guardado');
    final reader = ListeningReader(tester);
    await wait(tester);

    expect(reader.heard(), isEmpty);
  });

  testWidgets('unless it came in the place of something else', (tester) async {
    await pumpScreen(
      tester,
      const SaidOnce(
        news: 'ROCK10',
        isSaidAtFirst: true,
        child: Text('ROCK10'),
      ),
    );

    expect(ListeningReader(tester).heard(), ['ROCK10']);
  });

  testWidgets('words that need others to be understood open with them', (
    tester,
  ) async {
    Widget wordsWith(String support, {required String label}) =>
        SaidOnce(news: label, opening: label, child: Text(support));
    await pumpScreen(tester, wordsWith('Até 4 por pedido', label: 'Escolher'));
    final reader = ListeningReader(tester);

    await pumpScreen(tester, wordsWith('Talvez amanhã', label: 'Esgotado'));
    expect(reader.heard(), ['Esgotado\nTalvez amanhã']);

    // Who goes through the page hears the others where they are.
    await wait(tester);
    expect(find.semantics.byLabel('Talvez amanhã'), findsOne);
    expect(reader.heard(), isEmpty);
  });

  testWidgets('what changes is news, but not for long', (tester) async {
    await show(tester, null);
    final reader = ListeningReader(tester);

    await show(tester, 'C7 guardado');
    expect(reader.heard(), ['C7 guardado']);
    expect(
      find.semantics.byLabel('C7 guardado'),
      isSemantics(isLiveRegion: true),
    );

    await tester.pump(const Duration(seconds: 1));
    expect(
      find.semantics.byLabel('C7 guardado'),
      isSemantics(isLiveRegion: false),
    );
    expect(reader.heard(), isEmpty);
  });

  testWidgets('one more change starts it over', (tester) async {
    await show(tester, null);
    final reader = ListeningReader(tester);
    await show(tester, 'C7 guardado');
    await tester.pump(const Duration(milliseconds: 700));

    await show(tester, 'C8 guardado');
    await tester.pump(const Duration(milliseconds: 700));

    expect(reader.heard(), ['C7 guardado', 'C8 guardado']);
    expect(
      find.semantics.byLabel('C8 guardado'),
      isSemantics(isLiveRegion: true),
    );
  });

  testWidgets('nothing left to tell is not news', (tester) async {
    await show(tester, 'C7 guardado');
    final reader = ListeningReader(tester);

    await show(tester, null);

    expect(reader.heard(), isEmpty);
  });

  group('of what flickers', () {
    Future<void> change(WidgetTester tester, String? news) => pumpScreen(
      tester,
      SaidOnce(news: news, flickers: true, child: Text(news ?? 'nada')),
    );

    testWidgets('only the last one is news, once it stays', (tester) async {
      await change(tester, '1 livre');
      final reader = ListeningReader(tester);

      for (final news in ['Esgotado', '2 livres', 'Esgotado']) {
        await change(tester, news);
        await tester.pump(const Duration(seconds: 3));
      }
      expect(reader.heard(), isEmpty);

      await tester.pump(const Duration(seconds: 1));
      expect(reader.heard(), ['Esgotado']);
      await wait(tester);
      expect(reader.heard(), isEmpty);
    });

    testWidgets('going back to what the person knows is none', (tester) async {
      await change(tester, '1 livre');
      final reader = ListeningReader(tester);

      // They know how it was at first, and then the last that they heard.
      for (final (blink, known) in [
        ('Esgotado', '1 livre'),
        ('Esgotado', 'Esgotado'),
        ('1 livre', 'Esgotado'),
      ]) {
        await change(tester, blink);
        await change(tester, known);
        await wait(tester);
        expect(reader.heard(), [
          if (blink == known) known,
        ], reason: '$blink, $known');
      }
    });

    testWidgets('nothing is left running', (tester) async {
      await change(tester, '1 livre');
      await change(tester, 'Esgotado');
      await pumpScreen(tester, const SizedBox());
    });
  });

  group('with a question over it', () {
    late ValueNotifier<String?> news;

    Future<ListeningReader> showPage(WidgetTester tester) async {
      await pumpScreen(
        tester,
        ValueListenableBuilder(
          valueListenable: news,
          builder: (_, words, _) =>
              SaidOnce(news: words, child: Text(words ?? 'nada')),
        ),
      );
      return ListeningReader(tester);
    }

    Future<void> ask(WidgetTester tester) => showDialog<void>(
      context: tester.element(find.byType(SaidOnce)),
      builder: (_) => const Text('Falta uma permissão'),
    );
    Future<void> close(WidgetTester tester) async {
      Navigator.pop(tester.element(find.text('Falta uma permissão')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    setUp(() => news = ValueNotifier(null));
    tearDown(() => news.dispose());

    testWidgets('what changes waits for the page to be back', (tester) async {
      final reader = await showPage(tester);
      unawaited(ask(tester));
      await tester.pumpAndSettle();
      news.value = 'Aviso ligado';
      await wait(tester);

      await close(tester);
      // First the reader says where it is back to. A finger already finds it.
      expect(reader.heard(), isEmpty);
      expect(find.bySemanticsLabel('Aviso ligado'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 700));
      expect(reader.heard(), ['Aviso ligado']);

      await wait(tester);
      expect(reader.heard(), isEmpty);
    });

    testWidgets('so does what had no time to be heard', (tester) async {
      final reader = await showPage(tester);
      news.value = 'Aviso ligado';
      unawaited(ask(tester));
      await tester.pumpAndSettle();
      await wait(tester);
      reader.heard();

      await close(tester);
      await tester.pump(const Duration(milliseconds: 700));

      expect(reader.heard(), ['Aviso ligado']);
    });

    testWidgets('what was already heard is not said again', (tester) async {
      final reader = await showPage(tester);
      news.value = 'Aviso ligado';
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(reader.heard(), ['Aviso ligado']);
      unawaited(ask(tester));
      await tester.pumpAndSettle();

      await close(tester);
      await wait(tester);

      expect(reader.heard(), isEmpty);
    });
  });

  group('back from another app', () {
    Widget page({required String place, required String notice}) => Column(
      children: [
        SaidOnce(news: place, child: Text(place)),
        SaidOnce(news: notice, isAnswer: true, child: Text(notice)),
      ],
    );
    Future<void> go(WidgetTester tester, List<AppLifecycleState> states) async {
      states.forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.pump();
    }

    Future<void> leave(WidgetTester tester) =>
        go(tester, [.inactive, .hidden, .paused]);

    /// It is on the screen again, but the touches are not for it yet.
    Future<void> showUp(WidgetTester tester) =>
        go(tester, [.hidden, .inactive]);
    Future<void> goAndComeBack(WidgetTester tester) async {
      await leave(tester);
      await showUp(tester);
      await go(tester, [.resumed]);
    }

    testWidgets('what changed waits for its name to be said', (tester) async {
      await show(tester, '4.812º');
      final reader = ListeningReader(tester);
      await goAndComeBack(tester);

      await show(tester, '4.512º');
      expect(reader.heard(), isEmpty);
      expect(find.bySemanticsLabel('4.512º'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      expect(reader.heard(), ['4.512º']);

      await wait(tester);
      expect(reader.heard(), isEmpty);
    });

    // The answer may be faster than the system, that is still changing windows.
    testWidgets('so does what changed on the way', (tester) async {
      await show(tester, '4.812º');
      final reader = ListeningReader(tester);
      await leave(tester);
      await showUp(tester);

      await show(tester, '4.512º');
      await tester.pump(const Duration(milliseconds: 100));
      await go(tester, [.resumed]);
      expect(reader.heard(), isEmpty);

      await tester.pump(const Duration(seconds: 1));
      expect(reader.heard(), ['4.512º']);

      await wait(tester);
      expect(reader.heard(), isEmpty);
    });

    testWidgets('and what came on the way', (tester) async {
      Widget page({required bool isPaid}) => Column(
        children: [
          if (isPaid)
            const SaidOnce(
              news: 'Pagamento aprovado',
              isSaidAtFirst: true,
              child: Text('Pagamento aprovado'),
            ),
        ],
      );
      await pumpScreen(tester, page(isPaid: false));
      final reader = ListeningReader(tester);
      await leave(tester);
      await showUp(tester);

      await pumpScreen(tester, page(isPaid: true));
      await go(tester, [.resumed]);
      expect(reader.heard(), isEmpty);

      await tester.pump(const Duration(seconds: 1));
      expect(reader.heard(), ['Pagamento aprovado']);
    });

    testWidgets('what the person asked for comes last', (tester) async {
      await pumpScreen(tester, page(place: '4.812º', notice: 'Pode atrasar'));
      final reader = ListeningReader(tester);
      await goAndComeBack(tester);

      await pumpScreen(tester, page(place: '4.512º', notice: 'Aviso ligado'));
      await tester.pump(const Duration(seconds: 1));
      expect(reader.heard(), ['4.512º']);

      await tester.pump(const Duration(seconds: 1));
      expect(reader.heard(), ['Aviso ligado']);
    });

    testWidgets('one more change while it waits is the one told', (
      tester,
    ) async {
      await show(tester, '4.812º');
      final reader = ListeningReader(tester);
      await goAndComeBack(tester);
      await show(tester, '4.512º');
      await tester.pump(const Duration(milliseconds: 500));

      await show(tester, '4.212º');
      await wait(tester);

      expect(reader.heard(), ['4.212º']);
    });

    testWidgets('and later, everything is said at once again', (tester) async {
      await pumpScreen(tester, page(place: '4.812º', notice: 'Aviso ligado'));
      final reader = ListeningReader(tester);
      await goAndComeBack(tester);
      await tester.pump(const Duration(seconds: 2));

      await pumpScreen(tester, page(place: '4.812º', notice: 'Desligado'));

      expect(reader.heard(), ['Desligado']);
    });
  });
}
