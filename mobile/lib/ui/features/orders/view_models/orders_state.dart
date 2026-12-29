import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';

part 'orders_state.freezed.dart';

/// All that the person bought, or was about to.
@freezed
class const OrdersState({
  /// The newest first. Null before the first answer.
  final List<Order>? orders,

  /// Why the last question had no answer.
  final Failure? failure,
}) with _$OrdersState {
  /// Whether one of them may change by itself.
  bool get isMoving =>
      failure is! SessionEndedFailure &&
      (orders?.any((order) => order.status.isMoving) ?? false);
}
