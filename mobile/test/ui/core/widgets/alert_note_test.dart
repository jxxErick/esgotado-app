import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';

import '../../for_everyone.dart';
import '../../on_both_phones.dart';

Future<void> main() async {
  void touch() {}
  final offline = AlertNote(
    kind: .offline,
    title: 'Sem internet',
    detail:
        'Os eventos precisam de conexão para mostrar os lugares livres de '
        'agora. Seus ingressos abrem do mesmo jeito.',
    actions: [
      ActionButton(label: 'Ver ingressos', onPressed: touch),
      ActionButton(label: 'Tentar de novo', kind: .secondary, onPressed: touch),
    ],
  );
  final problem = AlertNote(
    kind: .problem,
    title: 'Muita gente ao mesmo tempo',
    detail: 'Tente de novo em alguns segundos.',
    actions: [
      ActionButton(label: 'Tentar de novo', kind: .secondary, onPressed: touch),
    ],
  );
  const info = AlertNote(
    kind: .info,
    title: 'Isto é uma demonstração',
    detail: 'Os eventos são de mentira.',
  );

  await goldenTest(
    'the notes',
    fileName: 'alert_note',
    // The buttons ask how much room there is, so the height comes from here.
    constraints: const BoxConstraints(maxWidth: 900),
    builder: () => onBothPhones({
      'no internet': offline,
      'a problem': problem,
      'good to know': info,
      'larger letters': MediaQuery.withClampedTextScaling(
        minScaleFactor: 1.5,
        child: offline,
      ),
    }, height: 420),
  );

  testWidgets('news are said by themselves', (tester) async {
    for (final (note, isNews) in [(offline, true), (info, false)]) {
      await pumpScreen(tester, Scaffold(body: note));

      expect(
        tester.getSemantics(find.text(note.title)),
        isSemantics(isLiveRegion: isNews),
        reason: note.title,
      );
    }
  });
}
