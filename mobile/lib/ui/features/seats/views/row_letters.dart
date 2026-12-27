import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/features/seats/views/seat_camera.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing.dart';
import 'package:soldout/ui/features/seats/views/text_stamps.dart';

/// The letters of the rows, at the edge of the map. They go up and down with
/// it, and stay where they are when it goes to the sides.
///
/// The edge is also where the iPhone goes back from: no finger drags the map by
/// mistake there. When the sector is too small to reach it, they go to where
/// the seats are.
class const RowLetters({
  required final SectorDrawing drawing,
  required final SeatCamera camera,
  super.key,
}) extends StatelessWidget {
  static const double _least = 30;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TextStampsBuilder(
      style: AppText.supportOf(context).strong,
      scaler: MediaQuery.textScalerOf(context),
      builder: (_, letters) {
        final widest = drawing.sector.rows
            .map((row) => letters.sizeOf(row.label).width)
            .fold<double>(0, max);
        return RepaintBoundary(
          child: CustomPaint(
            size: Size(max(_least, widest + AppSpacing.md), .infinity),
            painter: _LettersPainter(
              drawing: drawing,
              camera: camera,
              letters: letters,
            ),
          ),
        );
      },
    ),
  );
}

class _LettersPainter({
  required final SectorDrawing _drawing,
  required final SeatCamera _camera,
  required final TextStamps _letters,
}) extends CustomPainter {
  this : super(repaint: _camera);

  /// With the rows too tight for all the letters, one in each so many.
  static const _steps = [2, 5, 10, 20, 50, 100];

  @override
  void paint(Canvas canvas, Size size) {
    final SeatCamera(:scale, :origin, :view) = _camera;
    canvas
      ..translate(max(0, -origin.dx * scale), 0)
      ..clipRect(Offset.zero & size);
    final SectorDrawing(:sector, :pitch, :rows) = _drawing;
    final height = _letters.sizeOf('A').height;
    final fitsAll = pitch * scale >= height;
    final every = fitsAll
        ? 1
        : _steps.firstWhere(
            (step) => step * pitch * scale >= height * 1.5,
            orElse: () => _steps.last,
          );
    for (var row = 0; row < rows; row += every) {
      final y = _drawing.centerOf(row, 0).dy;
      if (y < view.top - pitch || y > view.bottom + pitch) continue;
      final center = (y - origin.dy) * scale;
      _letters.draw(
        canvas,
        Offset(
          size.width / 2,
          // The first row is so thin that the stage would cut its letter.
          row == 0 && !fitsAll ? max(center, height / 2) : center,
        ),
        sector.rows[row].label,
      );
    }
  }

  @override
  bool shouldRepaint(_LettersPainter old) =>
      old._drawing != _drawing || old._letters != _letters;
}
