import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/wallet.dart';

part 'event_tickets_state.freezed.dart';

@freezed
class const EventTicketsState({
  /// When somebody last came to look.
  required final DateTime now,

  /// Null until the phone reads them, and when it has none for the event.
  final EventTickets? event,
  final bool isRead = false,
}) with _$EventTicketsState {
  /// There may be a gate ahead, with somebody to read the code.
  bool get isOfUse => !(event?.isOverAt(now) ?? true);
}
