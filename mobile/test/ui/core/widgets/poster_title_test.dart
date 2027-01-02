import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/poster_lines.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/widgets/poster_title.dart';

import '../../for_everyone.dart';

const _short = 'U2';
const _usual = 'Noite do Rock';
const _marked = 'Maçã Ímpar Ação Única';
const _long = 'Festival de Inverno do Sertão';
const _tooLong =
    'Encontro Internacional de Contadores de Histórias e Repentistas do Sertão';
const List<String> _titles = [_short, _usual, _marked, _long, _tooLong];

Future<void> main() async {
  await goldenTest(
    'the poster of a page',
    fileName: 'poster_page',
    builder: () => GoldenTestGroup(
      columns: _titles.length,
      children: [
        for (final title in _titles)
          _onPaper(
            PosterTitle(title, isPage: true),
            size: const Size(360, 380),
            paper: AppColors.vermilion,
            ink: AppColors.card,
          ),
      ],
    ),
  );

  await goldenTest(
    'the poster of a list',
    fileName: 'poster_list',
    builder: () => GoldenTestGroup(
      columns: _titles.length,
      children: [
        for (final title in _titles)
          _onPaper(
            PosterTitle(title),
            size: const Size(250, 260),
            paper: AppColors.card,
            ink: AppColors.ink,
          ),
      ],
    ),
  );

  const width = 328.0;
  Future<void> pump(WidgetTester tester, Widget poster, {double scale = 1}) =>
      pumpScreen(
        tester,
        Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: poster),
          ),
        ),
        scale: scale,
      );

  List<Rect> linesOf(WidgetTester tester) => [
    for (final line in find.byType(Text).evaluate())
      tester.getRect(find.byElementPredicate((it) => it == line)),
  ];

  for (final title in [_usual, _marked, _long]) {
    testWidgets('on a page, every line of "$title" goes from side to side', (
      tester,
    ) async {
      await pump(tester, PosterTitle(title, isPage: true));

      final lines = linesOf(tester);
      expect(lines.length, inInclusiveRange(2, 3));
      for (final line in lines) {
        expect(line.left, 0);
        expect(line.width, moreOrLessEquals(width, epsilon: 1));
      }
    });
  }

  testWidgets('a short one stops at half of the screen', (tester) async {
    await pump(tester, const PosterTitle(_short, isPage: true));

    final poster = tester.getSize(find.byType(PosterTitle));
    expect(poster.height, inInclusiveRange(200, 320));
    expect(linesOf(tester).single.width, lessThan(width));
  });

  testWidgets('one too long goes small, with all its words', (tester) async {
    await pump(tester, const PosterTitle(_tooLong));

    final words = tester.widget<Text>(find.byType(Text));
    expect(words.data, _tooLong.toUpperCase());
    expect(words.style?.fontSize, PosterLines.smallest);
    expect(words.maxLines, isNull);
  });

  for (final isPage in [true, false]) {
    testWidgets('letters at twice the size change nothing '
        '${isPage ? 'on a page' : 'in a list'}', (tester) async {
      await pump(tester, PosterTitle(_long, isPage: isPage));
      final usual = linesOf(tester);

      await pump(tester, PosterTitle(_long, isPage: isPage), scale: 2);

      expect(linesOf(tester), usual);
    });
  }

  testWidgets('is heard as it was written, and not line by line', (
    tester,
  ) async {
    for (final title in _titles) {
      await pump(tester, PosterTitle(title, isPage: true));

      expect(
        tester.getSemantics(find.byType(Text).first),
        isSemantics(label: title, isHeader: true),
      );
    }
  });

  testWidgets('may be the name of the page, where there is such a thing', (
    tester,
  ) async {
    for (final title in [_usual, _tooLong]) {
      for (final (platform, isPageName, names) in const [
        (TargetPlatform.android, true, true),
        (TargetPlatform.android, false, false),
        (TargetPlatform.iOS, true, false),
      ]) {
        await pumpScreen(
          tester,
          Scaffold(
            body: PosterTitle(title, isPage: true, isPageName: isPageName),
          ),
          platform: platform,
        );

        expect(
          find.semantics.byLabel(title),
          isSemantics(isHeader: true, namesRoute: names),
        );
      }
    }
  });

  testWidgets('spaces in excess do not count', (tester) async {
    await pump(tester, const PosterTitle('  Noite   do Rock ', isPage: true));

    expect(find.text('NOITE DO'), findsOneWidget);
    expect(find.text('ROCK'), findsOneWidget);
  });
}

Widget _onPaper(
  PosterTitle poster, {
  required Size size,
  required Color paper,
  required Color ink,
}) => GoldenTestScenario(
  name: poster.title,
  // The poster only knows its height after its width, and has to be told both.
  constraints: BoxConstraints.tight(size),
  child: Align(
    alignment: Alignment.topLeft,
    child: ColoredBox(
      color: paper,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: ink),
          child: poster,
        ),
      ),
    ),
  ),
);
