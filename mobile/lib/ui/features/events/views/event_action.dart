import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/ui/core/date_words.dart';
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

  /// What the person left halfway here comes before anything new.
  required final PendingItem? pending,
  required final ValueChanged<PendingItem> onContinue,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final (label, support, act) = switch (pending) {
      // With the last seat gone, the pass opens nothing.
      PendingItem(kind: .pass) when situation != .hasLine => _newOrder(),
      final pending? => _halfway(pending),
      null => _newOrder(),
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

  (String, String, VoidCallback?) _newOrder() => switch (situation) {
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

  (String, String, VoidCallback) _halfway(PendingItem pending) {
    final hour = pending.expiresAt.hourWords;
    final label = switch (pending.kind) {
      .hold || .pix || .card => 'Continuar o pagamento',
      .pass => 'Escolher assentos',
      .line => 'Ver meu lugar',
    };
    final support = switch (pending.kind) {
      .hold when pending.seatCount == 1 => 'Guardado até as $hour',
      .hold => 'Guardados até as $hour',
      .pix => 'O Pix vence às $hour',
      .card => 'O banco está conferindo o cartão',
      .pass => 'Seu passe vale até as $hour',
      .line => 'Sua vez por volta das $hour',
    };
    return (label, support, () => onContinue(pending));
  }
}
