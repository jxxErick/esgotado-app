import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/adaptive_confirm.dart';

import '../../for_everyone.dart';
import '../../on_both_phones.dart';

Future<void> main() async {
  await goldenTest(
    'the question',
    fileName: 'adaptive_confirm',
    builder: () => onBothPhones(
      {
        'the question': const ConfirmDialog(
          title: 'Soltar os assentos?',
          detail: 'C7 e C8 voltam à venda, e outra pessoa pode pegar.',
          yes: 'Soltar',
          no: 'Ficar com eles',
        ),
      },
      width: 360,
      height: 260,
    ),
  );

  testForEveryone('the question', _Asking.new);

  late List<bool> answers;
  Future<void> ask(WidgetTester tester, TargetPlatform platform) async {
    answers = [];
    await pumpScreen(
      tester,
      _Asking(onAnswer: answers.add),
      platform: platform,
    );
    expect(answers, isEmpty);
  }

  for (final platform in const <TargetPlatform>[.android, .iOS]) {
    testWidgets('waits for an answer on ${platform.name}', (tester) async {
      for (final (words, isSure) in [
        ('Soltar', true),
        ('Ficar com eles', false),
      ]) {
        await ask(tester, platform);

        await tester.tap(find.text(words));
        await tester.pumpAndSettle();

        expect(answers, [isSure]);
        expect(find.text('Soltar os assentos?'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('to go back is to say no', (tester) async {
    await ask(tester, .android);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(answers, [false]);
  });

  testWidgets('and so is a touch outside, where the system has it', (
    tester,
  ) async {
    await ask(tester, .android);
    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();
    expect(answers, [false]);

    await tester.pumpWidget(const SizedBox());
    await ask(tester, .iOS);
    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();
    expect(answers, isEmpty);
  });
}

/// Asks as soon as it is on the screen.
class const _Asking({final ValueChanged<bool>? onAnswer, super.key})
    extends StatefulWidget {
  @override
  State<_Asking> createState() => _AskingState();
}

class _AskingState extends State<_Asking> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final isSure = await confirmFirst(
        context,
        title: 'Soltar os assentos?',
        detail: 'C7 e C8 voltam à venda, e outra pessoa pode pegar.',
        yes: 'Soltar',
        no: 'Ficar com eles',
      );
      widget.onAnswer?.call(isSure);
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}
