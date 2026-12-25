import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/floating_header.dart';

import '../../for_everyone.dart';

void main() {
  Widget listOf(ValueListenable<int> rows) => Scaffold(
    body: ValueListenableBuilder(
      valueListenable: rows,
      builder: (_, count, _) => CustomScrollView(
        slivers: [
          const FloatingHeader(
            child: SizedBox(height: 100, child: Text('topo')),
          ),
          SliverList.builder(
            itemCount: count,
            itemBuilder: (_, index) =>
                SizedBox(height: 100, child: Text('linha $index')),
          ),
        ],
      ),
    ),
  );

  final header = find.text('topo').hitTestable();

  testWidgets('leaves with the list, and comes back before its start', (
    tester,
  ) async {
    await pumpScreen(tester, listOf(ValueNotifier(30)));
    expect(header, findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    expect(header, findsNothing);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 80));
    await tester.pumpAndSettle();
    expect(header, findsOneWidget);
    expect(find.text('linha 0'), findsNothing);
  });

  testWidgets('the list may stop because it has grown', (tester) async {
    final rows = ValueNotifier(30);
    await pumpScreen(tester, listOf(rows));
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -300),
      1000,
    );

    // It gets slower and slower, and at some point one more row stops it.
    for (var frame = 0; frame < 200; frame++) {
      rows.value++;
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(header, findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
