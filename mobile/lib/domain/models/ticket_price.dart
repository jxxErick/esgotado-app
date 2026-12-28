import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/money.dart';

part 'ticket_price.freezed.dart';

/// What a ticket costs, as the server counts it.
@freezed
class const TicketPrice({
  required final Money price,
  required final Money fee,
  required final Money total,
}) with _$TicketPrice;
