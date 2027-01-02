import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/even_line.dart';

import '../../for_everyone.dart';

void main() {
  /// A piece that only knows how tall it is when it is laid out, as the title
  /// of a poster.
  Widget piece(String name, {required double height, VoidCallback? onTap}) =>
      GestureDetector(
        key: ValueKey(name),
        behavior: .opaque,
        onTap: onTap,
        child: LayoutBuilder(builder: (_, _) => SizedBox(height: height)),
      );

  Future<void> show(WidgetTester tester, int columns, List<Widget> pieces) =>
      pumpScreen(
        tester,
        Scaffold(
          body: ListView(
            padding: .zero,
            children: [EvenLine(columns: columns, children: pieces)],
          ),
        ),
        size: const Size(624, 400),
      );

  Rect placeOf(WidgetTester tester, String name) =>
      tester.getRect(find.byKey(ValueKey(name)));

  testWidgets('makes them all as tall as the tallest', (tester) async {
    await show(tester, 3, [
      piece('a', height: 90),
      piece('b', height: 150),
      piece('c', height: 120),
    ]);

    expect(placeOf(tester, 'a'), const Rect.fromLTWH(0, 0, 200, 150));
    expect(placeOf(tester, 'b'), const Rect.fromLTWH(212, 0, 200, 150));
    expect(placeOf(tester, 'c'), const Rect.fromLTWH(424, 0, 200, 150));
  });

  testWidgets('a line with less of them has the same columns', (tester) async {
    await show(tester, 2, [piece('a', height: 90)]);

    expect(placeOf(tester, 'a'), const Rect.fromLTWH(0, 0, 306, 90));
  });

  testWidgets('can change its columns', (tester) async {
    await show(tester, 2, [piece('a', height: 90)]);
    await show(tester, 1, [piece('a', height: 90)]);

    expect(placeOf(tester, 'a').width, 624);
  });

  testWidgets('each one takes its own touches', (tester) async {
    final touched = <String>[];
    await show(tester, 2, [
      piece('a', height: 90, onTap: () => touched.add('a')),
      piece('b', height: 150, onTap: () => touched.add('b')),
    ]);

    await tester.tapAt(const Offset(300, 140));
    await tester.tapAt(const Offset(320, 10));

    expect(touched, ['a', 'b']);
  });

  testWidgets('fits as many as there is room for, with these letters', (
    tester,
  ) async {
    Future<List<int>> columnsIn(List<double> widths, {double scale = 1}) async {
      late List<int> columns;
      await pumpScreen(
        tester,
        Builder(
          builder: (context) {
            columns = [
              for (final it in widths) EvenLine.columnsIn(it, context),
            ];
            return const SizedBox();
          },
        ),
        scale: scale,
      );
      return columns;
    }

    expect(await columnsIn([100, 611, 612, 923, 924]), [1, 1, 2, 2, 3]);
    expect(await columnsIn([1211, 1212], scale: 2), [1, 2]);
  });
}
