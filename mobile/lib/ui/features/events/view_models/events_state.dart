import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/event_filter.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/showcase.dart';

part 'events_state.freezed.dart';

/// The list of events, and what it was asked for.
@freezed
class const EventsState({
  /// What is in the field of the search, also while it is being written.
  final String typed = '',
  final EventFilter filter = const EventFilter(),

  /// The last list that there was. It may still be the answer to the filter of
  /// before.
  final Showcase? showcase,

  /// Why there is no newer list.
  final Failure? failure,

  /// Why the next page did not come.
  final Failure? moreFailure,
}) with _$EventsState {
  /// The list of what was asked for now, new or old.
  Showcase? get answer => showcase?.filter == filter ? showcase : null;

  bool get isWaiting => answer == null && failure == null;

  /// There is another page. After a failure, it only comes when the person asks
  /// for it.
  bool get isEndless => (answer?.hasMore ?? false) && moreFailure == null;
}
