import 'package:json_annotation/json_annotation.dart';

/// How an order is, by the names that the API gives.
@JsonEnum(valueField: 'code')
enum OrderStatusApiModel(final String code) {
  pendingPayment('PENDING_PAYMENT'),
  confirmed('CONFIRMED'),
  cancelled('CANCELLED'),
  expired('EXPIRED'),
  refundPending('REFUND_PENDING'),
  refunded('REFUNDED'),

  /// One that the server learned after this app was built.
  unknown('?'),
}
