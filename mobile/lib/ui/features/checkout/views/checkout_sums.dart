import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/features/checkout/view_models/checkout_state.dart';

/// How the total comes to be what it is.
class const CheckoutSums({required final CheckoutState state, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: AppSpacing.sm,
    children: [
      _line('Ingressos', state.tickets),
      if (state.discount case final discount?)
        _line('Cupom ${state.coupon?.code}', discount, isOff: true),
      _line('Taxa de serviço', state.fee),
    ],
  );

  Widget _line(String label, Money? amount, {bool isOff = false}) =>
      MergeSemantics(
        child: Semantics(
          container: true,
          child: Row(
            crossAxisAlignment: .start,
            spacing: AppSpacing.md,
            children: [
              Expanded(child: Text(label)),
              Text(switch (amount) {
                final amount? => '${isOff ? '−' : ''}${amount.words}',
                null => '',
              }),
            ],
          ),
        ),
      );
}
