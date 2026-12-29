import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/ink_rule.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/features/orders/views/bank_wait.dart';
import 'package:soldout/ui/features/orders/views/order_summary.dart';
import 'package:soldout/ui/features/orders/views/order_words.dart';

/// The person has nothing to do but wait for the bank.
class const OrderWaitPage({
  required final Order order,

  /// "Esperando o banco responder sobre o cartão…"
  required final String words,

  /// Why the last question had no answer.
  required final Failure? failure,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => PageMargins(
    builder: (context, margins) => ListView(
      padding: margins.copyWith(top: AppSpacing.xl, bottom: AppSpacing.xl),
      children: [
        OrderSummary(order: order),
        const SizedBox(height: AppSpacing.lg),
        const InkRule(),
        const SizedBox(height: AppSpacing.lg),
        BankWait(failure?.waitingWords ?? words),
      ],
    ),
  );
}
