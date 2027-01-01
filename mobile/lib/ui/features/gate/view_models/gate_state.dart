import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/check_in_event.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/gate_post.dart';

part 'gate_state.freezed.dart';

/// What has to be known before the first ticket is read.
@freezed
class const GateState({
  required final DateTime now,

  /// The ones that can be worked at now, the soonest first. Null before the
  /// first answer.
  final List<CheckInEvent>? events,

  /// Why the last question had no answer.
  final Failure? failure,

  /// The one that was chosen, now or the last time. Empty while there is none.
  final String eventId = '',

  /// What this gate is called, as it was typed.
  final String gate = '',

  /// The list may have fifty, and the one of tonight is among the first.
  final bool showsAll = false,
}) with _$GateState {
  static const _few = 3;

  CheckInEvent? get event => events?.where(_isChosen).firstOrNull;

  /// This phone was working at one that is over.
  bool get isEventGone => eventId.isNotEmpty && events != null && event == null;

  /// The first ones, and the one that was chosen wherever it is.
  List<CheckInEvent> get inSight => switch (events) {
    null => const [],
    // Nobody has to touch a button to see only one more.
    final events when showsAll || events.length <= _few + 1 => events,
    final events => [
      for (final (index, event) in events.indexed)
        if (index < _few || _isChosen(event)) event,
    ],
  };

  int get hidden => (events?.length ?? 0) - inSight.length;

  /// Null while something is missing.
  GatePost? get post => switch ((event, gate.trim())) {
    (null, _) || (_, '') => null,
    (final event?, final gate) => GatePost(event: event, gate: gate),
  };

  bool _isChosen(CheckInEvent event) => event.id == eventId;
}
