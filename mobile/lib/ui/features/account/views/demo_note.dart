import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';

/// Nobody should think that a ticket of the demo opens a door. And whoever
/// wants to see the app with no internet can take it away here.
class const DemoNote({required final ValueNotifier<bool> internet, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: internet,
    builder: (context, hasInternet, _) => AlertNote(
      kind: .info,
      isNews: !hasInternet,
      title: 'Isto é uma demonstração',
      detail: hasInternet
          ? 'Os eventos, a fila e o Pix são de mentira, e nada do que você '
                'fizer aqui sai do aparelho.'
          : 'Agora ela está sem internet: a lista de eventos é a última que '
                'veio, e os ingressos guardados abrem do mesmo jeito.',
      actions: [
        ActionButton(
          label: hasInternet ? 'Cortar a internet' : 'Ligar a internet',
          kind: .secondary,
          onPressed: () => internet.value = !hasInternet,
        ),
      ],
    ),
  );
}
