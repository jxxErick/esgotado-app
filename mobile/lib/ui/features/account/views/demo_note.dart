import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';

/// Nobody should think that a ticket of the demo opens a door.
class const DemoNote({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const AlertNote(
    kind: .info,
    title: 'Isto é uma demonstração',
    detail:
        'Os eventos, a fila e o Pix são de mentira, e nada do que você fizer '
        'aqui sai do aparelho.',
  );
}
