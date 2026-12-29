import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/adaptive_spinner.dart';

/// Something that is up to the bank. It ends by itself.
class const BankWait(final String words, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: Row(
      spacing: AppSpacing.md,
      children: [
        const AdaptiveSpinner(),
        Expanded(child: Text(words)),
      ],
    ),
  );
}
