import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/ticket_type.dart';

part 'ticket.freezed.dart';

/// A seat that is paid for, and what opens the door to it.
@freezed
class const Ticket({
  required final String id,
  required final String sector,
  required final String row,
  required final int number,
  required final TicketType type,
  required final TicketStatus status,

  /// What the QR says. Whoever has it goes in.
  required final String code,

  /// When it went in.
  final DateTime? usedAt,
}) with _$Ticket;

enum TicketStatus() {
  valid,

  /// The gate has read it, and it does not open the door twice.
  used,

  /// The server learned it after this app.
  unknown,
}
