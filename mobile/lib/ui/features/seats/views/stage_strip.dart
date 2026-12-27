import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';

/// Says to which side the stage is. It stays while the map goes by.
class const StageStrip({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const .symmetric(
      horizontal: AppSpacing.xl,
      vertical: AppSpacing.xs,
    ),
    child: CustomPaint(
      painter: const _StagePainter(),
      child: Padding(
        padding: const .only(top: AppSpacing.xs, bottom: AppSpacing.sm),
        child: Center(
          child: Lettering(
            'Palco',
            style: AppText.badge.copyWith(
              color: AppColors.inkSoft,
              letterSpacing: 3,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Flat against the wall, and round to the side of the rows.
class const _StagePainter() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final foot = Radius.elliptical(size.width / 2, size.height);
    canvas.drawRRect(
      .fromRectAndCorners(
        Offset.zero & size,
        bottomLeft: foot,
        bottomRight: foot,
      ),
      Paint()..color = AppColors.sand,
    );
  }

  @override
  bool shouldRepaint(_StagePainter old) => false;
}
