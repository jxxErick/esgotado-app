import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';

import 'for_everyone.dart';
import 'readable_text.dart';

void main() {
  Future<Evaluation> evaluate(WidgetTester tester, Widget words) async {
    await pumpScreen(tester, Scaffold(body: Center(child: words)));
    return await const ReadableText().evaluate(tester);
  }

  testWidgets('the ink and the deep red are readable on paper', (tester) async {
    for (final color in [
      AppColors.ink,
      AppColors.inkSoft,
      AppColors.vermilionDeep,
    ]) {
      final words = Text('a tela da aba', style: TextStyle(color: color));
      expect((await evaluate(tester, words)).passed, isTrue, reason: '$color');
    }
  });

  testWidgets('the red of the posters is only for large letters', (
    tester,
  ) async {
    const red = TextStyle(color: AppColors.vermilion);

    final small = await evaluate(tester, const Text('Ver', style: red));
    expect(small.passed, isFalse);
    expect(small.reason, contains('"Ver" should have a contrast of 4.5'));

    final large = Text('Ver', style: red.copyWith(fontSize: 24));
    expect((await evaluate(tester, large)).passed, isTrue);
  });

  testWidgets('the lettering counts, even if it is almost all ink', (
    tester,
  ) async {
    Lettering lettering(Color color) => Lettering(
      'Noite do Rock',
      style: AppText.poster.copyWith(color: color),
    );

    expect((await evaluate(tester, lettering(AppColors.ink))).passed, isTrue);
    expect((await evaluate(tester, lettering(AppColors.sand))).passed, isFalse);
  });

  testWidgets('one bad word in the middle is found', (tester) async {
    const words = Text.rich(
      TextSpan(
        text: 'a partir de ',
        children: [
          TextSpan(
            text: r'R$ 120,00',
            style: TextStyle(color: AppColors.ruleSoft),
          ),
        ],
      ),
    );

    expect((await evaluate(tester, words)).passed, isFalse);
  });

  testWidgets('an icon needs less than a word', (tester) async {
    const icon = Icon(Icons.search, color: AppColors.vermilion);

    expect((await evaluate(tester, icon)).passed, isTrue);
  });

  testWidgets('what has the color of the paper is not readable', (
    tester,
  ) async {
    const words = Text('invisível', style: TextStyle(color: AppColors.paper));

    expect((await evaluate(tester, words)).passed, isFalse);
  });
}
