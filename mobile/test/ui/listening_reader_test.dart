import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'for_everyone.dart';
import 'listening_reader.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    String words, {
    required bool isLive,
  }) => pumpScreen(
    tester,
    Semantics(container: true, liveRegion: isLive, child: Text(words)),
  );

  testWidgets('hears the news that the page comes with', (tester) async {
    await show(tester, 'Reconectando…', isLive: true);

    expect(ListeningReader(tester).heard(), ['Reconectando…']);
  });

  testWidgets('hears what changes, once', (tester) async {
    await show(tester, 'Ao vivo', isLive: true);
    final reader = ListeningReader(tester)..heard();

    await show(tester, 'Reconectando…', isLive: true);
    await show(tester, 'Reconectando…', isLive: true);

    expect(reader.heard(), ['Reconectando…']);
    expect(reader.heard(), isEmpty);
  });

  testWidgets('hears nothing of what is not live', (tester) async {
    await show(tester, 'Ao vivo', isLive: false);
    final reader = ListeningReader(tester);

    await show(tester, 'Reconectando…', isLive: false);

    expect(reader.heard(), isEmpty);
  });

  testWidgets('nor of words that were there before', (tester) async {
    await show(tester, 'Ao vivo', isLive: false);
    final reader = ListeningReader(tester);

    await show(tester, 'Ao vivo', isLive: true);

    expect(reader.heard(), isEmpty);
  });
}
