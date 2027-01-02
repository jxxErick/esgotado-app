import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/pix_charge.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/ink_rule.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/features/orders/views/order_summary.dart';
import 'package:soldout/ui/features/orders/views/order_words.dart';
import 'package:soldout/ui/features/orders/views/pix_code.dart';
import 'package:soldout/ui/features/orders/views/pix_on_other_phone.dart';

/// Who buys on the phone pays on the phone: the code to copy comes first.
class const PixPage({
  required final Order order,
  required final PixCharge? pix,

  /// Why the last question had no answer.
  required final Failure? failure,

  /// Not when it is in the column of the action.
  required final bool hasSummary,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => PageMargins(
    builder: (context, margins) => ListView(
      padding: margins.copyWith(top: AppSpacing.xl, bottom: AppSpacing.xl),
      children: [
        Lettering('Pague com Pix', style: AppText.screenTitle, isTitle: true),
        const SizedBox(height: AppSpacing.lg),
        if (hasSummary) ...[
          OrderSummary(order: order),
          const SizedBox(height: AppSpacing.lg),
          const InkRule(),
          const SizedBox(height: AppSpacing.lg),
        ],
        PixCode(pix: pix),
        const SizedBox(height: AppSpacing.lg),
        if (pix case final pix?) ...[
          PixOnOtherPhone(pix: pix),
          const SizedBox(height: AppSpacing.lg),
        ],
        Semantics(
          container: true,
          liveRegion: failure != null,
          child: Text(
            failure?.waitingWords ??
                'Esta tela confirma sozinha quando o banco avisar. Pode sair: '
                    'o pedido fica guardado na barra de baixo.',
            style: AppText.bodyOf(context).copyWith(color: AppColors.inkSoft),
          ),
        ),
      ],
    ),
  );
}
