import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';

/// Whoever never stood in a line was never asked if the phone may notify. Here
/// there is a reason for it, and it is asked only once.
class const ReminderOffer({
  required final VoidCallback onAccept,
  required final VoidCallback onRefuse,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => AlertNote(
    kind: .info,
    title: 'Quer um lembrete no dia?',
    detail:
        'O celular avisa 3 horas antes de cada evento, com o ingresso a um '
        'toque.',
    actions: [
      ActionButton(
        label: 'Quero',
        icon: .bell,
        kind: .secondary,
        onPressed: onAccept,
      ),
      ActionButton(label: 'Não precisa', kind: .secondary, onPressed: onRefuse),
    ],
  );
}
