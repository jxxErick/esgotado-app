import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/ticket.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/poster_title.dart';
import 'package:soldout/ui/core/widgets/ticket_paper.dart';
import 'package:soldout/ui/core/widgets/ticket_stub.dart';
import 'package:soldout/ui/core/widgets/touch_paper.dart';
import 'package:soldout/ui/features/tickets/views/ticket_words.dart';

/// The tickets for an event that comes after the next one.
class const WalletTicket({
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
      isPressed: isPressed,
      stubColor: event.isAllUsed ? .black : .vermilion,
      body: _Body(event: event, now: now),
      stub: event.isAllUsed
          ? _UsedStub(event: event)
          : TicketStub(
              day: event.startsAt.dayNumber,
              month: event.startsAt.shortMonth,
              time: event.startsAt.hourWords,
            ),
    ),
  );
}

class const _Body({
  required final EventTickets event,
  required final DateTime now,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final support = AppText.supportOf(context);
    final ink = support.copyWith(color: AppColors.ink);
    return Padding(
      padding: const .symmetric(horizontal: 14, vertical: 15),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .start,
        spacing: AppSpacing.xs,
        children: [
          PosterTitle(event.title),
          Text(event.nearDayWords(now: now), style: ink.strong),
          Text(event.place, style: support),
          Text(event.countWords, style: ink),
        ],
      ),
    );
  }
}

/// The date does not matter anymore to who is already in.
class const _UsedStub({required final EventTickets event})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: .center,
    spacing: AppSpacing.xs,
    children: switch (event.tickets) {
      [Ticket(:final usedAt?)] => [
        Lettering('Entrou', style: AppText.stubTime),
        Lettering(usedAt.hourWords, style: AppText.posterDate),
      ],
      [_] => [Lettering('Já entrou', style: AppText.stubTime)],
      _ => [
        Lettering('Já', style: AppText.stubTime),
        Lettering('entraram', style: AppText.stubTime),
      ],
    },
  );
}
