import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/ticket_half.dart';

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
            TicketHalf(
              color: stubColor,
              tear: .up,
              hasDashes: true,
              isPressed: isPressed,
              child: stub,
            ),
            TicketHalf(
              color: bodyColor,
              tear: .down,
              isPressed: isPressed,
              child: body,
            ),
          ],
        )
      : Stack(
          // Beside a taller one, the paper grows with its place.
          fit: .passthrough,
          children: [
            Positioned(
              top: 0,
              right: 0,
              bottom: 0,
              width: AppSizes.stub,
              child: TicketHalf(
                color: stubColor,
                tear: .left,
                isLarge: false,
                hasDashes: true,
                isPressed: isPressed,
                child: stub,
              ),
            ),
            Padding(
              padding: const .only(right: AppSizes.stub),
              child: SizedBox(
                width: .infinity,
                child: TicketHalf(
                  color: bodyColor,
                  tear: .right,
                  isLarge: false,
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
              child: TicketHalf(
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
      TicketHalf(color: bodyColor, tear: .down, child: body),
    ],
  );
}

/// The poster on top of a page: the page itself is the half that tears off.
class const PosterPaper({required final Widget child, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      TicketHalf(color: .vermilion, tear: .down, hasDashes: true, child: child);
}
