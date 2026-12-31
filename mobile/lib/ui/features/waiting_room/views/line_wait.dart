import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/adaptive_spinner.dart';
import 'package:soldout/ui/core/widgets/long_wait_note.dart';
import 'package:soldout/ui/core/widgets/wait_builder.dart';

/// In the place of the number, until the server says which one it is.
class const LineWait({
  /// Or only looking for a place that the person has already.
  required final bool isJoining,
  super.key,
}) extends StatelessWidget {
  /// About what the number takes, for little to move when it comes.
  static const _height = 220.0;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: _height),
    child: WaitBuilder(
      isWaiting: true,
      builder: (_, wait) => Column(
        mainAxisAlignment: .center,
        crossAxisAlignment: .stretch,
        spacing: AppSpacing.md,
        children: [
          Semantics(
            container: true,
            liveRegion: true,
            child: Row(
              spacing: AppSpacing.md,
              children: [
                const AdaptiveSpinner(),
                Expanded(
                  child: Text(
                    isJoining
                        ? 'Entrando na fila…'
                        : 'Procurando o seu lugar na fila…',
                  ),
                ),
              ],
            ),
          ),
          if (wait == .long) const LongWaitNote(),
        ],
      ),
    ),
  );
}
