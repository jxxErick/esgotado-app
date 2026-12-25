import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/live_seats.dart';

part 'event_state.freezed.dart';

/// An event, with its seats as they are now.
@freezed
class const EventState({
  final EventDetails? event,

  /// Why there is no event.
  final Failure? failure,
  final LiveSeats seats = const LiveSeats(isLive: false),
}) with _$EventState {
  bool get isWaiting => event == null && failure == null;
}
