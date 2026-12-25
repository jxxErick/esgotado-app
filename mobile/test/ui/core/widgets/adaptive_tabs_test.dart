import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/widgets/adaptive_tabs.dart';

import '../../for_everyone.dart';

void main() {
  const tabs = <AppTab>[
    (icon: .events, label: 'Eventos'),
    (icon: .tickets, label: 'Ingressos'),
    (icon: .account, label: 'Conta'),
  ];

  Widget opening(int tab, {ValueChanged<int>? onSelected}) => AdaptiveTabs(
    tabs: tabs,
    current: tab,
    onSelected: onSelected ?? (_) {},
    child: const Scaffold(body: Text('a tela da aba')),
  );

  for (final (index, tab) in tabs.indexed) {
    testForEveryone('on ${tab.label}', () => opening(index));
  }

  testWidgets('each phone has its own bar', (tester) async {
    await pumpScreen(tester, opening(0));
    expect(find.byType(NavigationBar), findsOneWidget);

    await pumpScreen(tester, opening(0), platform: .iOS);
    expect(find.byType(CupertinoTabBar), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('beside the rail, the screen has no notch to dodge', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(left: 44);
    await pumpScreen(tester, opening(0), size: const Size(800, 360));

    final screen = tester.element(find.text('a tela da aba'));
    expect(MediaQuery.paddingOf(screen).left, 0);
    expect(tester.getRect(find.text('Eventos')).left, greaterThan(44));
  });

  testWidgets('a rail that does not fit rolls', (tester) async {
    final touched = <int>[];
    await pumpScreen(
      tester,
      opening(0, onSelected: touched.add),
      size: const Size(640, 200),
      scale: 2,
    );

    await tester.ensureVisible(find.text('Conta'));
    await tester.tap(find.text('Conta'));

    expect(touched, [2]);
  });

  for (final platform in const <TargetPlatform>[.android, .iOS]) {
    testWidgets('the names on the bar of ${platform.name} grow only to 130%', (
      tester,
    ) async {
      await pumpScreen(tester, opening(0), platform: platform, scale: 2);

      final name = tester.renderObject<RenderParagraph>(find.text('Eventos'));
      expect(name.textScaler.scale(10), 13);
    });

    testWidgets('a wide ${platform.name} has a rail instead', (tester) async {
      await pumpScreen(
        tester,
        opening(0),
        platform: platform,
        size: const Size(600, 400),
      );

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(CupertinoTabBar), findsNothing);
    });

    for (final (place, size) in const [
      ('bar', Size(360, 640)),
      ('rail', Size(800, 360)),
    ]) {
      testWidgets('the $place of ${platform.name} tells which was touched', (
        tester,
      ) async {
        final touched = <int>[];
        await pumpScreen(
          tester,
          opening(0, onSelected: touched.add),
          platform: platform,
          size: size,
        );

        await tester.tap(find.text('Conta'));
        await tester.tap(find.text('Eventos'));

        expect(touched, [2, 0]);
      });

      testWidgets('the $place of ${platform.name} says which is open', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await pumpScreen(tester, opening(1), platform: platform, size: size);

        for (final (index, (icon: _, :label)) in tabs.indexed) {
          final node = tester.getSemantics(find.text(label));
          expect(
            node.flagsCollection.isSelected.toBoolOrNull(),
            index == 1,
            reason: label,
          );
          expect('${node.label} ${node.hint}', contains('${index + 1} de 3'));
        }
        semantics.dispose();
      });

      testWidgets('the open one is not told by the color alone, on the $place '
          'of ${platform.name}', (tester) async {
        await pumpScreen(tester, opening(1), platform: platform, size: size);

        TextStyle? styleOf(String label) =>
            tester.renderObject<RenderParagraph>(find.text(label)).text.style;

        expect(
          styleOf('Ingressos')?.color,
          platform == .iOS ? AppColors.vermilionDeep : AppColors.ink,
        );
        expect(styleOf('Conta')?.color, AppColors.inkSoft);
      });
    }
  }
}
