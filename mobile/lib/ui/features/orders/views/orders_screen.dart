import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/core/widgets/blank_lines.dart';
import 'package:soldout/ui/core/widgets/failure_page.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/sign_in_first.dart';
import 'package:soldout/ui/features/orders/view_models/orders_state.dart';
import 'package:soldout/ui/features/orders/view_models/orders_view_model.dart';
import 'package:soldout/ui/features/orders/views/orders_list.dart';

/// All that the person bought, or was about to.
class const OrdersScreen({
  required final OrdersViewModel viewModel,
  required final VoidCallback onBack,
  required final ValueChanged<Order> onOpen,
  required final VoidCallback onSeeEvents,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AdaptiveBar(title: 'Meus pedidos', onBack: onBack),
    body: Attention(
      onGone: viewModel.pause,
      onBack: viewModel.resume,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          viewModel,
          viewModel.load,
          viewModel.signIn,
        ]),
        builder: (context, _) => switch (viewModel.state) {
          OrdersState(failure: SessionEndedFailure()) => _inMargins(
            _signInFirst(),
          ),
          OrdersState(orders: null, :final failure?) => FailurePage(
            failure: failure,
            isTryingAgain: viewModel.load.isRunning,
            onTryAgain: _tryAgain,
            onSeeEvents: onSeeEvents,
          ),
          OrdersState(orders: null) => _inMargins(
            const BlankLines(
              label: 'Carregando os pedidos',
              widths: [0.6, 0.4, 0.7, 0.4, 0.5, 0.4],
            ),
          ),
          OrdersState(orders: [], failure: null) => _inMargins(_nothing()),
          OrdersState(:final orders?, :final failure) => OrdersList(
            orders: orders,
            now: viewModel.now,
            failure: failure,
            isTryingAgain: viewModel.load.isRunning,
            onRefresh: viewModel.load.execute,
            onOpen: onOpen,
          ),
        },
      ),
    ),
  );

  void _tryAgain() => unawaited(viewModel.load.execute());

  Widget _inMargins(Widget child) => PageMargins(
    builder: (_, margins) => SingleChildScrollView(
      padding: margins.copyWith(top: AppSpacing.lg, bottom: AppSpacing.xl),
      child: child,
    ),
  );

  Widget _nothing() => Column(
    crossAxisAlignment: .stretch,
    spacing: AppSpacing.xl,
    children: [
      Semantics(
        liveRegion: true,
        child: const Text('Você ainda não fez nenhum pedido.'),
      ),
      ActionButton(label: 'Ver eventos', onPressed: onSeeEvents),
    ],
  );

  Widget _signInFirst() => SignInFirst(
    reason: 'Entre para ver os seus pedidos.',
    isSigningIn: viewModel.signIn.isRunning,
    failure: switch (viewModel.signIn.result) {
      Failed(:final failure) => failure,
      _ => null,
    },
    onSignIn: () => unawaited(viewModel.signIn.execute()),
  );
}
