import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';

/// What each half is printed on, and the inks that can be read there.
enum TicketColor(
  final Color paper,

  /// The same paper under a finger.
  final Color pressed,
  final Color words,
  final Color dashes,
) {
  white(AppColors.card, AppColors.sand, AppColors.ink, AppColors.fieldLine),
  vermilion(
    AppColors.vermilion,
    AppColors.vermilionDeep,
    AppColors.card,
    AppColors.vermilionDashes,
  ),
  black(AppColors.ink, AppColors.ink, AppColors.card, AppColors.fieldLine),

  /// The place of a ticket that is still coming.
  blank(AppColors.sand, AppColors.sand, AppColors.sand, AppColors.ruleSoft),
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

  /// There is a finger on it.
  final bool isPressed = false,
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
            _Half(
              color: stubColor,
              tear: .up,
              hasDashes: true,
              isPressed: isPressed,
              child: stub,
            ),
            _Half(
              color: bodyColor,
              tear: .down,
              isPressed: isPressed,
              child: body,
            ),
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
                hasDashes: true,
                isPressed: isPressed,
                child: stub,
              ),
            ),
            Padding(
              padding: const .only(right: AppSizes.stub),
              child: SizedBox(
                width: .infinity,
                child: _Half(
                  color: bodyColor,
                  tear: .right,
                  isPressed: isPressed,
                  child: body,
                ),
              ),
            ),
          ],
        );
}

/// A large ticket whose stub comes off as [tearing] goes from 0 to 1. The place
/// where it falls is always there, so nothing around it moves.
class const TearingTicket({
  required final Animation<double> tearing,
  required final Widget body,
  required final Widget stub,
  final TicketColor bodyColor = .vermilion,
  final TicketColor stubColor = .white,
  super.key,
}) extends StatelessWidget {
  static const _opening = 2.0;
  static const _fall = 9.0;
  static const double _turn = -2.2 * pi / 180;

  /// First the paper gives way, and then it falls.
  static const _givesWay = Interval(0, 0.25, curve: Curves.easeOut);
  static const _falls = Interval(0.25, 1, curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) => Column(
    verticalDirection: .up,
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    children: [
      AnimatedBuilder(
        animation: tearing,
        child: stub,
        builder: (_, stub) {
          final open = _givesWay.transform(tearing.value);
          final fallen = _falls.transform(tearing.value);
          final gap = _opening * open + (_fall - _opening) * fallen;
          return Transform.translate(
            offset: Offset(0, gap - _fall),
            child: Transform.rotate(
              angle: _turn * fallen,
              child: _Half(
                color: stubColor,
                tear: .up,
                hasDashes: tearing.value == 0,
                child: stub ?? const SizedBox.shrink(),
              ),
            ),
          );
        },
      ),
      const SizedBox(height: _fall),
      _Half(color: bodyColor, tear: .down, child: body),
    ],
  );
}

/// The poster on top of a page: the page itself is the half that tears off.
class const PosterPaper({required final Widget child, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      _Half(color: .vermilion, tear: .down, hasDashes: true, child: child);
}

class const _Half({
  required final TicketColor color,

  /// The side that touches the other half.
  required final AxisDirection tear,
  required final Widget child,

  /// The line to tear along is drawn on one of the halves only.
  final bool hasDashes = false,
  final bool isPressed = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Color?>(
    tween: ColorTween(end: isPressed ? color.pressed : color.paper),
    duration: AppMotion.touch,
    builder: (_, paper, child) => CustomPaint(
      painter: _HalfPainter(
        color: color,
        paper: paper ?? color.paper,
        tear: tear,
        hasDashes: hasDashes,
      ),
      child: child,
    ),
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

  /// The color of now: between that of the paper and that of the finger.
  required final Color paper,
  required final AxisDirection tear,
  required final bool hasDashes,
}) extends CustomPainter {
  static const _dash = 6.0;
  static const _gap = 4.0;
  static const _dashMargin = 18.0;

  bool get _isLarge => axisDirectionToAxis(tear) == .vertical;
  double get _hole => _isLarge ? 12 : 10;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = _outline(size);
    final shape = Path.from(outline)..close();
    final ink = Paint()..color = paper;
    canvas.drawPath(shape, ink);
    if (!_isLarge && color != .blank) _paintOutline(canvas, outline, shape);
    if (hasDashes) {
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

  /// A strip along the tear, [margin] away from both ends of it. It goes
  /// [from] a distance of the tear [to] another, into the paper.
  Rect _strip(
    Size size, {
    required double margin,
    required double from,
    required double to,
  }) {
    final Size(:width, :height) = size;
    return switch (tear) {
      .up => .fromLTRB(margin, from, width - margin, to),
      .down => .fromLTRB(margin, height - to, width - margin, height - from),
      .left => .fromLTRB(from, margin, to, height - margin),
      .right => .fromLTRB(width - to, margin, width - from, height - margin),
    };
  }

  void _paintOutline(Canvas canvas, Path outline, Path shape) => canvas
    ..save()
    ..clipPath(shape)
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
      color != old.color ||
      paper != old.paper ||
      tear != old.tear ||
      hasDashes != old.hasDashes;
}
