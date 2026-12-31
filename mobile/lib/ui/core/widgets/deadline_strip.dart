import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/duration_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/countdown.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';

/// The time that runs, always at the same place: right below the title, from
/// side to side. Never two of them on a screen.
class const DeadlineStrip({
  /// "Assentos guardados por", with the time coming after it.
  required final String label,
  required final DateTime until,

  /// The hour of the server.
  required final DateTime Function() now,

  /// "Seu passe venceu", in the place of it all. Where there is none, the strip
  /// goes away by then.
  final String? labelAtEnd,
  super.key,
}) extends StatelessWidget {
  static const _height = 44.0;
  static const _clockSize = 23.0;
  static const _lastMinute = Duration(minutes: 1);

  @override
  Widget build(BuildContext context) => Countdown(
    until: until,
    now: now,
    builder: (context, left) {
      final end = left == Duration.zero ? labelAtEnd : null;
      return SaidOnce(
        news: end ?? left.warning,
        child: Semantics(
          label: end ?? '$label ${left.aboutWords}',
          excludeSemantics: true,
          child: ColoredBox(
            color: AppColors.ink,
            child: PageMargins(
              builder: (context, margins) => ConstrainedBox(
                constraints: const BoxConstraints(minHeight: _height),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: .stretch,
                    children: [
                      Expanded(child: _words(context, margins, end ?? label)),
                      if (end == null) _clock(context, margins, left),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _words(BuildContext context, EdgeInsets margins, String words) =>
      Padding(
        padding: .only(
          left: margins.left,
          top: AppSpacing.sm,
          bottom: AppSpacing.sm,
        ),
        child: Align(
          alignment: .centerLeft,
          child: Text(
            words,
            style: AppText.supportOf(context).strong
                .copyWith(color: AppColors.card),
          ),
        ),
      );

  /// The last minute does not need to be read: it is of another color.
  Widget _clock(BuildContext context, EdgeInsets margins, Duration left) =>
      ColoredBox(
        color: left <= _lastMinute ? AppColors.vermilion : AppColors.ink,
        child: Padding(
          padding: .only(left: AppSpacing.lg, right: margins.right),
          child: Center(
            widthFactor: 1,
            child: Text(
              left.clockWords,
              style: AppText.clock.copyWith(
                fontSize: _clockSize,
                color: AppColors.card,
              ),
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.3),
            ),
          ),
        ),
      );
}
