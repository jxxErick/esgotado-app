import 'package:alchemist/alchemist.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/deadline_strip.dart';

import '../../on_both_phones.dart';

Future<void> main() async {
  final now = DateTime.utc(2027, 1, 10, 13, 25, 19);

  /// With the clock stopped, for the picture to be always the same.
  Widget strip(Duration left, {String label = 'Assentos guardados por'}) =>
      DeadlineStrip(label: label, until: now.add(left), now: () => now);

  await goldenTest(
    'the time that runs',
    fileName: 'deadline_strip',
    builder: () => onBothPhones(
      {
        'enough': strip(const Duration(minutes: 8, seconds: 41)),
        'the last minute': strip(
          const Duration(seconds: 42),
          label: 'O Pix vence em',
        ),
        'the end': DeadlineStrip(
          label: 'Seu passe vale por mais',
          labelAtEnd: 'Seu passe da fila venceu',
          until: now,
          now: () => now,
        ),
        'larger letters': MediaQuery.withClampedTextScaling(
          minScaleFactor: 2,
          child: strip(const Duration(minutes: 8, seconds: 41)),
        ),
      },
      width: 402,
      height: 96,
    ),
  );

  testWidgets('says that it is over, when there is something to say', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final end = clock.now().add(const Duration(seconds: 10));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: DeadlineStrip(
          label: 'Seu passe vale por mais',
          labelAtEnd: 'Seu passe da fila venceu',
          until: end,
          now: () => clock.now(),
        ),
      ),
    );
    expect(find.text('Seu passe vale por mais'), findsOne);

    await tester.pump(const Duration(seconds: 10));

    expect(find.text('00:00'), findsNothing);
    expect(
      tester.getSemantics(find.byType(DeadlineStrip)),
      isSemantics(label: 'Seu passe da fila venceu', isLiveRegion: true),
    );
    semantics.dispose();
  });

  testWidgets('tells the time in words, that change little', (tester) async {
    final semantics = tester.ensureSemantics();
    final start = clock.now();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: DeadlineStrip(
          label: 'O Pix vence em',
          until: start.add(const Duration(minutes: 6, seconds: 12)),
          now: () => clock.now(),
        ),
      ),
    );

    /// What a screen reader says by itself, with no touch.
    String? said() {
      final node = tester.getSemantics(find.byType(DeadlineStrip));
      final data = node.getSemanticsData();
      return data.flagsCollection.isLiveRegion ? data.label : null;
    }

    expect(
      find.bySemanticsLabel('O Pix vence em cerca de 6 minutos'),
      findsOne,
    );
    expect(said(), isNull);

    final heard = <Duration, String>{};
    for (var second = 1; second <= 375; second++) {
      await tester.pump(const Duration(seconds: 1));
      final words = said();
      if (words != null) {
        heard[start
                .add(const Duration(minutes: 6, seconds: 12))
                .difference(clock.now())] =
            words;
      }
    }

    expect(heard.values.toSet(), {
      'O Pix vence em cerca de 5 minutos',
      'O Pix vence em cerca de 1 minuto',
    });
    expect(
      heard.keys.every(
        (left) =>
            left.inSeconds <= 300 && left.inSeconds >= 298 ||
            left.inSeconds <= 60 && left.inSeconds >= 58,
      ),
      isTrue,
      reason: 'It was heard with these left: ${heard.keys}',
    );
    semantics.dispose();
  });
}
