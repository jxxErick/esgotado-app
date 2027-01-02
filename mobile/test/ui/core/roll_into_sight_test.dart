import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/roll_into_sight.dart';

import '../for_everyone.dart';

void main() {
  late ScrollController scroll;
  late GlobalKey piece;

  setUp(() {
    scroll = ScrollController();
    piece = GlobalKey();
  });
  tearDown(() => scroll.dispose());

  /// Sixty lines, of 50 and of 70, on a screen with room for 640.
  Future<void> show(WidgetTester tester, {required int pieceAt}) => pumpScreen(
    tester,
    Scaffold(
      body: ListView.builder(
        controller: scroll,
        itemCount: 60,
        itemBuilder: (_, index) => SizedBox(
          key: index == pieceAt ? piece : null,
          height: index.isEven ? 50 : 70,
          child: Text('linha $index'),
        ),
      ),
    ),
  );

  Future<void> roll(WidgetTester tester) async {
    unawaited(rollIntoSight(piece, scroll));
    await tester.pumpAndSettle();
  }

  testWidgets('goes as far as it takes, and leaves it in the middle', (
    tester,
  ) async {
    await show(tester, pieceAt: 40);
    expect(piece.currentContext, isNull);

    await roll(tester);

    expect(tester.getCenter(find.byKey(piece)).dy, 640 / 2);
  });

  testWidgets('what is whole in sight stays where it is', (tester) async {
    await show(tester, pieceAt: 9);

    await roll(tester);

    expect(scroll.offset, 0);
    expect(tester.getRect(find.byKey(piece)).bottom, lessThanOrEqualTo(640));
  });

  testWidgets('what is cut by the edge is not', (tester) async {
    await show(tester, pieceAt: 10);
    expect(tester.getRect(find.byKey(piece)).bottom, greaterThan(640));

    await roll(tester);

    expect(tester.getCenter(find.byKey(piece)).dy, 640 / 2);
  });

  testWidgets('the last one is as far as the list goes', (tester) async {
    await show(tester, pieceAt: 59);

    await roll(tester);

    expect(scroll.offset, scroll.position.maxScrollExtent);
    expect(tester.getRect(find.byKey(piece)).bottom, 640);
  });

  testWidgets('gives up on what is not there', (tester) async {
    await show(tester, pieceAt: 99);

    await roll(tester);

    expect(scroll.offset, scroll.position.maxScrollExtent);
  });

  testWidgets('the list may close on the way', (tester) async {
    await show(tester, pieceAt: 40);

    unawaited(rollIntoSight(piece, scroll));
    await pumpScreen(tester, const SizedBox());

    expect(scroll.hasClients, isFalse);
  });
}
