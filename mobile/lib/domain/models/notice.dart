import 'package:freezed_annotation/freezed_annotation.dart';

part 'notice.freezed.dart';

/// Why the phone calls the person, with the app closed too.
enum NoticeKind({
  /// Until the person says otherwise.
  required final bool isWantedAtFirst,

  /// Whether an hour later it would still be of use.
  required final bool mayBeLate,
}) {
  /// The turn came. Whoever wants to be told asks for it in the line.
  turn(isWantedAtFirst: false, mayBeLate: false),

  /// The show is today. Whoever has a ticket wants to use it.
  eventDay(isWantedAtFirst: true, mayBeLate: true),
}

/// There is one notice of each kind for an event: a new one takes the place of
/// the one before.
@freezed
class const NoticeKey({
  required final NoticeKind kind,
  required final String eventId,
}) with _$NoticeKey;

/// What the phone tells, and when. The hours are of the server.
sealed class const Notice() {
  NoticeKind get kind;
  String get eventId;
  String get eventTitle;
  DateTime get ringsAt;

  NoticeKey get key => NoticeKey(kind: kind, eventId: eventId);
}

/// The turn came, and the pass is only good for a while.
@freezed
class const TurnNotice({
  @override required final String eventId,
  @override required final String eventTitle,
  required final DateTime turnAt,
  required final DateTime passUntil,
}) extends Notice with _$TurnNotice {
  /// The server opens the door at the hour, and not before. Whoever came a
  /// moment earlier would find it closed.
  static const _afterTheHour = Duration(seconds: 3);

  @override
  NoticeKind get kind => .turn;

  @override
  DateTime get ringsAt => turnAt.add(_afterTheHour);
}

/// There is a show today, and a ticket for it.
@freezed
class const EventDayNotice({
  @override required final String eventId,
  @override required final String eventTitle,
  required final String venueName,
  required final DateTime startsAt,
}) extends Notice with _$EventDayNotice {
  /// Enough to get ready and to cross the city.
  static const _before = Duration(hours: 3);

  @override
  NoticeKind get kind => .eventDay;

  @override
  DateTime get ringsAt => startsAt.subtract(_before);
}
