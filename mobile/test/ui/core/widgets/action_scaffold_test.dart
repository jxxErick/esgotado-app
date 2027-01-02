import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_scaffold.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/bottom_area.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/core/widgets/side_area.dart';

import '../../for_everyone.dart';

void main() {
  const lying = Size(915, 412);

  Widget button(String words, {VoidCallback? onPressed}) =>
      TextButton(onPressed: onPressed ?? () {}, child: Text(words));

  Widget lines(String name, int count) =>
      Column(children: [for (var i = 1; i <= count; i++) Text('$name $i')]);

  /// The action goes to where there is room for it.
  Widget screenOf({
    Widget? page,
    Widget? aside,
    Widget? action,
    Color? paper,
  }) => Builder(
    builder: (context) => ActionScaffold(
      bar: AdaptiveBar(title: 'Evento', onBack: () {}, paper: paper),
      page: page ?? const Text('a página'),
      action: action ?? button('Comprar'),
      isBeside: AppSizes.hasActionBeside(MediaQuery.sizeOf(context)),
      aside: aside,
    ),
  );

  testWidgets('the action goes below the page, or to a column beside it', (
    tester,
  ) async {
    await pumpScreen(tester, screenOf());
    expect(tester.getSize(find.byType(BottomArea)).width, 360);
    expect(find.byType(SideArea), findsNothing);

    await pumpScreen(tester, screenOf(), size: lying);
    expect(find.byType(BottomArea), findsNothing);
    final column = tester.getRect(find.byType(SideArea));
    expect((column.top, column.right, column.bottom), (0, 915, 412));
  });

  testWidgets('the column is never too narrow nor too wide', (tester) async {
    Future<double> widthOn(Size size) async {
      await pumpScreen(tester, screenOf(), size: size);
      return tester.getSize(find.byType(SideArea)).width;
    }

    expect(await widthOn(const Size(640, 360)), 264);
    expect(await widthOn(const Size(800, 600)), 288);
    expect(await widthOn(const Size(1280, 800)), 360);
  });

  testWidgets('the action stays at the foot, and the rest rolls above it', (
    tester,
  ) async {
    await pumpScreen(tester, screenOf(aside: lines('setor', 40)), size: lying);
    final action = find.text('Comprar').hitTestable();
    final place = tester.getRect(action);
    expect(place.bottom, greaterThan(lying.height - 48));
    expect(find.text('setor 40').hitTestable(), findsNothing);

    await tester.drag(find.text('setor 3'), const Offset(0, -2000));
    await tester.pumpAndSettle();

    final last = tester.getRect(find.text('setor 40').hitTestable());
    expect(last.bottom, lessThan(place.top));
    expect(tester.getRect(action), place);
  });

  testWidgets('an action that is too tall rolls, and leaves some room', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      screenOf(aside: lines('setor', 3), action: lines('linha', 40)),
      size: lying,
    );
    expect(find.text('setor 3').hitTestable(), findsOneWidget);
    expect(find.text('linha 40').hitTestable(), findsNothing);

    await tester.drag(find.text('linha 3'), const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(find.text('linha 40').hitTestable(), findsOneWidget);
    expect(find.text('setor 3').hitTestable(), findsOneWidget);
  });

  testWidgets('keeps clear of what the phone has at its edges', (tester) async {
    tester.view.padding = const FakeViewPadding(
      left: 36,
      top: 24,
      right: 36,
      bottom: 20,
    );
    await pumpScreen(
      tester,
      screenOf(
        page: const SafeArea(child: SizedBox.expand(key: ValueKey('page'))),
        aside: const Align(alignment: .topRight, child: Text('setor')),
        action: const SizedBox(key: ValueKey('action'), height: 50),
      ),
      size: lying,
    );

    final column = tester.getRect(find.byType(SideArea));
    final page = tester.getRect(find.byKey(const ValueKey('page')));
    final action = tester.getRect(find.byKey(const ValueKey('action')));
    final aside = tester.getRect(find.text('setor'));
    expect((page.left, page.right), (36, column.left));
    expect((action.right, action.bottom), (915 - 36 - 16, 412 - 20 - 12));
    expect((aside.right, aside.top), (915 - 36 - 16, 24 + 12));
  });

  testWidgets('the color of the bar goes along the whole top of the screen', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 24);
    await pumpScreen(tester, screenOf(paper: AppColors.vermilion), size: lying);

    final inColumn = find.descendant(
      of: find.byType(SideArea),
      matching: find.byWidgetPredicate(
        (it) => it is ColoredBox && it.color == AppColors.vermilion,
      ),
    );
    final column = tester.getRect(find.byType(SideArea));
    expect(
      tester.getRect(inColumn),
      Rect.fromLTWH(column.left, 0, column.width, 24),
    );
  });

  testWidgets('a notice does not cover the action', (tester) async {
    await pumpScreen(
      tester,
      screenOf(
        page: Builder(
          builder: (context) => button(
            'Avisar',
            onPressed: () => showPassingNotice(context, 'Alguém levou A2.'),
          ),
        ),
      ),
      size: lying,
    );
    await tester.tap(find.text('Avisar'));
    await tester.pumpAndSettle();

    final column = tester.getRect(find.byType(SideArea));
    expect(tester.getRect(find.byType(SnackBar)).right, column.left);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('turning the phone keeps the page as it was', (tester) async {
    await pumpScreen(tester, screenOf(page: const TextField()));
    await tester.enterText(find.byType(TextField), 'ROCK10');

    tester.view.physicalSize = lying;
    await tester.pumpAndSettle();

    expect(find.byType(SideArea), findsOneWidget);
    expect(find.text('ROCK10'), findsOneWidget);
    expect(tester.testTextInput.hasAnyClients, isTrue);
  });

  group('one side comes after the other', () {
    Widget screen() => screenOf(
      page: Column(
        children: [button('um'), const SizedBox(height: 260), button('dois')],
      ),
      aside: button('três'),
      action: button('quatro'),
    );

    testWidgets('for who listens', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(tester, screen(), size: lying);

      final heard = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((node) => node.label)
          .where((label) => label.isNotEmpty);
      expect(heard, ['Evento', 'um', 'dois', 'três', 'quatro']);
      semantics.dispose();
    });

    testWidgets('for who has a keyboard', (tester) async {
      await pumpScreen(tester, screen(), size: lying);

      final places = <double>[];
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final focus = FocusManager.instance.primaryFocus;
        places.add(focus?.rect.center.dx ?? 0);
      }
      final column = tester.getRect(find.byType(SideArea)).left;
      expect(
        [for (final place in places) place > column],
        [false, false, false, true, true],
      );
    });
  });
}
