import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/event.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/focus_ring.dart';
import 'package:soldout/ui/core/widgets/poster_title.dart';
import 'package:soldout/ui/core/widgets/status_badge.dart';
import 'package:soldout/ui/core/widgets/ticket_paper.dart';
import 'package:soldout/ui/core/widgets/ticket_stub.dart';
import 'package:soldout/ui/features/events/views/event_words.dart';

/// An event of the list. The whole ticket is a single button.
class const EventTicket({
  required final Event event,
  required final DateTime now,
  required final VoidCallback onTap,
  super.key,
}) extends StatefulWidget {
  @override
  State<EventTicket> createState() => _EventTicketState();
}

class _EventTicketState extends State<EventTicket> {
  final _touch = WidgetStatesController();

  @override
  void dispose() {
    _touch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final EventTicket(:event, :now, :onTap) = widget;
    final Event(:startsAt) = event;
    return Semantics(
      button: true,
      label: event.spoken(now: now),
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        statesController: _touch,
        // The paper itself gets darker.
        highlightColor: const Color(0x00000000),
        child: ListenableBuilder(
          listenable: _touch,
          builder: (_, _) => FocusRing(
            isOn: _touch.value.contains(WidgetState.focused),
            child: TicketPaper(
              isPressed: _touch.value.contains(WidgetState.pressed),
              body: _Body(event: event, now: now),
              stub: TicketStub(
                day: startsAt.dayNumber,
                month: startsAt.shortMonth,
                time: startsAt.hourWords,
              ),
            ),
          ),
        ),
      ),
    );
  }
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
  static const _count = 3;

  /// As tall as most of the tickets.
  static const _height = 160.0;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Carregando os eventos',
    liveRegion: true,
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: AppSpacing.md,
      children: [
        for (var i = 0; i < _count; i++)
          const TicketPaper(
            bodyColor: .blank,
            stubColor: .blank,
            body: SizedBox(height: _height),
            stub: SizedBox.shrink(),
          ),
      ],
    ),
  );
}
