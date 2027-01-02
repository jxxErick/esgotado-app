import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/countdown.dart';
import 'package:soldout/ui/features/waiting_room/views/waiting_room_words.dart';

/// The hour of the turn, which is easier to keep in mind than how long is left.
class const TurnHour({
  required final PlaceInLine place,

  /// The hour of the server.
  required final DateTime Function() now,

  /// What there is to do until then. So close to the turn, nothing.
  required final Widget meanwhile,
  super.key,
}) extends StatelessWidget {
  static const _hourSize = 62.0;

  @override
  Widget build(BuildContext context) => Countdown(
    until: place.turnAt,
    now: now,
    builder: (context, left) => Column(
      mainAxisAlignment: .center,
      crossAxisAlignment: .stretch,
      spacing: AppSpacing.md,
      children: [
        _hour(context, left),
        if (place.isNearAt(now()))
          Text(
            'Falta pouco. Fique por aqui.',
            style: AppText.bodyOf(context).strong,
          )
        else
          meanwhile,
      ],
    ),
  );

  Widget _hour(BuildContext context, Duration left) {
    final hour = place.turnAt.hourWords;
    const words = Text('Sua vez, por volta das');
    final away = Text(left.awayWords, style: AppText.supportOf(context));
    final number = Text(
      hour,
      style: AppText.poster.copyWith(fontSize: _hourSize, height: 1),
      textScaler: .noScaling,
    );
    return Semantics(
      container: true,
      label: 'Sua vez, por volta das $hour, ${left.awayWords}',
      excludeSemantics: true,
      child: AppText.isLargeOf(context)
          ? Column(crossAxisAlignment: .start, children: [words, number, away])
          : Row(
              spacing: AppSpacing.md,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    children: [words, away],
                  ),
                ),
                number,
              ],
            ),
    );
  }
}
