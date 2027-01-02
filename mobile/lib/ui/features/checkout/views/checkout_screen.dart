import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/seat_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_scaffold.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/ask_to_release.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/core/widgets/blank_lines.dart';
import 'package:soldout/ui/core/widgets/deadline_strip.dart';
import 'package:soldout/ui/core/widgets/failure_page.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/core/widgets/sign_in_first.dart';
import 'package:soldout/ui/features/checkout/view_models/checkout_view_model.dart';
import 'package:soldout/ui/features/checkout/views/checkout_action.dart';
import 'package:soldout/ui/features/checkout/views/checkout_page.dart';
import 'package:soldout/ui/features/checkout/views/hold_over_page.dart';

/// Where the person sees what they are about to pay, and closes the order with
/// nothing to type.
class const CheckoutScreen({
  required final CheckoutViewModel viewModel,
  required final VoidCallback onBack,
  required final VoidCallback onSeeEvents,

  /// The seats are kept no more, for whatever reason.
  required final ValueChanged<Hold> onChooseAgain,
  required final ValueChanged<Order> onOrdered,
  super.key,
}) extends StatefulWidget {
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  CheckoutViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_onNews);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onNews);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Attention(
    onGone: _viewModel.pause,
    onBack: _viewModel.resume,
    child: ListenableBuilder(
      listenable: Listenable.merge([
        _viewModel,
        _viewModel.load,
        _viewModel.signIn,
        _viewModel.applyCoupon,
        _viewModel.submit,
        _viewModel.release,
      ]),
      builder: (context, _) => _screen(
        isBeside:
            _viewModel.state.failure == null &&
            (_viewModel.state.hold?.isOpen ?? true) &&
            AppSizes.hasActionBeside(MediaQuery.sizeOf(context)),
      ),
    ),
  );

  Widget _screen({required bool isBeside}) {
    final page = _page(hasSums: !isBeside);
    return ActionScaffold(
      bar: AdaptiveBar(title: 'Pagamento', onBack: widget.onBack),
      page: switch (_viewModel.state.hold) {
        final hold? when hold.isOpen => Column(
          children: [
            _timeLeft(hold),
            Expanded(child: page),
          ],
        ),
        _ => page,
      },
      isBeside: isBeside,
      action: switch (_viewModel.state.hold) {
        Hold(isOpen: true) when _viewModel.state.failure == null =>
          CheckoutAction(viewModel: _viewModel, hasSums: isBeside),
        _ => null,
      },
    );
  }

  Widget _timeLeft(Hold hold) => DeadlineStrip(
    label: hold.seats.length == 1
        ? 'Assento guardado por'
        : 'Assentos guardados por',
    until: hold.expiresAt,
    now: () => _viewModel.now,
  );

  Widget _page({required bool hasSums}) =>
      switch ((_viewModel.state.failure, _viewModel.state.hold)) {
        (SessionEndedFailure(), _) => _inMargins(_signInFirst()),
        (final failure?, _) => FailurePage(
          failure: failure,
          isTryingAgain: _viewModel.load.isRunning,
          onTryAgain: () => unawaited(_viewModel.load.execute()),
          onSeeEvents: widget.onSeeEvents,
        ),
        (null, final hold?) when hold.isOpen => CheckoutPage(
          viewModel: _viewModel,
          hold: hold,
          onRelease: () => unawaited(_release(hold)),
          hasSums: hasSums,
        ),
        (null, final hold?) => HoldOverPage(
          status: hold.status,
          isLoading: _viewModel.load.isRunning,
          onChooseAgain: () => widget.onChooseAgain(hold),
          onSeeOrder: () => unawaited(_viewModel.load.execute()),
        ),
        (null, null) => _inMargins(
          const BlankLines(
            label: 'Carregando a reserva',
            widths: [1, 0.6, 1, 0.6, 1],
          ),
        ),
      };

  Widget _inMargins(Widget child) => PageMargins(
    builder: (_, margins) => SingleChildScrollView(
      padding: margins.copyWith(top: AppSpacing.lg),
      child: child,
    ),
  );

  Widget _signInFirst() => SignInFirst(
    reason: 'Entre para ver os assentos guardados para você.',
    isSigningIn: _viewModel.signIn.isRunning,
    failure: switch (_viewModel.signIn.result) {
      Failed(:final failure) => failure,
      _ => null,
    },
    onSignIn: () => unawaited(_viewModel.signIn.execute()),
  );

  void _onNews() {
    if (_viewModel.state.order case final order?) {
      _viewModel.removeListener(_onNews);
      return widget.onOrdered(order);
    }
    if (_viewModel.state.refusal case final refusal?) {
      _viewModel.refusalShown();
      showPassingNotice(context, switch (refusal) {
        // An order with no answer has a place of its own on the screen.
        NoAnswerFailure() =>
          'O servidor não respondeu. Toque em Soltar de novo.',
        _ => refusal.sentence,
      });
    }
  }

  Future<void> _release(Hold hold) async {
    final isSure = await askToRelease(context, hold, sector: null);
    if (!isSure || !mounted) return;
    await _viewModel.release.execute();
    if (!mounted) return;
    if (_viewModel.release.result case Ok(value: HoldStatus.released)) {
      showPassingNotice(context, hold.seats.backOnSaleWordsIn(null));
      widget.onChooseAgain(hold);
    }
  }
}
