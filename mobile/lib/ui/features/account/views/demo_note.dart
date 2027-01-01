import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';

/// Nobody should think that a ticket of the demo opens a door. And whoever
/// wants to see the app with no internet, or from the other side of the door,
/// can do it here.
class const DemoNote({
  required final ValueNotifier<bool> internet,

  /// Null when there is no line to wait for.
  required final VoidCallback? onHurryLines,

  /// Whether the person in the app is the one who works there.
  required final bool isAtGate,
  required final VoidCallback? onChangePerson,
  super.key,
}) extends StatefulWidget {
  @override
  State<DemoNote> createState() => _DemoNoteState();
}

class _DemoNoteState extends State<DemoNote> {
  /// The note was there from the start, but its words changed after a touch.
  var _isNews = false;

  void _turn({required bool isOn}) {
    setState(() => _isNews = true);
    widget.internet.value = isOn;
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.internet,
    builder: (context, hasInternet, _) => AlertNote(
      kind: .info,
      isNews: _isNews,
      title: 'Isto é uma demonstração',
      detail: hasInternet
          ? 'Os eventos, a fila e o Pix são de mentira, e nada do que você '
                'fizer aqui sai do aparelho.'
          : 'Agora ela está sem internet: a lista de eventos é a última que '
                'veio, e os ingressos guardados abrem do mesmo jeito.',
      actions: [
        if (widget.onHurryLines case final onHurryLines? when hasInternet)
          ActionButton(
            label: 'Acelerar a fila',
            kind: .secondary,
            onPressed: onHurryLines,
          ),
        ActionButton(
          label: hasInternet ? 'Cortar a internet' : 'Ligar a internet',
          kind: .secondary,
          onPressed: () => _turn(isOn: !hasInternet),
        ),
        // Nobody comes in without it.
        if (widget.onChangePerson case final onChangePerson? when hasInternet)
          ActionButton(
            label: widget.isAtGate
                ? 'Voltar a comprar'
                : 'Trabalhar na portaria',
            kind: .secondary,
            onPressed: onChangePerson,
          ),
      ],
    ),
  );
}
