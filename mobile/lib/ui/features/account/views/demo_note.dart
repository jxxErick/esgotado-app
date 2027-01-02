import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/features/account/views/demo_switches.dart';

/// Nobody should think that a ticket of the demo opens a door. And whoever
/// wants to see the app with no internet, in a rush, or from the other side of
/// the door, can do it here.
class const DemoNote({
  required final DemoSwitches switches,
  required final bool isInLine,

  /// Whether the person in the app is the one who works there.
  required final bool isAtGate,
  super.key,
}) extends StatefulWidget {
  @override
  State<DemoNote> createState() => _DemoNoteState();
}

class _DemoNoteState extends State<DemoNote> {
  /// The note was there from the start, but its words changed after a touch.
  var _isNews = false;

  DemoSwitches get _switches => widget.switches;

  void _turn(ValueNotifier<bool> it) {
    setState(() => _isNews = true);
    it.value = !it.value;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_switches.internet, _switches.crowd]),
    builder: (context, _) => _note(
      hasInternet: _switches.internet.value,
      hasCrowd: _switches.crowd.value,
    ),
  );

  Widget _note({required bool hasInternet, required bool hasCrowd}) =>
      AlertNote(
        kind: .info,
        isNews: _isNews,
        title: 'Isto é uma demonstração',
        detail: switch (hasInternet) {
          false =>
            'Agora ela está sem internet: a lista de eventos é a última que '
                'veio, e os ingressos guardados abrem do mesmo jeito.',
          true when hasCrowd =>
            'Agora tem uma multidão comprando: abra os assentos de um evento, '
                'e em cerca de um minuto não sobra nenhum.',
          true =>
            'Os eventos, a fila e o Pix são de mentira, e nada do que você '
                'fizer aqui sai do aparelho.',
        },
        actions: [
          if (_switches.onHurryLines case final onHurryLines?
              when hasInternet && widget.isInLine)
            _button('Acelerar a fila', onHurryLines),
          // Who is at the gate is not there to buy.
          if (hasInternet && !widget.isAtGate)
            _button(
              hasCrowd ? 'Dispensar a multidão' : 'Chamar uma multidão',
              () => _turn(_switches.crowd),
            ),
          _button(
            hasInternet ? 'Cortar a internet' : 'Ligar a internet',
            () => _turn(_switches.internet),
          ),
          // Nobody comes in without it.
          if (_switches.onChangePerson case final onChangePerson?
              when hasInternet)
            _button(
              widget.isAtGate ? 'Voltar a comprar' : 'Trabalhar na portaria',
              onChangePerson,
            ),
        ],
      );

  static ActionButton _button(String label, VoidCallback onPressed) =>
      ActionButton(label: label, kind: .secondary, onPressed: onPressed);
}
