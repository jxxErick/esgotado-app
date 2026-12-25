import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/money.dart';

part 'event.freezed.dart';

/// An event on sale, as much of it as a list shows.
@freezed
class const Event({
  required final String id,
  required final String title,
  required final DateTime startsAt,
  required final String venueName,
  required final String city,

  /// Its seats are only sold to who waited in the line.
  required final bool hasWaitingRoom,

  /// The cheapest seat.
  final Money? priceFrom,
}) with _$Event;
