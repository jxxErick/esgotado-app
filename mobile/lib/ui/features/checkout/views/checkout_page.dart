import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/payment_method.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/ink_rule.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/link_button.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/two_way_choice.dart';
import 'package:soldout/ui/features/checkout/view_models/checkout_view_model.dart';
import 'package:soldout/ui/features/checkout/views/checkout_sums.dart';
import 'package:soldout/ui/features/checkout/views/coupon_area.dart';
import 'package:soldout/ui/features/checkout/views/ticket_choice.dart';

/// Everything comes chosen already: the person only changes what is not so.
class const CheckoutPage({
  required final CheckoutViewModel viewModel,
  required final Hold hold,
  required final VoidCallback onRelease,

  /// Not when they are in the column of the action.
  required final bool hasSums,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => PageMargins(
    builder: (context, margins) => ListView(
      padding: margins.copyWith(top: AppSpacing.lg, bottom: AppSpacing.xl),
      children: [
        ..._tickets(context),
        const SizedBox(height: AppSpacing.lg),
        const InkRule(),
        const SizedBox(height: AppSpacing.lg),
        ..._payment(context),
        const SizedBox(height: AppSpacing.lg),
        _coupon(),
        if (hasSums) ...[
          const SizedBox(height: AppSpacing.lg),
          const InkRule(),
          const SizedBox(height: AppSpacing.lg),
          CheckoutSums(state: viewModel.state),
        ],
        if (!viewModel.isLocked || viewModel.release.isRunning) ...[
          const SizedBox(height: AppSpacing.xl),
          _release(),
        ],
      ],
    ),
  );

  Iterable<Widget> _tickets(BuildContext context) => [
    for (final seat in hold.seats) ...[
      TicketChoice(
        seat: seat,
        type: viewModel.state.typeOf(seat.id),
        total: viewModel.state.totalOf(seat.id),
        hasHalf: viewModel.state.hasHalfOf(seat.id),
        onChosen: viewModel.isLocked
            ? null
            : (type) => viewModel.chooseType(seat.id, type),
      ),
      if (seat != hold.seats.last) const SizedBox(height: AppSpacing.lg),
    ],
    if (viewModel.state.hasHalf) ...[
      const SizedBox(height: AppSpacing.sm),
      Text(
        'Na meia, leve o documento: a portaria confere.',
        style: AppText.supportOf(context),
      ),
    ],
  ];

  Iterable<Widget> _payment(BuildContext context) => [
    Lettering('Como você paga', style: AppText.section, isTitle: true),
    const SizedBox(height: AppSpacing.sm),
    TwoWayChoice<PaymentMethod>(
      first: (value: .pix, label: 'Pix'),
      second: (value: .card, label: 'Cartão'),
      chosen: viewModel.state.method,
      onChosen: viewModel.isLocked ? null : viewModel.chooseMethod,
    ),
    if (viewModel.state.method == .card) ...[
      const SizedBox(height: AppSpacing.sm),
      Text(
        'O cartão é simulado: o banco responde em instantes.',
        style: AppText.supportOf(context),
      ),
    ],
  ];

  Widget _coupon() => CouponArea(
    coupon: viewModel.state.coupon,
    typed: viewModel.state.typedCoupon,
    refusal: viewModel.state.couponRefusal,
    isChecking: viewModel.applyCoupon.isRunning,
    isLocked: viewModel.isLocked,
    onTyped: viewModel.typeCoupon,
    onApply: () => unawaited(viewModel.applyCoupon.execute()),
    onRemove: viewModel.removeCoupon,
  );

  Widget _release() => Center(
    child: LinkButton(
      label: hold.seats.length == 1 ? 'Soltar o assento' : 'Soltar os assentos',
      working: viewModel.release.isRunning ? 'Soltando…' : null,
      onPressed: onRelease,
    ),
  );
}
