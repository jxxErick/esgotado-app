import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/event.dart';
import 'package:soldout/domain/models/showcase.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/long_wait_note.dart';
import 'package:soldout/ui/core/widgets/wait_builder.dart';
import 'package:soldout/ui/features/events/view_models/events_view_model.dart';
import 'package:soldout/ui/features/events/views/event_ticket.dart';
import 'package:soldout/ui/features/events/views/events_notes.dart';

/// What there is below the filters, whatever came of the question.
class const EventsList({
  required final EventsViewModel viewModel,
  required final ValueChanged<String> onOpenEvent,
  required final VoidCallback onSeeTickets,
  required final VoidCallback onClearFilters,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => WaitBuilder(
    isWaiting: viewModel.state.isWaiting,
    builder: (context, wait) => SliverMainAxisGroup(
      slivers: switch (viewModel.state.answer) {
        _ when viewModel.state.failure != null => _afterFailure(context),
        null => _whileWaiting(wait),
        Showcase(events: []) => [
          _one(
            NoEvents(
              onClearFilters: viewModel.state.filter.isEmpty
                  ? null
                  : onClearFilters,
            ),
          ),
        ],
        Showcase(:final events) => [_tickets(events), _more()],
      },
    ),
  );

  List<Widget> _afterFailure(BuildContext context) {
    final last = viewModel.state.answer;
    return [
      if (viewModel.state.failure case final failure?)
        _one(
          EventsFailureNote(
            failure: failure,
            isTryingAgain: viewModel.refresh.isRunning,
            onTryAgain: () => unawaited(viewModel.refresh.execute()),
            onSeeTickets: onSeeTickets,
          ),
        ),
      if (last != null && last.events.isNotEmpty) ...[
        _one(
          Padding(
            padding: const .symmetric(vertical: AppSpacing.md),
            child: Text(
              'Última lista, de ${last.listedAt.momentWords(now: _now)}',
              style: AppText.supportOf(context),
            ),
          ),
        ),
        _tickets(last.events),
      ],
    ];
  }

  /// For a moment the list of before stays: when the answer is quick, nothing
  /// blinks.
  List<Widget> _whileWaiting(Wait wait) {
    final before = viewModel.state.showcase;
    return [
      if (wait == .none && before != null) _tickets(before.events),
      if (wait == .long)
        _one(
          const Padding(
            padding: .only(bottom: AppSpacing.md),
            child: LongWaitNote(),
          ),
        ),
      if (wait != .none) _one(const BlankTickets()),
    ];
  }

  DateTime get _now => viewModel.now;

  Widget _tickets(List<Event> events) => SliverList.separated(
    itemCount: events.length,
    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
    itemBuilder: (_, index) {
      final event = events[index];
      return EventTicket(
        key: ValueKey(event.id),
        event: event,
        now: _now,
        onTap: () => onOpenEvent(event.id),
      );
    },
  );

  Widget _more() {
    final hasFailed = viewModel.state.moreFailure != null;
    return SliverToBoxAdapter(
      child: hasFailed || viewModel.state.isEndless
          ? Padding(
              padding: const .only(top: AppSpacing.md),
              child: MoreEvents(
                isLoading: viewModel.loadMore.isRunning,
                onTryAgain: hasFailed
                    ? () => unawaited(viewModel.loadMore.execute())
                    : null,
              ),
            )
          : null,
    );
  }

  static Widget _one(Widget piece) => SliverToBoxAdapter(child: piece);
}
