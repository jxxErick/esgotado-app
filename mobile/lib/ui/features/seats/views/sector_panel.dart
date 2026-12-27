import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/ui/features/seats/views/row_letters.dart';
import 'package:soldout/ui/features/seats/views/seat_camera.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing.dart';
import 'package:soldout/ui/features/seats/views/sector_map.dart';
import 'package:soldout/ui/features/seats/views/stage_strip.dart';

/// The map with what does not leave with it: the stage and the letters.
class const SectorPanel({
  required final SectorDrawing drawing,
  required final SeatCamera camera,
  required final ValueChanged<Seat> onTouch,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      const StageStrip(),
      Expanded(
        child: Row(
          crossAxisAlignment: .stretch,
          children: [
            RowLetters(drawing: drawing, camera: camera),
            Expanded(
              child: SectorMap(
                drawing: drawing,
                camera: camera,
                onTouch: onTouch,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
