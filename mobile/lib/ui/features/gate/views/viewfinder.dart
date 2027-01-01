import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';

/// Four corners in the middle of what the camera sees, to put the QR in.
class const Viewfinder({required final Widget child, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ClipRect(
    child: CustomPaint(
      foregroundPainter: const _CornersPainter(),
      child: child,
    ),
  );
}

class const _CornersPainter() extends CustomPainter {
  /// Of the shortest side of the picture.
  static const _share = .7;
  static const _most = 320.0;

  /// Of each corner, and how thick it is.
  static const _arm = 40.0;
  static const _weight = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    final side = min(size.shortestSide * _share, _most);
    final frame = Rect.fromCircle(center: size.center(.zero), radius: side / 2);
    final arm = min(_arm, side / 3);
    final pen = Paint()
      ..color = AppColors.card
      ..style = .stroke
      ..strokeWidth = _weight;
    for (final (corner, across, down) in [
      (frame.topLeft, arm, arm),
      (frame.topRight, -arm, arm),
      (frame.bottomLeft, arm, -arm),
      (frame.bottomRight, -arm, -arm),
    ]) {
      canvas.drawPath(
        Path()..addPolygon([
          corner.translate(across, 0),
          corner,
          corner.translate(0, down),
        ], false),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_CornersPainter oldDelegate) => false;
}
