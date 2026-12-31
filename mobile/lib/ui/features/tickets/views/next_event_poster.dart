import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/poster_date.dart';
import 'package:soldout/ui/core/widgets/poster_title.dart';
import 'package:soldout/ui/core/widgets/ticket_paper.dart';
import 'package:soldout/ui/core/widgets/touch_paper.dart';
import 'package:soldout/ui/features/tickets/views/ticket_words.dart';

/// The next event of the person. Large, because it is what they came to open,
/// and maybe in a line, with the phone in one hand.
class const NextEventPoster({
  required final EventTickets event,
  required final DateTime now,
  required final VoidCallback onTap,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TouchPaper(
    label: event.spoken(now: now),
    onTap: onTap,
    builder: ({required isPressed}) => TicketPaper(
      tearsDown: true,
      bodyColor: .vermilion,
      stubColor: event.isAllUsed ? .black : .vermilion,
      isPressed: isPressed,
      body: Padding(
        padding: const .symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: .stretch,
          spacing: AppSpacing.xl,
          children: [
            PosterTitle(event.title, isPage: true),
            if (event.startsAt.isOnDayOf(now))
              Lettering(
                event.startsAt.nearWhenWords(now: now),
                style: AppText.posterDate,
              )
            else
              PosterDate(event.startsAt, now: now),
          ],
        ),
      ),
      stub: _Stub(event: event),
    ),
  );
}

class const _Stub({required final EventTickets event}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const .all(AppSpacing.lg),
    child: AppText.isLargeOf(context)
        ? Column(
            crossAxisAlignment: .start,
            spacing: AppSpacing.md,
            children: [_words(context), const _Open()],
          )
        : Row(
            spacing: AppSpacing.lg,
            children: [
              Expanded(child: _words(context)),
              const _Open(),
            ],
          ),
  );

  Widget _words(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .start,
    children: [
      Text(
        event.usedWords ?? event.countWords,
        style: AppText.bodyOf(context).strong,
      ),
      Text(
        event.venueName,
        style: AppText.supportOf(context).copyWith(color: AppColors.card),
      ),
    ],
  );
}

/// Looks like a button, and the whole poster is one.
class const _Open() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: AppColors.card,
      borderRadius: .all(AppRadii.md),
    ),
    child: Padding(
      padding: const .symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Text(
        'Abrir',
        style: AppText.bodyOf(context).strong.copyWith(color: AppColors.ink),
      ),
    ),
  );
}
