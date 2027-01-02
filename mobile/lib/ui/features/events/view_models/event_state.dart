import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/event.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/pending_item.dart';

part 'event_state.freezed.dart';

/// An event, with its seats as they are now.
@freezed
class const EventState({
  final EventDetails? event,

  /// As the list that the person came from knew it.
  final Event? listed,

  /// Why there is no event.
  final Failure? failure,
  final LiveSeats seats = const LiveSeats(isLive: false),

  /// What the person left halfway in this event.
  final PendingItem? pending,
}) with _$EventState {
  bool get isWaiting => event == null && failure == null;

  /// What goes on the poster, that may be known before the rest.
  ({String title, DateTime startsAt})? get poster => switch ((event, listed)) {
    (final it?, _) => (title: it.title, startsAt: it.startsAt),
    (null, final it?) => (title: it.title, startsAt: it.startsAt),
    (null, null) => null,
  };
}
