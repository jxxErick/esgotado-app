import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/gate_post.dart';
import 'package:soldout/ui/features/gate/view_models/check_in_state.dart';
import 'package:soldout/ui/features/gate/views/answer_area.dart';

import '../../../../fakes/some_check_ins.dart';
import '../../../../fakes/some_readings.dart';
import '../../../for_everyone.dart';
import '../../../listening_reader.dart';
import '../../../on_both_phones.dart';

Future<void> main() async {
  final before = CheckInState(
    post: GatePost(event: aCheckInEvent(), gate: 'Portão B'),
  );
  final checking = before.copyWith(isChecking: true);
  CheckInState after(String reading) =>
      before.copyWith(last: someReadings[reading]);

  Widget areaOf(CheckInState state) => Scaffold(body: AnswerArea(state: state));

  /// On a screen where the state may change.
  Future<ValueNotifier<CheckInState>> show(
    WidgetTester tester,
    CheckInState first,
  ) async {
    final state = ValueNotifier(first);
    addTearDown(state.dispose);
    await pumpScreen(
      tester,
      ValueListenableBuilder(
        valueListenable: state,
        builder: (_, now, _) => areaOf(now),
      ),
    );
    return state;
  }

  group('for everyone:', () {
    testForEveryone('before the first one', () => areaOf(before));
    testForEveryone('the wait', isMoving: true, () => areaOf(checking));
    for (final name in someReadings.keys) {
      testForEveryone(name, () => areaOf(after(name)));
    }
  });

  await goldenTest(
    'what a ticket is worth',
    fileName: 'answer_area',
    // A moment after the wait has been noticed.
    pumpBeforeTest: (tester) => tester.pump(const Duration(milliseconds: 400)),
    builder: () => onBothPhones(width: 360, height: 340, {
      'before': areaOf(before),
      'the wait': areaOf(checking),
      for (final name in someReadings.keys) name: areaOf(after(name)),
    }),
  );

  testWidgets('the phone says what to do, and then each answer', (
    tester,
  ) async {
    final state = await show(tester, before);
    final reader = ListeningReader(tester);
    expect(reader.heard(), ['Aponte a câmera para o QR do ingresso.']);

    state.value = checking;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(reader.heard(), ['Conferindo…']);

    state.value = after('valid, a half');
    await tester.pumpAndSettle();
    expect(reader.heard().single.split('\n'), [
      'Válido',
      'Cadeira Inferior',
      'Fileira C, assento 8',
      'Meia: confira o documento',
      'Lido às 20:15:32. Aponte para o próximo.',
    ]);
  });

  testWidgets('a wait that nobody notices is not worth a word', (tester) async {
    final state = await show(tester, before);

    state.value = checking;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(Text), findsNothing);
  });

  testWidgets('an answer comes up, and is gone at once', (tester) async {
    final word = find.text('VÁLIDO');
    final state = await show(tester, before);

    state.value = after('valid');
    await tester.pump();
    final start = tester.getTopLeft(word).dy;
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(word).dy, lessThan(start));

    state.value = checking;
    await tester.pump();
    expect(word, findsNothing);
  });

  testWidgets('with no movement for who does not want it', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final state = await show(tester, before);

    state.value = after('valid');
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
  });
}
