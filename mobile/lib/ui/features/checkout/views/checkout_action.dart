import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/ink_rule.dart';
import 'package:soldout/ui/core/widgets/long_wait_note.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';
import 'package:soldout/ui/core/widgets/wait_builder.dart';
import 'package:soldout/ui/features/checkout/view_models/checkout_view_model.dart';
import 'package:soldout/ui/features/checkout/views/checkout_sums.dart';

/// What is going to be paid, and the way to it, always in sight.
class const CheckoutAction({
  required final CheckoutViewModel viewModel,

  /// Where there is room, what the total is made of comes right above it. Where
  /// there is not, it is at the end of the page.
  required final bool hasSums,
  super.key,
}) extends StatelessWidget {
  static const _totalSize = 30.0;

  /// From the touch until the page of the order comes.
  bool get _isClosing =>
      viewModel.submit.isRunning || viewModel.state.order != null;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: AppSpacing.md,
    children: [
      if (viewModel.state.isInDoubt && !_isClosing)
        const AlertNote(
          kind: .offline,
          title: 'O servidor não respondeu',
          detail:
              'O pedido pode já ter sido fechado com estas escolhas. Toque '
              'em Fechar pedido de novo: não sai cobrado duas vezes.',
        ),
      if (hasSums) ...[CheckoutSums(state: viewModel.state), const InkRule()],
      _total(context),
      WaitBuilder(
        isWaiting: _isClosing && !viewModel.state.isSigningIn,
        builder: (_, wait) =>
            wait == .long ? const LongWaitNote() : const SizedBox.shrink(),
      ),
      ActionButton(
        label: 'Fechar pedido',
        working: switch (viewModel.state.isSigningIn) {
          true => 'Entrando…',
          false when _isClosing => 'Fechando…',
          false => null,
        },
        onPressed: _canClose
            ? () => unawaited(viewModel.submit.execute())
            : null,
      ),
    ],
  );

  /// Nobody closes an order without seeing what it costs.
  bool get _canClose =>
      viewModel.state.total != null &&
      !viewModel.applyCoupon.isRunning &&
      !viewModel.release.isRunning;

  Widget _total(BuildContext context) => MergeSemantics(
    child: SaidOnce(
      // Each choice changes it, and who made the choice may not see it change.
      news: (viewModel.state.types, viewModel.state.coupon),
      child: Row(
        crossAxisAlignment: .baseline,
        textBaseline: .alphabetic,
        spacing: AppSpacing.md,
        children: [
          Expanded(child: Text('Total', style: AppText.bodyOf(context).strong)),
          Text(
            viewModel.state.total?.words ?? '',
            style: AppText.clock.copyWith(fontSize: _totalSize),
            textScaler: MediaQuery.textScalerOf(context)
                .clamp(maxScaleFactor: 1.3),
          ),
        ],
      ),
    ),
  );
}
