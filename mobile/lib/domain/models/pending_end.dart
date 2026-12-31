import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/pending_item.dart';

part 'pending_end.freezed.dart';

/// What became of something that was left halfway.
@freezed
class const PendingEnd({
  required final PendingItem item,
  required final PendingOutcome outcome,
}) with _$PendingEnd;

enum PendingOutcome() {
  paid,
  refused,

  /// Nobody paid, or ordered, in time.
  timeOver,

  /// The person let the seats go, on the site or on another phone.
  released,

  /// The money came after the time was up, and is on its way back.
  paidTooLate,
  refunded,

  /// The turn in the line came and went, with nobody here to use the pass.
  turnLost,

  /// There is no line anymore: the sales are over, or the seats are for
  /// everybody.
  lineClosed,
}
