import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';

/// What each half is printed on, and the inks that can be read there.
enum TicketColor(final Color paper, final Color words, final Color dashes) {
  white(AppColors.card, AppColors.ink, AppColors.fieldLine),
  vermilion(AppColors.vermilion, AppColors.card, AppColors.vermilionDashes),
  black(AppColors.ink, AppColors.card, AppColors.fieldLine),
}

/// A ticket: two halves of paper, half a hole on each side of the line where
/// the stub tears off.
///
/// In a list it tears sideways and has an outline. On a full screen it
/// [tearsDown], larger, and stands out by its color.
class const TicketPaper({
  required final Widget body,
  required final Widget stub,
  final TicketColor bodyColor = .white,
  final TicketColor stubColor = .vermilion,
  final bool tearsDown = false,
  super.key,
}) extends StatelessWidget {
  // The stub is always painted first: it goes a little under the body, so that
  // nothing shows through the seam.
  @override
  Widget build(BuildContext context) => tearsDown
      ? Column(
          verticalDirection: .up,
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            _Half(color: stubColor, tear: .up, isStub: true, child: stub),
            _Half(color: bodyColor, tear: .down, child: body),
          ],
        )
      : Stack(
          children: [
            Positioned(
              top: 0,
              right: 0,
              bottom: 0,
              width: AppSizes.stub,
              child: _Half(
                color: stubColor,
                tear: .left,
                isStub: true,
                child: stub,
              ),
            ),
            Padding(
              padding: const .only(right: AppSizes.stub),
              child: SizedBox(
                width: .infinity,
                child: _Half(color: bodyColor, tear: .right, child: body),
              ),
            ),
          ],
        );
}

class const _Half({
  required final TicketColor color,

  /// The side that touches the other half.
  required final AxisDirection tear,
  required final Widget child,
  final bool isStub = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _HalfPainter(color: color, tear: tear, isStub: isStub),
    child: DefaultTextStyle.merge(
      style: TextStyle(color: color.words),
      child: IconTheme.merge(
        data: IconThemeData(color: color.words),
        child: child,
      ),
    ),
  );
}

class const _HalfPainter({
  required final TicketColor color,
  required final AxisDirection tear,
  required final bool isStub,
}) extends CustomPainter {
  static const _dash = 6.0;
  static const _gap = 4.0;
  static const _dashMargin = 18.0;

  bool get _isLarge => axisDirectionToAxis(tear) == .vertical;
  double get _hole => _isLarge ? 12 : 10;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = _outline(size);
    final paper = Path.from(outline)..close();
    final ink = Paint()..color = color.paper;
    canvas.drawPath(paper, ink);
    if (!_isLarge) _paintOutline(canvas, outline, paper);
    if (isStub) {
      canvas.drawRect(_strip(size, margin: _hole, from: -1, to: 1), ink);
      _paintDashes(canvas, _strip(size, margin: _dashMargin, from: 0, to: 2));
    }
  }

  /// Around the paper, from one end of the tear to the other.
  Path _outline(Size size) {
    const right = Offset(1, 0);
    const down = Offset(0, 1);
    final corners = [
      (size.topLeft(.zero), -down, right),
      (size.topRight(.zero), right, down),
      (size.bottomRight(.zero), down, -right),
      (size.bottomLeft(.zero), -right, -down),
    ];
    final first = switch (tear) {
      .left => 0,
      .up => 1,
      .right => 2,
      .down => 3,
    };
    final path = Path();
    for (var i = 0; i < corners.length; i++) {
      final (corner, arriving, leaving) = corners[(first + i) % corners.length];
      final isHole = i == 0 || i == corners.length - 1;
      final radius = isHole ? Radius.circular(_hole) : AppRadii.md;
      final start = corner - arriving * radius.x;
      final end = corner + leaving * radius.x;
      if (i == 0) {
        path.moveTo(start.dx, start.dy);
      } else {
        path.lineTo(start.dx, start.dy);
      }
      path.arcToPoint(end, radius: radius, clockwise: !isHole);
    }
    return path;
  }

  /// A strip along the tear, [margin] away from both ends of it.
  Rect _strip(
    Size size, {
    required double margin,
    required double from,
    required double to,
  }) => _isLarge
      ? .fromLTRB(margin, from, size.width - margin, to)
      : .fromLTRB(from, margin, to, size.height - margin);

  void _paintOutline(Canvas canvas, Path outline, Path paper) => canvas
    ..save()
    ..clipPath(paper)
    ..drawPath(
      outline,
      Paint()
        ..style = .stroke
        ..color = AppLines.ink.color
        // Half of the stroke falls outside the paper, and is clipped away.
        ..strokeWidth = AppLines.ink.width * 2,
    )
    ..restore();

  void _paintDashes(Canvas canvas, Rect line) {
    final count = (line.longestSide + _gap) ~/ (_dash + _gap);
    if (count < 2) return;
    // The gaps stretch a little, for the line to start and end with a dash.
    final step = (line.longestSide - _dash) / (count - 1);
    final ink = Paint()..color = color.dashes;
    for (var i = 0; i < count; i++) {
      final start =
          line.topLeft + (_isLarge ? Offset(i * step, 0) : Offset(0, i * step));
      canvas.drawRect(
        start & (_isLarge ? Size(_dash, line.height) : Size(line.width, _dash)),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_HalfPainter old) =>
      color != old.color || tear != old.tear || isStub != old.isStub;
}
