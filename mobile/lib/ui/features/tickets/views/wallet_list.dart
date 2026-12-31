import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/features/tickets/view_models/tickets_state.dart';
import 'package:soldout/ui/features/tickets/views/next_event_poster.dart';
import 'package:soldout/ui/features/tickets/views/past_events.dart';
import 'package:soldout/ui/features/tickets/views/reminder_offer.dart';
import 'package:soldout/ui/features/tickets/views/wallet_ticket.dart';

/// The tickets that the phone has. The next event is a poster, and the others
/// are a list.
class const WalletList({
  required final TicketsState state,
  required final ValueChanged<EventTickets> onOpen,
  required final VoidCallback onSeeEvents,

  /// Whether the person wants the reminder that is offered to them.
  required final ValueChanged<bool> onReminder,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final TicketsState(:now, :ahead, :behind, :wallet) = state;
    return Column(
      crossAxisAlignment: .stretch,
      spacing: AppSpacing.md,
      children: [
        if (wallet?.updatedAt case final updatedAt?)
          Padding(
            padding: const .only(bottom: AppSpacing.xs),
            child: Semantics(
              container: true,
              child: Text(
                'Guardados neste aparelho. '
                'Atualizado ${updatedAt.momentWords(now: now)}.',
                style: AppText.supportOf(context),
              ),
            ),
          ),
        if (ahead case [final next, ...final others]) ...[
          NextEventPoster(event: next, now: now, onTap: () => onOpen(next)),
          for (final event in others)
            WalletTicket(
              key: ValueKey(event.eventId),
              event: event,
              now: now,
              onTap: () => onOpen(event),
            ),
        ] else ...[
          Semantics(
            container: true,
            child: const Text('Nenhum evento pela frente.'),
          ),
          ActionButton(label: 'Ver eventos', onPressed: onSeeEvents),
        ],
        if (state.isReminderOffered)
          Padding(
            padding: const .only(top: AppSpacing.md),
            child: ReminderOffer(
              onAccept: () => onReminder(true),
              onRefuse: () => onReminder(false),
            ),
          ),
        if (behind.isNotEmpty)
          Padding(
            padding: const .only(top: AppSpacing.xs),
            child: PastEvents(events: behind, now: now, onOpen: onOpen),
          ),
      ],
    );
  }
}
