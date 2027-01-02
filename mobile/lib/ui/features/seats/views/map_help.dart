import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/features/seats/views/seat_camera.dart';
import 'package:soldout/ui/features/seats/views/seat_legend.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing.dart';
import 'package:soldout/ui/features/seats/views/sector_miniature.dart';

/// What helps to read the map, in a column beside it: what each color means,
/// and the whole sector for who sees only a piece of it.
class const MapHelp({
  required final bool hasHold,
  required final SectorDrawing? drawing,
  required final SeatCamera camera,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: AppSpacing.md,
    children: [
      SeatLegend(hasHold: hasHold),
      SectorMiniature(drawing: drawing, camera: camera, isInColumn: true),
    ],
  );
}
