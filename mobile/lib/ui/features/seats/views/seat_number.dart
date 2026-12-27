import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/focus_ring.dart';
import 'package:soldout/ui/features/seats/views/seat_colors.dart';

/// A seat in the list. Unlike the one on the map, it grows with the letters.
class const SeatNumber({
  required final int number,
  required final SeatSituation situation,

  /// The whole name of the seat, for who does not see the row above it.
  required final String label,
  required final VoidCallback onTap,
  super.key,
}) extends StatelessWidget {
  /// Room for three digits and the mark: a choice does not push the neighbors
  /// to under the next finger.
  static const _width = 56.0;
  static const _markSize = 14.0;

  @override
  Widget build(BuildContext context) {
    final scale = AppText.scaleOf(context);
    final height = max(
      AppSizes.fingerOn(Theme.of(context).platform),
      AppSpacing.xxl * scale,
    );
    final isMine = situation == .chosen || situation == .kept;
    return SizedBox(
      width: _width * scale,
      height: height,
      child: Semantics(
        label: '$label, ${situation.words}',
        selected: isMine,
        button: true,
        excludeSemantics: true,
        onTap: onTap,
        child: TextButton(
          onPressed: onTap,
          clipBehavior: Clip.none,
          style: _style(context),
          child: Row(
            mainAxisAlignment: .center,
            spacing: AppSpacing.xs,
            children: [
              if (isMine)
                IconTheme.merge(
                  data: IconThemeData(size: _markSize * scale),
                  child: AdaptiveIcon(.chosen, color: situation.ink),
                ),
              Text('$number'),
            ],
          ),
        ),
      ),
    );
  }

  ButtonStyle _style(BuildContext context) {
    final isTaken = situation == .held || situation == .sold;
    return ButtonStyle(
      animationDuration: AppMotion.touch,
      tapTargetSize: .shrinkWrap,
      minimumSize: const WidgetStatePropertyAll(.zero),
      padding: const WidgetStatePropertyAll(.zero),
      textStyle: WidgetStatePropertyAll(
        AppText.bodyOf(context).strong
            .copyWith(decoration: isTaken ? .lineThrough : null),
      ),
      overlayColor: const WidgetStatePropertyAll(Color(0x00000000)),
      backgroundColor: WidgetStatePropertyAll(situation.paper),
      foregroundColor: WidgetStatePropertyAll(situation.ink),
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: .all(AppRadii.seat)),
      ),
      side: WidgetStatePropertyAll(BorderSide(color: situation.line, width: 2)),
      backgroundBuilder: FocusRing.around,
    );
  }
}

extension on SeatSituation {
  String get words => switch (this) {
    .free => 'livre',
    .chosen => 'sua escolha',
    .kept => 'guardado para você',
    .held => 'reservado',
    .sold => 'vendido',
  };
}
