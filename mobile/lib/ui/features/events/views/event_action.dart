import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/bottom_area.dart';

/// The only thing to do on the page. It changes with the situation.
class const EventAction({
  required final EventSituation situation,
  required final int maxSeatsPerOrder,
  required final VoidCallback onChooseSeats,
  required final VoidCallback onJoinLine,

  /// The person is at the login, on the way to the line.
  required final bool isSigningIn,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final (label, support, act) = switch (situation) {
      .open => (
        'Escolher assentos',
        'Até $maxSeatsPerOrder por pedido',
        onChooseSeats,
      ),
      .hasLine => (
        'Entrar na fila',
        'Você escolhe os assentos na sua vez.',
        onJoinLine,
      ),
      .soldOut => (
        'Esgotado',
        'Se alguém desistir, o lugar volta a aparecer aqui.',
        null,
      ),
      .over => ('Vendas encerradas', 'Este evento já começou.', null),
    };
    return BottomArea(
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: AppSpacing.sm,
        children: [
          ActionButton(
            label: label,
            working: isSigningIn ? 'Entrando…' : null,
            onPressed: act,
          ),
          Semantics(
            // Someone may take the last seat while the person reads the page.
            liveRegion: true,
            child: Text(
              support,
              style: AppText.supportOf(context),
              textAlign: .center,
            ),
          ),
        ],
      ),
    );
  }
}
