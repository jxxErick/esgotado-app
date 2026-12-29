import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/features/orders/views/order_words.dart';

/// What the person is buying, and for how much.
class const OrderSummary({required final Order order, super.key})
    extends StatelessWidget {
  static const _totalSize = 30.0;

  @override
  Widget build(BuildContext context) {
    final what = Column(
      crossAxisAlignment: .start,
      children: [
        Text(order.eventTitle, style: AppText.bodyOf(context).strong),
        Text(order.seats.words, style: AppText.supportOf(context)),
      ],
    );
    final total = Text(
      order.total.words,
      style: AppText.clock.copyWith(fontSize: _totalSize),
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
    );
    return MergeSemantics(
      child: Semantics(
        container: true,
        child: AppText.isLargeOf(context)
            ? Column(
                crossAxisAlignment: .start,
                spacing: AppSpacing.sm,
                children: [what, total],
              )
            : Row(
                crossAxisAlignment: .baseline,
                textBaseline: .alphabetic,
                spacing: AppSpacing.md,
                children: [
                  Expanded(child: what),
                  total,
                ],
              ),
      ),
    );
  }
}
