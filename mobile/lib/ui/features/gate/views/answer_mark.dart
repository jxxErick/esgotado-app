import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';

/// The answer for who does not tell one color from another. It is as heavy as
/// the letters beside it.
enum AnswerMark {
  good([
    [Offset(.08, .56), Offset(.37, .83), Offset(.92, .24)],
  ]),
  bad([
    [Offset(.16, .16), Offset(.84, .84)],
    [Offset(.84, .16), Offset(.16, .84)],
  ]),
  unsure([
    [Offset(.5, .1), Offset(.5, .58)],
    [Offset(.5, .88), Offset(.5, .88)],
  ]);

  new(this._strokes);

  /// Inside of a square with sides of 1.
  final List<List<Offset>> _strokes;

  Widget sized(double side) => CustomPaint(
    size: .square(side),
    painter: _MarkPainter(mark: this),
  );
}

class const _MarkPainter({required final AnswerMark mark})
    extends CustomPainter {
  static const _weight = .17;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = AppColors.card
      ..style = .stroke
      ..strokeWidth = size.width * _weight
      ..strokeCap = .round
      ..strokeJoin = .round;
    for (final stroke in mark._strokes) {
      canvas.drawPath(
        Path()..addPolygon([
          for (final Offset(:dx, :dy) in stroke)
            Offset(dx * size.width, dy * size.height),
        ], false),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => mark != oldDelegate.mark;
}
