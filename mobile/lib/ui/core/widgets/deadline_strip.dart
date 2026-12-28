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
  super.key,
}) extends StatelessWidget {
  static const _height = 44.0;
  static const _clockSize = 23.0;

  /// When whoever cannot see the clock is told of it.
  static const _warnings = [Duration(minutes: 1), Duration(minutes: 5)];

  @override
  Widget build(BuildContext context) => Countdown(
    until: until,
    now: now,
    builder: (context, left) => SaidOnce(
      news: _warnings.where((warning) => left <= warning).firstOrNull,
      child: Semantics(
        label: '$label ${left.aboutWords}',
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
                    Expanded(child: _words(context, margins)),
                    _clock(context, margins, left),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _words(BuildContext context, EdgeInsets margins) => Padding(
    padding: .only(
      left: margins.left,
      top: AppSpacing.sm,
      bottom: AppSpacing.sm,
    ),
    child: Align(
      alignment: .centerLeft,
      child: Text(
        label,
        style: AppText.supportOf(context).strong
            .copyWith(color: AppColors.card),
      ),
    ),
  );

  /// The last minute does not need to be read: it is of another color.
  Widget _clock(BuildContext context, EdgeInsets margins, Duration left) =>
      ColoredBox(
        color: left <= _warnings.first ? AppColors.vermilion : AppColors.ink,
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
