import 'package:flutter/painting.dart';
import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/features/seats/views/seat_colors.dart';

/// Draws a seat around a point, with its mark. The number is up to who has it.
class SeatInk({
  required final double side,

  /// The outline of the free seat. A small one needs it wider, or it is lost.
  required final double line,
}) {
  /// The marks are drawn on a square of 24, like the icons.
  static const _box = 24.0;
  static final _check = Path()
    ..moveTo(5, 12.5)
    ..relativeLineTo(4.8, 4.8)
    ..lineTo(19.5, 7.5);
  static final _cross = Path()
    ..moveTo(6.5, 6.5)
    ..relativeLineTo(11, 11)
    ..moveTo(17.5, 6.5)
    ..relativeLineTo(-11, 11);

  final _fill = Paint();
  final _stroke = Paint()..style = .stroke;
  final _mark = Paint()
    ..style = .stroke
    ..strokeWidth = 3
    ..strokeCap = .round
    ..strokeJoin = .round;

  void draw(Canvas canvas, Offset center, SeatSituation situation) {
    final SeatSituation(:paper, line: outline, :ink) = situation;
    final square = Rect.fromCircle(center: center, radius: side / 2);
    // The corner is the one of DESIGN.md at the size of a finger.
    final corner = Radius.circular(AppRadii.seat.x * side / 40);
    canvas.drawRRect(.fromRectAndRadius(square, corner), _fill..color = paper);
    if (outline != paper) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(square, corner).deflate(line / 2),
        _stroke
          ..color = outline
          ..strokeWidth = line,
      );
    }
    switch (situation) {
      case .free:
        break;
      case .chosen || .kept:
        _drawMark(canvas, center, _check, size: side / 2, color: ink);
      case .held:
        canvas.drawCircle(center, side / 8, _fill..color = ink);
      case .sold:
        _drawMark(canvas, center, _cross, size: side * 0.45, color: ink);
    }
  }

  void _drawMark(
    Canvas canvas,
    Offset center,
    Path mark, {
    required double size,
    required Color color,
  }) {
    canvas
      ..save()
      ..translate(center.dx - size / 2, center.dy - size / 2)
      ..scale(size / _box)
      ..drawPath(mark, _mark..color = color)
      ..restore();
  }
}
