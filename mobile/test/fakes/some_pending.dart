import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/pending_item.dart';

/// The two seats of the drawings, not paid yet.
PendingItem somePending({
  String id = 'order-1',
  PendingKind kind = .pix,
  String eventId = 'event-1',
  String eventTitle = 'Noite do Rock',
  int seatCount = 2,
  DateTime? expiresAt,
  Money? total = const Money(26730),
}) => PendingItem(
  id: id,
  kind: kind,
  eventId: eventId,
  eventTitle: eventTitle,
  seatCount: seatCount,
  expiresAt: expiresAt ?? DateTime.utc(2027, 1, 10, 13, 34),
  total: kind == .hold ? null : total,
);
