import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/long_wait_note.dart';
import 'package:soldout/ui/core/widgets/wait_builder.dart';

/// Paper with nothing written on it, in the place of the words that did not
/// come yet. Most of the times they come before it is seen.
class const BlankLines({
  /// "Carregando o evento"
  required final String label,

  /// How wide each line is, 1 being all of it.
  required final List<double> widths,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => WaitBuilder(
    isWaiting: true,
    builder: (_, wait) => wait == .none
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: .start,
            spacing: AppSpacing.md,
            children: [
              const SizedBox(height: AppSpacing.xs),
              if (wait == .long) const LongWaitNote(),
              Semantics(label: label, liveRegion: true, child: _paper()),
            ],
          ),
  );

  Widget _paper() => Column(
    crossAxisAlignment: .start,
    spacing: AppSpacing.md,
    children: [
      for (final width in widths)
        FractionallySizedBox(
          widthFactor: width,
          child: const ColoredBox(
            color: AppColors.sand,
            child: SizedBox(height: AppSpacing.xl),
          ),
        ),
    ],
  );
}
