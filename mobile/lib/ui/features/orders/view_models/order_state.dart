import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/pix_charge.dart';

part 'order_state.freezed.dart';

/// One order, for as long as somebody looks at it.
@freezed
class const OrderState({
  /// This phone may know it from before.
  final Order? order,

  /// Null while the bank makes it.
  final PixCharge? pix,

  /// Why the last question had no answer.
  final Failure? failure,

  /// The time to pay is over, and the server did not say yet whether the money
  /// came.
  final bool isPastDue = false,

  /// It was approved in front of the person, who sees it happen.
  final bool wasPaidHere = false,

  /// Whether what was paid for is already on the phone. Null until it is known.
  final bool? hasTickets,
}) with _$OrderState {
  bool get isAwaitingPayment => order?.status == .awaitingPayment;

  bool get needsPix =>
      pix == null && isAwaitingPayment && order?.method == .pix;

  /// Why there is nothing to show. An answer that got lost is no reason to take
  /// away what is on the screen.
  Failure? get wall => switch (failure) {
    final failure? when order == null || _isFinal => failure,
    _ => null,
  };

  /// Whether it is worth asking again.
  bool get isMoving => !_isFinal && (order?.status.isMoving ?? true);

  /// Asking again would change nothing.
  bool get _isFinal => switch (failure) {
    SessionEndedFailure() || ServerFailure(status: 403 || 404) => true,
    _ => false,
  };
}
