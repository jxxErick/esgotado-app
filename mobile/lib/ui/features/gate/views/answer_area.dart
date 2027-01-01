import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_spinner.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';
import 'package:soldout/ui/core/widgets/wait_builder.dart';
import 'package:soldout/ui/features/gate/view_models/check_in_state.dart';
import 'package:soldout/ui/features/gate/views/gate_answer.dart';

/// Half of the screen is for the answer, from the start: the other half never
/// moves, and neither does the place to hold the next phone.
class const AnswerArea({required final CheckInState state, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ClipRect(
    child: ColoredBox(
      color: AppColors.ink,
      child: switch (state.last) {
        final reading? => _Arriving(
          key: ValueKey(reading.at),
          child: ColoredBox(
            color: GateAnswer.paperOf(reading.answer),
            child: _roll(
              context,
              news: reading,
              child: GateAnswer(reading: reading),
            ),
          ),
        ),
        null => WaitBuilder(
          isWaiting: state.isChecking,
          builder: (context, wait) => _roll(
            context,
            // A short wait is not worth a word.
            news: state.isChecking && wait == .none ? null : state.isChecking,
            child: _before(context, wait),
          ),
        ),
      },
    ),
  );

  /// With large letters, or on a phone that is lying down, it may not all fit.
  Widget _roll(
    BuildContext context, {
    required Object? news,
    required Widget child,
  }) {
    final EdgeInsets(:right, :bottom) = MediaQuery.paddingOf(context);
    return SizedBox.expand(
      child: SingleChildScrollView(
        primary: false,
        padding:
            const EdgeInsets.all(AppSpacing.lg) +
            .only(right: right, bottom: bottom),
        child: SaidOnce(news: news, isSaidAtFirst: true, child: child),
      ),
    );
  }

  Widget _before(BuildContext context, Wait wait) => DefaultTextStyle.merge(
    style: AppText.answerOf(context).copyWith(color: AppColors.card),
    child: switch (wait) {
      _ when !state.isChecking => const Text(
        'Aponte a câmera para o QR do ingresso.',
      ),
      .none => const SizedBox(width: .infinity),
      _ => const Row(
        spacing: AppSpacing.md,
        children: [
          AdaptiveSpinner(),
          Flexible(child: Text('Conferindo…')),
        ],
      ),
    },
  );
}

/// Comes up over what was there. It does not go the same way: it is just gone
/// when there is another ticket, for nobody to go in with the answer of who
/// came before.
class const _Arriving({required final Widget child, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: const Offset(0, 1), end: Offset.zero),
    duration: MediaQuery.disableAnimationsOf(context)
        ? .zero
        : AppMotion.change,
    curve: Curves.easeOut,
    builder: (_, place, paper) =>
        FractionalTranslation(translation: place, child: paper),
    child: child,
  );
}
