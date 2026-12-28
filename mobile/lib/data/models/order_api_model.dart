import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/order_status_api_model.dart';
import 'package:soldout/data/models/payment_method_api_model.dart';
import 'package:soldout/data/models/ticket_type_api_model.dart';

part 'order_api_model.g.dart';

/// What somebody bought, or was about to.
@JsonSerializable()
class const OrderApiModel({
  required final String orderId,
  required final String holdId,
  required final String eventId,
  required final String eventTitle,
  required final DateTime startsAt,
  @JsonKey(unknownEnumValue: OrderStatusApiModel.unknown)
  required final OrderStatusApiModel status,
  @JsonKey(unknownEnumValue: PaymentMethodApiModel.unknown)
  required final PaymentMethodApiModel paymentMethod,
  required final double totalAmount,

  /// The end of the hold, which is also the last moment to pay.
  required final DateTime expiresAt,
  required final DateTime createdAt,
  required final List<OrderItemApiModel> items,

  /// Where the tickets go too, when the account has a confirmed address.
  final String? ticketEmail,
}) {
  factory fromJson(Map<String, Object?> json) => _$OrderApiModelFromJson(json);
}

@JsonSerializable()
class const OrderItemApiModel({
  required final String seatId,
  required final String sectorName,
  required final String row,
  required final int number,
  @JsonKey(unknownEnumValue: TicketTypeApiModel.unknown)
  required final TicketTypeApiModel ticketType,
  required final double total,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$OrderItemApiModelFromJson(json);
}
