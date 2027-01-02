import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/pix_charge.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_scaffold.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/core/widgets/blank_lines.dart';
import 'package:soldout/ui/core/widgets/deadline_strip.dart';
import 'package:soldout/ui/core/widgets/failure_page.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/sign_in_first.dart';
import 'package:soldout/ui/features/orders/view_models/order_state.dart';
import 'package:soldout/ui/features/orders/view_models/order_view_model.dart';
import 'package:soldout/ui/features/orders/views/order_over_page.dart';
import 'package:soldout/ui/features/orders/views/order_summary.dart';
import 'package:soldout/ui/features/orders/views/order_wait_page.dart';
import 'package:soldout/ui/features/orders/views/paid_page.dart';
import 'package:soldout/ui/features/orders/views/pix_action.dart';
import 'package:soldout/ui/features/orders/views/pix_page.dart';

/// Where the person pays, and hears that it went well.
class const OrderScreen({
  required final OrderViewModel viewModel,
  required final VoidCallback onBack,
  required final VoidCallback onSeeEvents,
  required final ValueChanged<Order> onChooseAgain,
  required final ValueChanged<PixCharge> onOpenBank,
  required final VoidCallback onSeeTickets,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Attention(
    onGone: viewModel.pause,
    onBack: viewModel.resume,
    child: ListenableBuilder(
      listenable: Listenable.merge([
        viewModel,
        viewModel.load,
        viewModel.signIn,
      ]),
      builder: (context, _) => _screen(
        isBeside:
            _isPayingPix &&
            AppSizes.hasActionBeside(MediaQuery.sizeOf(context)),
      ),
    ),
  );

  Widget _screen({required bool isBeside}) {
    final order = viewModel.state.order;
    final page = _page(hasSummary: !isBeside);
    return ActionScaffold(
      bar: AdaptiveBar(title: 'Pedido', onBack: onBack, isEnd: _isPaid),
      page: order == null || !_isRunning
          ? page
          : Column(
              children: [
                DeadlineStrip(
                  label: order.method == .pix
                      ? 'O Pix vence em'
                      : 'Assentos guardados por',
                  until: order.expiresAt,
                  now: () => viewModel.now,
                ),
                Expanded(child: page),
              ],
            ),
      isBeside: isBeside,
      aside: order == null ? null : OrderSummary(order: order),
      action: _isPayingPix
          ? PixAction(pix: viewModel.state.pix, onOpenBank: onOpenBank)
          : null,
    );
  }

  /// There is still time to pay.
  bool get _isRunning =>
      viewModel.state.wall == null &&
      viewModel.state.isAwaitingPayment &&
      !viewModel.state.isPastDue;

  bool get _isPayingPix => _isRunning && viewModel.state.order?.method == .pix;

  bool get _isPaid =>
      viewModel.state.wall == null &&
      viewModel.state.order?.status == .confirmed;

  Widget _page({required bool hasSummary}) => switch (viewModel.state) {
    OrderState(wall: SessionEndedFailure()) => _inMargins(_signInFirst()),
    OrderState(wall: final failure?) => FailurePage(
      failure: failure,
      isTryingAgain: viewModel.load.isRunning,
      onTryAgain: () => unawaited(viewModel.load.execute()),
      onSeeEvents: onSeeEvents,
    ),
    OrderState(order: null) => _inMargins(
      const BlankLines(label: 'Carregando o pedido', widths: [0.7, 1, 0.4, 1]),
    ),
    OrderState(:final order?, :final pix, :final failure) =>
      switch (order.status) {
        .awaitingPayment when !_isRunning => OrderWaitPage(
          order: order,
          words: 'O prazo acabou. Conferindo se o pagamento chegou a tempo…',
          failure: failure,
        ),
        .awaitingPayment when order.method == .pix => PixPage(
          order: order,
          pix: pix,
          failure: failure,
          hasSummary: hasSummary,
        ),
        .awaitingPayment => OrderWaitPage(
          order: order,
          words: order.method == .card
              ? 'Esperando o banco responder sobre o cartão…'
              : 'Esperando o banco responder…',
          failure: failure,
        ),
        .confirmed => PaidPage(
          order: order,
          now: viewModel.now,
          isNews: viewModel.state.wasPaidHere,
          hasTickets: viewModel.state.hasTickets,
          onSeeTickets: onSeeTickets,
        ),
        _ => OrderOverPage(
          order: order,
          onChooseAgain: () => onChooseAgain(order),
        ),
      },
  };

  Widget _inMargins(Widget child) => PageMargins(
    builder: (_, margins) => SingleChildScrollView(
      padding: margins.copyWith(top: AppSpacing.lg),
      child: child,
    ),
  );

  Widget _signInFirst() => SignInFirst(
    reason: 'Entre para ver o seu pedido.',
    isSigningIn: viewModel.signIn.isRunning,
    failure: switch (viewModel.signIn.result) {
      Failed(:final failure) => failure,
      _ => null,
    },
    onSignIn: () => unawaited(viewModel.signIn.execute()),
  );
}
