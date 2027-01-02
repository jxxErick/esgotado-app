import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/poster_date.dart';
import 'package:soldout/ui/core/widgets/poster_title.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';
import 'package:soldout/ui/core/widgets/ticket_paper.dart';

/// The top half of the page: what is on, and when.
class const EventPoster({
  /// Until they are known, the paper is already there.
  required final ({String title, DateTime startsAt})? words,
  required final DateTime now,
  required final EdgeInsets margins,

  /// Goes on the title, to know where on the screen it is.
  required final Key titleKey,
  super.key,
}) extends StatelessWidget {
  static const _blankHeight = 220.0;

  /// How much paper there is above the page, for when the iPhone lets it be
  /// pulled down.
  static const _above = 600.0;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: .none,
    children: [
      const Positioned(
        top: -_above,
        left: 0,
        right: 0,
        height: _above + AppSpacing.sm,
        child: ColoredBox(color: AppColors.vermilion),
      ),
      PosterPaper(
        // Who came from a notice, and not from the list, gets here before them.
        child: SaidOnce(
          news: words?.title,
          child: switch (words) {
            null => const SizedBox(width: .infinity, height: _blankHeight),
            (:final title, :final startsAt) => _printed(title, startsAt),
          },
        ),
      ),
    ],
  );

  Widget _printed(String title, DateTime startsAt) => Padding(
    padding: margins.copyWith(top: AppSpacing.xs, bottom: AppSpacing.xl),
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: AppSpacing.xl,
      children: [
        PosterTitle(title, isPage: true, isPageName: true, key: titleKey),
        PosterDate(startsAt, now: now),
      ],
    ),
  );
}
