import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/event.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/even_line.dart';
import 'package:soldout/ui/core/widgets/poster_title.dart';
import 'package:soldout/ui/core/widgets/status_badge.dart';
import 'package:soldout/ui/core/widgets/ticket_paper.dart';
import 'package:soldout/ui/core/widgets/ticket_stub.dart';
import 'package:soldout/ui/core/widgets/touch_paper.dart';
import 'package:soldout/ui/features/events/views/event_words.dart';

/// An event of the list. The whole ticket is a single button.
class const EventTicket({
  required final Event event,
  required final DateTime now,
  required final VoidCallback onTap,

  /// Whether the event is open beside the list. Null where it never is.
  final bool? isOpen,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TouchPaper(
    label: event.spoken(now: now),
    onTap: onTap,
    isSelected: isOpen,
    builder: ({required isPressed}) => TicketPaper(
      isPressed: isPressed || (isOpen ?? false),
      body: _Body(event: event, now: now),
      stub: TicketStub(
        day: event.startsAt.dayNumber,
        month: event.startsAt.shortMonth,
        time: event.startsAt.hourWords,
      ),
    ),
  );
}

class const _Body({required final Event event, required final DateTime now})
    extends StatelessWidget {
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
          Text(event.startsAt.dayWords(now: now), style: ink.strong),
          Text(event.place, style: support),
          Wrap(
            crossAxisAlignment: .center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              if (event.priceFrom case final price?) _price(price, ink),
              if (event.hasWaitingRoom)
                const StatusBadge('Com fila', color: AppColors.amber),
            ],
          ),
        ],
      ),
    );
  }

  static Widget _price(Money price, TextStyle style) => Text.rich(
    TextSpan(
      text: 'a partir de ',
      style: style,
      children: [TextSpan(text: price.words, style: style.strong)],
    ),
  );
}

/// The place of the tickets, while they do not come.
class const BlankTickets({super.key}) extends StatelessWidget {
  static const _lines = 3;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Carregando os eventos',
    liveRegion: true,
    child: LayoutBuilder(
      builder: (context, room) {
        final columns = EvenLine.columnsIn(room.maxWidth, context);
        final papers = List.filled(columns, const _BlankTicket());
        return Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: AppSpacing.md,
          children: [
            for (var i = 0; i < _lines; i++)
              EvenLine(columns: columns, children: papers),
          ],
        );
      },
    ),
  );
}

class const _BlankTicket() extends StatelessWidget {
  /// As tall as most of the tickets.
  static const _height = 160.0;

  @override
  Widget build(BuildContext context) => const TicketPaper(
    bodyColor: .blank,
    stubColor: .blank,
    body: SizedBox(height: _height),
    stub: SizedBox.shrink(),
  );
}
