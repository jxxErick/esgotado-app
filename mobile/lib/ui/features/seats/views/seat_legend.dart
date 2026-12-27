import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/features/seats/views/seat_ink.dart';

/// What each color and each mark means.
class const SeatLegend({
  /// With a hold there is no choice to be made: the seats are kept.
  required final bool hasHold,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.xs,
    children: [
      const _Key(.free, 'Livre'),
      if (hasHold)
        const _Key(.kept, 'Guardado para você')
      else
        const _Key(.chosen, 'Sua escolha'),
      const _Key(.held, 'Reservado'),
      const _Key(.sold, 'Vendido'),
    ],
  );
}

class const _Key(final SeatSituation situation, final String word)
    extends StatelessWidget {
  static const _side = 16.0;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: .min,
    spacing: AppSpacing.xs,
    children: [
      CustomPaint(size: const .square(_side), painter: _KeyPainter(situation)),
      Flexible(child: Text(word, style: AppText.supportOf(context))),
    ],
  );
}

class const _KeyPainter(final SeatSituation _situation) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => SeatInk(
    side: size.shortestSide,
    line: 2,
  ).draw(canvas, size.center(.zero), _situation);

  @override
  bool shouldRepaint(_KeyPainter old) => old._situation != _situation;
}
