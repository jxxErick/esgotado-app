import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';

/// There is nothing left to pay for here: why, and what to do now.
class const HoldOverPage({
  required final HoldStatus status,
  required final bool isLoading,
  required final VoidCallback onChooseAgain,

  /// The seats were paid for, on the site for one.
  required final VoidCallback onSeeOrder,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final (title, detail) = switch (status) {
      .expired => (
        'O tempo da reserva acabou',
        'Os assentos voltaram à venda. Se ainda estiverem livres, dá para '
            'reservar de novo.',
      ),
      .released => (
        'Os assentos foram soltos',
        'Eles voltaram à venda. Se ainda estiverem livres, dá para reservar '
            'de novo.',
      ),
      .paid => (
        'Essa reserva já virou um pedido',
        'O pagamento foi aprovado, e os assentos são seus.',
      ),
      .open || .unknown => (
        'A reserva não está mais aberta',
        'Veja no mapa se os assentos continuam livres.',
      ),
    };
    return PageMargins(
      builder: (_, margins) => SingleChildScrollView(
        padding: margins.copyWith(top: AppSpacing.lg, bottom: AppSpacing.xl),
        child: AlertNote(
          kind: status == .paid ? .info : .problem,
          title: title,
          detail: detail,
          actions: [
            if (status == .paid)
              ActionButton(
                label: 'Ver o pedido',
                working: isLoading ? 'Abrindo…' : null,
                onPressed: onSeeOrder,
              )
            else
              ActionButton(
                label: 'Escolher assentos de novo',
                onPressed: onChooseAgain,
              ),
          ],
        ),
      ),
    );
  }
}
