import 'dart:math';

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/ticket.dart';

part 'wallet.freezed.dart';

/// All the tickets of the person, as this phone has them.
@freezed
class const Wallet({
  /// The soonest first.
  final List<EventTickets> events = const [],

  /// When the server gave them. Null while it never did.
  final DateTime? updatedAt,
}) with _$Wallet {
  List<EventTickets> aheadOf(DateTime now) => [
    for (final event in events)
      if (!event.isOverAt(now)) event,
  ];

  /// The latest first.
  List<EventTickets> behind(DateTime now) => [
    for (final event in events.reversed)
      if (event.isOverAt(now)) event,
  ];

  /// How many may still open a door.
  int countOfUse(DateTime now) =>
      aheadOf(now)
          .expand((event) => event.tickets)
          .where((ticket) => ticket.status != .used)
          .length;

  EventTickets? of(String eventId) =>
      events.where((event) => event.eventId == eventId).firstOrNull;
}

/// The tickets for one event. There is at least one.
@freezed
class const EventTickets({
  required final String eventId,
  required final String title,
  required final String venueName,
  required final String city,
  required final DateTime startsAt,
  required final List<Ticket> tickets,
}) with _$EventTickets {
  /// The server only knows when it starts. Whoever is late still needs the
  /// ticket at hand, and the next morning nobody does.
  static const _longest = Duration(hours: 12);

  bool isOverAt(DateTime now) => !now.isBefore(startsAt.add(_longest));

  Iterable<Ticket> get used =>
      tickets.where((ticket) => ticket.status == .used);

  /// There is nobody left at the door.
  bool get isAllUsed => used.length == tickets.length;

  /// What the phone tells on the day, for whoever still has somewhere to go.
  EventDayNotice? get reminder => isAllUsed
      ? null
      : EventDayNotice(
          eventId: eventId,
          eventTitle: title,
          venueName: venueName,
          startsAt: startsAt,
        );

  /// Where the first ticket that still opens the door is.
  int get firstOfUse =>
      max(0, tickets.indexWhere((ticket) => ticket.status != .used));
}
