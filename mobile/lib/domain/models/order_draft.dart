import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/payment_method.dart';
import 'package:soldout/domain/models/ticket_type.dart';

part 'order_draft.freezed.dart';

/// What the person asks for when they close the order.
@freezed
class const OrderDraft({
  required final String holdId,

  /// The type of each seat of the hold, by its id.
  required final Map<String, TicketType> types,
  required final PaymentMethod method,
  final String? coupon,
}) with _$OrderDraft;
