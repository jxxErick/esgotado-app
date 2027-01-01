import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/features/gate/view_models/check_in_state.dart';
import 'package:soldout/ui/features/gate/views/answer_mark.dart';
import 'package:soldout/ui/features/gate/views/check_in_words.dart';

/// What to do with who is at the door, to be read at arm's length.
class const GateAnswer({required final Reading reading, super.key})
    extends StatelessWidget {
  static const _markSize = 48.0;

  /// The word is as wide as it can be, and no higher than this.
  static const _wordHeight = 76.0;

  /// A larger letter gives a better measure.
  static const _wordSize = 200.0;

  @override
  Widget build(BuildContext context) {
    final (:answer, :at) = reading;
    final white = AppText.bodyOf(context).copyWith(color: AppColors.card);
    return Column(
      crossAxisAlignment: .stretch,
      spacing: AppSpacing.md,
      children: [
        _word(answer),
        Column(
          crossAxisAlignment: .start,
          children: [
            for (final line in answer.headlines(now: at))
              Text(
                line,
                style: AppText.answerOf(context).copyWith(color: white.color),
              ),
          ],
        ),
        if (answer.needsDocument) _document(context),
        if (answer.details(now: at) case final details when details.isNotEmpty)
          Column(
            crossAxisAlignment: .start,
            spacing: AppSpacing.xs,
            children: [for (final line in details) Text(line, style: white)],
          ),
        Text(
          answer.footWords(at: at),
          style: AppText.supportOf(context).copyWith(color: white.color),
        ),
      ],
    );
  }

  static Color paperOf(CheckIn answer) => switch (answer) {
    ValidCheckIn() => AppColors.green,
    AlreadyUsedCheckIn() || InvalidCheckIn() => AppColors.red,
    UnansweredCheckIn() || DoubtfulCheckIn() => AppColors.amber,
  };

  static AnswerMark _markOf(CheckIn answer) => switch (answer) {
    ValidCheckIn() => .good,
    AlreadyUsedCheckIn() || InvalidCheckIn() => .bad,
    UnansweredCheckIn() || DoubtfulCheckIn() => .unsure,
  };

  static Widget _word(CheckIn answer) => Row(
    spacing: AppSpacing.md,
    children: [
      _markOf(answer).sized(_markSize),
      Flexible(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: _wordHeight),
          child: FittedBox(
            child: Text(
              answer.word.toUpperCase(),
              semanticsLabel: answer.word,
              // It is as large as it can be: the size that the reader chose has
              // no say.
              textScaler: .noScaling,
              style: AppText.poster.copyWith(
                fontSize: _wordSize,
                color: AppColors.card,
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _document(BuildContext context) => Align(
    alignment: .centerStart,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.card,
        borderRadius: .all(AppRadii.md),
      ),
      child: Padding(
        padding: const .symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Text(
          'Meia: confira o documento',
          style: AppText.bodyOf(context).strong
              .copyWith(color: AppColors.amber),
        ),
      ),
    ),
  );
}
