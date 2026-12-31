import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/notice_status.dart';

part 'waiting_room_state.freezed.dart';

/// The line of an event, seen by who is in it.
@freezed
class const WaitingRoomState({
  /// They may come after the place, and are not worth waiting for.
  final String? title,
  final DateTime? startsAt,

  /// Null until the server says it.
  final LineSpot? spot,

  /// Why the last question had no answer.
  final Failure? failure,

  /// The person wants a place, and does not have it yet.
  final bool isJoining = false,

  /// They asked about a place that they do not have.
  final bool isOut = false,

  /// Whether the phone calls when the turn comes. Null until it is known.
  final NoticeStatus? notice,
}) with _$WaitingRoomState {
  /// Why there is nothing to show. While the server does not say no, the place
  /// is still there, and the app goes on asking.
  Failure? get wall => switch (failure) {
    final SessionEndedFailure failure => failure,
    final failure? when failure.isRefusal => failure,
    _ => null,
  };
}
