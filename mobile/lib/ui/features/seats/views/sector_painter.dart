import 'dart:math';
import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:soldout/ui/features/seats/views/seat_camera.dart';
import 'package:soldout/ui/features/seats/views/seat_colors.dart';
import 'package:soldout/ui/features/seats/views/seat_ink.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing.dart';
import 'package:soldout/ui/features/seats/views/text_stamps.dart';

/// Draws only the seats that the camera sees, and only as much of each one as
/// can be told apart from that far.
class SectorPainter({
  required final SectorDrawing _drawing,
  required final SeatCamera _camera,
  required final TextStamps _numbers,
}) extends CustomPainter {
  this : super(repaint: _camera);

  /// How large a seat has to be on the screen for its number, and its mark, to
  /// be of any use.
  static const _leastForNumber = 24.0;
  static const _leastForMark = 12.0;

  @override
  void paint(Canvas canvas, Size size) {
    final SeatCamera(:scale, :origin) = _camera;
    canvas
      ..clipRect(Offset.zero & size)
      ..scale(scale)
      ..translate(-origin.dx, -origin.dy);
    if (_drawing.side * scale < _leastForMark) {
      paintDots(canvas, _drawing, side: _drawing.side);
    } else {
      _paintSeats(canvas, scale);
    }
  }

  void _paintSeats(Canvas canvas, double scale) {
    final SectorDrawing(:pitch, :side, :rows, :columns) = _drawing;
    final Rect(:left, :top, :right, :bottom) = _camera.view;
    final ink = SeatInk(side: side, line: max(2, 1.5 / scale));
    final hasNumbers = side * scale >= _leastForNumber;
    final lastRow = min(rows, (bottom / pitch).ceil());
    final lastColumn = min(columns, (right / pitch).ceil());
    for (var row = max(0, (top / pitch).floor()); row < lastRow; row++) {
      for (
        var column = max(0, (left / pitch).floor());
        column < lastColumn;
        column++
      ) {
        final it = _drawing.at(row, column);
        if (it == null) continue;
        final center = _drawing.centerOf(row, column);
        ink.draw(canvas, center, it.situation);
        if (hasNumbers && it.situation == .free) {
          _numbers.draw(canvas, center, '${it.seat.number}');
        }
      }
    }
  }

  /// Every seat of the sector, each one a square with a single color.
  static void paintDots(
    Canvas canvas,
    SectorDrawing drawing, {
    required double side,
  }) {
    final paint = Paint()
      ..strokeWidth = side
      ..strokeCap = .square;
    for (final MapEntry(key: situation, value: centers)
        in drawing.dots.entries) {
      canvas.drawRawPoints(
        PointMode.points,
        centers,
        paint..color = situation.dot,
      );
    }
  }

  @override
  bool shouldRepaint(SectorPainter old) =>
      old._drawing != _drawing || old._numbers != _numbers;
}
