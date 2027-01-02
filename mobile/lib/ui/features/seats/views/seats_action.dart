import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/seat_view.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/link_button.dart';
import 'package:soldout/ui/features/seats/view_models/seats_view_model.dart';
import 'package:soldout/ui/features/seats/views/choice_words.dart';
import 'package:soldout/ui/features/seats/views/seat_legend.dart';
import 'package:soldout/ui/features/seats/views/seat_view_link.dart';

/// What the person chose, or has already, and what to do about it.
class const SeatsAction({
  required final SeatsViewModel viewModel,
  required final EventSituation situation,
  required final SeatView view,

  /// The connection fell, and nobody knows how the seats are now.
  required final bool isDown,

  /// The whole sector, for who sees only a piece of it on the map. Null when it
  /// has a place of its own, with the legend.
  required final Widget? miniature,
  required final ValueChanged<SeatView> onShow,
  required final ValueChanged<Hold> onPay,
  required final ValueChanged<Hold> onRelease,
  required final VoidCallback onJoinLine,
  required final VoidCallback onSeePlace,
  super.key,
}) extends StatelessWidget {
  /// With less room than this, the other way to see the seats goes below the
  /// words.
  static const _sideBySide = 240.0;

  /// The seats that are kept, until the person asks to change them for others.
  Hold? get _hold => viewModel.swap.isRunning ? null : viewModel.state.hold;

  @override
  Widget build(BuildContext context) {
    final legend = view == .map && miniature != null
        ? SeatLegend(hasHold: viewModel.state.hold != null)
        : null;
    // There is not enough room for everything: what matters the most is first.
    final isLarge = AppText.isLargeOf(context);
    return Column(
      crossAxisAlignment: .stretch,
      spacing: AppSpacing.md,
      children: [
        if (!isLarge) ?legend,
        _choice(context),
        ..._actions(),
        if (isLarge) ?legend,
      ],
    );
  }

  Widget _choice(BuildContext context) {
    final words = ChoiceWords(
      state: viewModel.state,
      situation: situation,
      hold: _hold,
    );
    final otherWay = SeatViewLink(view: view, onShow: onShow);
    final column = Column(
      crossAxisAlignment: .start,
      children: [words, otherWay],
    );
    if (miniature case final miniature? when view == .map) {
      return Row(
        spacing: AppSpacing.md,
        children: [
          miniature,
          Expanded(child: column),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, room) =>
          room.maxWidth < _sideBySide * AppText.scaleOf(context)
          ? column
          : Row(
              spacing: AppSpacing.md,
              children: [
                Expanded(child: words),
                otherWay,
              ],
            ),
    );
  }

  List<Widget> _actions() {
    final working = viewModel.state.isSigningIn ? 'Entrando…' : null;
    if (_hold case final hold?) {
      final isReleasing = viewModel.release.isRunning;
      return [
        ActionButton(
          label: 'Continuar o pagamento',
          onPressed: isReleasing ? null : () => onPay(hold),
        ),
        if (!viewModel.state.isOrdered)
          Center(
            child: LinkButton(
              label: hold.seats.length == 1
                  ? 'Soltar o assento'
                  : 'Soltar os assentos',
              working: isReleasing ? working ?? 'Soltando…' : null,
              onPressed: () => onRelease(hold),
            ),
          ),
      ];
    }
    return [
      switch (situation) {
        .open => _reserve(working),
        .hasLine when viewModel.state.spot is PlaceInLine => ActionButton(
          label: 'Ver meu lugar',
          onPressed: onSeePlace,
        ),
        .hasLine => ActionButton(
          label: viewModel.state.hasLostTurnAt(viewModel.now)
              ? 'Entrar na fila de novo'
              : 'Entrar na fila',
          working: working,
          onPressed: onJoinLine,
        ),
        .soldOut => const ActionButton(label: 'Esgotado', onPressed: null),
        .over => const ActionButton(
          label: 'Vendas encerradas',
          onPressed: null,
        ),
      },
    ];
  }

  Widget _reserve(String? working) {
    final count = viewModel.state.chosen.length;
    final isKnown = viewModel.state.seats.map != null;
    final isReserving = viewModel.reserve.isRunning || viewModel.swap.isRunning;
    return ActionButton(
      label: switch (count) {
        0 => 'Reservar assentos',
        1 => 'Reservar 1 assento',
        _ => 'Reservar $count assentos',
      },
      working: isReserving ? working ?? 'Reservando…' : null,
      missing: isDown && count > 0
          ? 'Dá para reservar assim que a conexão voltar.'
          : null,
      onPressed: count == 0 || isDown || !isKnown
          ? null
          : () => unawaited(viewModel.reserve.execute()),
    );
  }
}
