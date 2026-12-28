import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/coupon.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/ticket_price.dart';
import 'package:soldout/domain/models/ticket_type.dart';

part 'priced_hold.freezed.dart';

/// A hold on its way to be paid.
@freezed
class const PricedHold({
  required final Hold hold,

  /// By the id of the seat. Only the types that this app knows are here.
  required final Map<String, Map<TicketType, TicketPrice>> prices,

  /// It already counts in the [prices].
  final Coupon? coupon,
}) with _$PricedHold;
