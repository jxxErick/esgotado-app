import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/pix_charge.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';
import 'package:soldout/ui/features/orders/views/bank_wait.dart';

/// The code that the person takes to the app of the bank. Its beginning is
/// enough to know that it is there.
class const PixCode({
  /// Null while the bank makes it.
  required final PixCharge? pix,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: AppSpacing.sm,
    children: [
      ExcludeSemantics(
        child: Text(
          'Pix copia e cola',
          style: AppText.supportOf(context).strong
              .copyWith(color: AppColors.ink),
        ),
      ),
      DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.card,
          border: .fromBorderSide(AppLines.field),
          borderRadius: .all(AppRadii.md),
        ),
        child: SaidOnce(
          news: pix?.code,
          child: Padding(
            padding: const .all(AppSpacing.md),
            child: switch (pix) {
              PixCharge(:final code) => Text(
                code,
                // Nobody can follow a hundred letters by ear.
                semanticsLabel: 'Código Pix copia e cola, pronto para copiar',
                maxLines: 2,
                overflow: .ellipsis,
                style: AppText.codeOf(context),
              ),
              null => const BankWait('Gerando o Pix…'),
            },
          ),
        ),
      ),
    ],
  );
}
