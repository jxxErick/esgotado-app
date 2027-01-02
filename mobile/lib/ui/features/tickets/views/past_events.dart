import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';
import 'package:soldout/ui/core/widgets/says_if_open.dart';
import 'package:soldout/ui/features/tickets/views/ticket_words.dart';

/// What is over, folded: it is a memory, and does not look like a ticket that
/// still opens a door.
class const PastEvents({
  /// The latest first.
  required final List<EventTickets> events,
  required final DateTime now,
  required final ValueChanged<EventTickets> onOpen,
  super.key,
}) extends StatefulWidget {
  @override
  State<PastEvents> createState() => _PastEventsState();
}

class _PastEventsState extends State<PastEvents> {
  var _isOpen = false;

  @override
  Widget build(BuildContext context) => RuledList(
    isClosed: true,
    children: [
      SaysIfOpen(
        isOpen: _isOpen,
        child: ListRow(
          label: 'Já passaram',
          value: '${widget.events.length}',
          icon: _isOpen ? .fold : .options,
          onTap: () => setState(() => _isOpen = !_isOpen),
        ),
      ),
      if (_isOpen)
        for (final event in widget.events)
          ListRow(
            key: ValueKey(event.eventId),
            label: event.title,
            support: event.nearDayWords(now: widget.now),
            value: event.countWords,
            icon: .next,
            onTap: () => widget.onOpen(event),
          ),
    ],
  );
}
