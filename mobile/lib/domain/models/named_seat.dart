import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/money.dart';

part 'named_seat.freezed.dart';

/// A seat by its whole name, the one that a person tells to another.
@freezed
class const NamedSeat({
  required final String id,
  required final String sector,
  required final String row,
  required final int number,
  final Money? price,
}) with _$NamedSeat;
