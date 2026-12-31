import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/ui/core/duration_words.dart';
import 'package:soldout/ui/core/place_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';

/// A black strip from side to side, and all of it is a button.
class const PendingStrip({
  required final AppIcon icon,
  required final String words,
  required final String detail,
  required final VoidCallback onTap,

  /// A screen reader says the strip when this changes.
  required final Object? news,
  final bool isSaidAtFirst = false,

  /// Null when no time runs.
  final Duration? left,

  /// In a line, at the end where the time would be.
  final PlaceInLine? place,

  /// How many more there are.
  final int others = 0,
  super.key,
}) extends StatelessWidget {
  static const _height = 60.0;
  static const _mark = 52.0;
  static const _end = 14.0;

  Duration? get _running => left == null || left == Duration.zero ? null : left;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: SaidOnce(
      news: news,
      isSaidAtFirst: isSaidAtFirst,
      child: Semantics(
        button: true,
        label: [
          words,
          detail,
          if (_running case final left?) 'Falta ${left.aboutWords}',
          ?place?.spokenPosition,
          if (others > 0) 'E mais $others',
        ].join('. '),
        child: Material(
          color: AppColors.ink,
          child: InkWell(
            onTap: onTap,
            child: ExcludeSemantics(
              child: Padding(
                // Beside the rail there are no tabs between it and the edge.
                padding: .only(bottom: MediaQuery.paddingOf(context).bottom),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: _height),
                  child: IntrinsicHeight(child: _content(context)),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context) => Row(
    crossAxisAlignment: .stretch,
    children: [
      ColoredBox(
        color: AppColors.vermilion,
        child: SizedBox(
          width: _mark,
          child: Center(child: AdaptiveIcon(icon, color: AppColors.card)),
        ),
      ),
      const SizedBox(width: AppSpacing.md),
      Expanded(child: _words(context)),
      if (_running?.clockWords ?? place?.ordinal case final atTheEnd?) ...[
        const SizedBox(width: AppSpacing.md),
        Center(child: _lettering(context, atTheEnd, AppText.clock)),
      ],
      if (others > 0) ...[
        const SizedBox(width: AppSpacing.sm),
        Center(child: _lettering(context, '+$others', AppText.badge)),
      ],
      SizedBox(width: _end + MediaQuery.paddingOf(context).right),
    ],
  );

  Widget _words(BuildContext context) {
    final support = AppText.supportOf(context);
    return Padding(
      padding: const .symmetric(vertical: AppSpacing.sm),
      child: Column(
        mainAxisAlignment: .center,
        crossAxisAlignment: .start,
        children: [
          Text(words, style: support.strong.copyWith(color: AppColors.card)),
          Text(
            detail,
            maxLines: 1,
            overflow: .ellipsis,
            style: support.copyWith(color: AppColors.ruleSoft),
          ),
        ],
      ),
    );
  }

  Widget _lettering(BuildContext context, String words, TextStyle style) =>
      Text(
        words,
        style: style.copyWith(color: AppColors.card),
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      );
}
