import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';

/// What moves the screen forward, always in sight and close to the thumb.
class const BottomArea({required final Widget child, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: AppColors.card,
      border: Border(top: AppLines.ink),
    ),
    child: ConstrainedBox(
      // Letters at twice the size would leave no room for the rest.
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height / 2,
      ),
      child: PageMargins(
        builder: (context, margins) => SingleChildScrollView(
          padding: margins.copyWith(
            top: AppSpacing.md,
            bottom: AppSpacing.md + MediaQuery.paddingOf(context).bottom,
          ),
          child: child,
        ),
      ),
    ),
  );
}
