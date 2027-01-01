import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/ticket_type.dart';

part 'check_in.freezed.dart';

/// What the gate hears of a QR that it has read.
sealed class const CheckIn();

/// Nobody had read it before: the person goes in.
@freezed
class const ValidCheckIn({required final CheckedTicket ticket})
    extends CheckIn
    with _$ValidCheckIn;

/// Somebody already went in with it.
@freezed
class const AlreadyUsedCheckIn({
  required final CheckedTicket ticket,
  required final DateTime enteredAt,

  /// By the name that whoever works there gave it.
  required final String gate,
}) extends CheckIn with _$AlreadyUsedCheckIn;

/// It does not open this door, and the server may have said why.
@freezed
class const InvalidCheckIn({
  final String? reason,

  /// Where it would be good.
  final ({String title, DateTime startsAt})? otherEvent,
}) extends CheckIn with _$InvalidCheckIn;

/// The server said nothing of it, and it may have let the ticket in.
@freezed
class const UnansweredCheckIn({
  /// What it said in place of an answer, if it did.
  final String? reason,
}) extends CheckIn with _$UnansweredCheckIn;

/// Somebody went in with it at this gate, after this phone had read it and
/// heard nothing. It may well be who is standing there: only a person can tell,
/// because another phone may work at a gate of the same name.
@freezed
class const DoubtfulCheckIn({
  required final CheckedTicket ticket,

  /// The reading that got no answer.
  required final DateTime readAt,
}) extends CheckIn with _$DoubtfulCheckIn;

/// The seat of a ticket, and who may use it.
@freezed
class const CheckedTicket({
  required final String sector,
  required final String row,
  required final int number,
  required final TicketType type,
}) with _$CheckedTicket;
