import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/poster_title.dart';
import 'package:soldout/ui/core/widgets/ticket_paper.dart';
import 'package:soldout/ui/features/events/views/event_words.dart';

/// The top half of the page: what is on, and when.
class const EventPoster({
  /// Until it comes, the paper is already there.
  required final EventDetails? event,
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
        child: switch (event) {
          null => const SizedBox(width: .infinity, height: _blankHeight),
          final event => _words(event),
        },
      ),
    ],
  );

  Widget _words(EventDetails event) => Padding(
    padding: margins.copyWith(top: AppSpacing.xs, bottom: AppSpacing.xl),
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: AppSpacing.xl,
      children: [
        PosterTitle(event.title, isPage: true, key: titleKey),
        Semantics(
          container: true,
          label: event.whenWords(now: now),
          excludeSemantics: true,
          child: Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              for (final words in [
                event.startsAt.shortDayWords(now: now),
                event.startsAt.hourWords,
              ])
                Lettering(words, style: AppText.posterDate),
            ],
          ),
        ),
      ],
    ),
  );
}
