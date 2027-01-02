import 'package:soldout/demo/demo_coupon.dart';
import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_gate.dart';
import 'package:soldout/demo/demo_price.dart';
import 'package:soldout/demo/demo_seats.dart';
import 'package:soldout/demo/demo_ticket.dart';
import 'package:soldout/domain/models/money.dart';

/// Seats that the person of the demo bought, or is about to.
class DemoOrder({
  /// Every one has its own, which goes in all of its ids.
  required final int number,
  required final String holdId,
  required final DemoEvent event,

  /// The type of each seat: FULL or HALF.
  required final Map<DemoSeat, String> tickets,
  required final String method,
  required final DateTime createdAt,
  required final DateTime expiresAt,

  /// Null in the oldest ones, from before the tickets went by e-mail.
  required final String? ticketEmail,
  final bool hasCoupon = false,
}) {
  static const _aMoment = Duration(seconds: 1);

  String status = 'PENDING_PAYMENT';
  DateTime? confirmedAt;

  /// When the person paid the Pix, at the bank of the demo.
  DateTime? sentAt;

  String get id => _idWith('fffe');

  /// What the bank knows it by.
  String get chargeId => _idWith('fffc');

  bool get isPending => status == 'PENDING_PAYMENT';

  void confirm(DateTime when) {
    status = 'CONFIRMED';
    confirmedAt = when;
  }

  /// The bank of the demo takes a second to make a Pix.
  DateTime get _chargedAt => createdAt.add(_aMoment);

  /// When the money gets here: a card is answered at once, and a Pix waits for
  /// the person. Null while they have not paid it.
  DateTime? get paidAt =>
      (method == 'PIX' ? sentAt : _chargedAt)?.add(_aMoment);

  Map<String, Object?> toJson(DateTime today) => {
    'orderId': id,
    'holdId': holdId,
    'eventId': event.id,
    'eventTitle': event.title,
    'startsAt': event.startsAt(today).toIso8601String(),
    'status': status,
    'paymentMethod': method,
    'totalAmount': total.reais,
    'couponCode': hasCoupon ? DemoCoupon.code : null,
    'ticketEmail': ticketEmail,
    'expiresAt': expiresAt.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'confirmedAt': confirmedAt?.toIso8601String(),
    'items': [
      for (final MapEntry(key: seat, value: type) in tickets.entries)
        {
          'seatId': seat.id,
          'sectorName': seat.sector,
          'row': seat.row,
          'number': seat.number,
          'ticketType': type,
          ..._priceOf(seat).toJson(),
        },
    ],
  };

  /// One for each seat, if they were paid for.
  List<DemoTicket> get issued => [
    if (status == 'CONFIRMED')
      for (final (index, MapEntry(key: seat, value: type))
          in tickets.entries.indexed)
        DemoTicket(
          id: _idWith('fffb', part: index + 1),
          event: event,
          seat: seat,
          type: type,
        ),
  ];

  /// They are used once the gate has an entry of them.
  List<Map<String, Object?>> toTicketsJson(
    DateTime today, {
    required DemoEntry? Function(DemoTicket ticket) entryOf,
  }) => [
    for (final ticket in issued)
      {
        ...ticket.toJson(today),
        'orderId': id,
        'venueName': event.venue.name,
        'city': event.venue.city,
        'code': ticket.code,
        'status': entryOf(ticket) == null ? 'VALID' : 'USED',
        'checkedInAt': entryOf(ticket)?.at.toIso8601String(),
      },
  ];

  /// What it takes to have it again when the app opens.
  Map<String, Object?> toMemory() => {
    'number': number,
    'holdId': holdId,
    'eventId': event.id,
    'tickets': {
      for (final MapEntry(key: seat, value: type) in tickets.entries)
        seat.id: type,
    },
    'method': method,
    'createdAt': createdAt.toIso8601String(),
    'expiresAt': expiresAt.toIso8601String(),
    'hasCoupon': hasCoupon,
    'ticketEmail': ticketEmail,
    'status': status,
    'confirmedAt': confirmedAt?.toIso8601String(),
    'sentAt': sentAt?.toIso8601String(),
  };

  /// Null until the bank has heard of it.
  Map<String, Object?>? toPaymentJson(DateTime now) {
    if (now.isBefore(_chargedAt)) return null;
    return {
      'paymentId': _idWith('fffd'),
      'orderId': id,
      'status': switch (status) {
        'PENDING_PAYMENT' => 'AWAITING_PAYMENT',
        'CONFIRMED' => 'APPROVED',
        _ => 'EXPIRED',
      },
      'method': method,
      'amount': total.reais,
      'chargeId': chargeId,
      'pixCopyPaste': method == 'PIX' ? _pix : null,
      'expiresAt': expiresAt.toIso8601String(),
      'approvedAt': confirmedAt?.toIso8601String(),
    };
  }

  Money get total =>
      Money(tickets.keys.fold(0, (sum, seat) => sum + _priceOf(seat).total));

  DemoPrice _priceOf(DemoSeat seat) => DemoPrice.of(
    seat.price,
    isHalf: tickets[seat] == 'HALF',
    percentOff: hasCoupon ? DemoCoupon.percentOff : 0,
  );

  /// It has the looks of a Pix, and no bank would take it.
  String get _pix {
    final amount = total.reais.toStringAsFixed(2);
    return '00020101021226810014br.gov.bcb.pix2559pix.esgotado.invalid/qr/v2/'
        '${chargeId.replaceAll('-', '')}5204000053039865'
        '4${'${amount.length}'.padLeft(2, '0')}$amount'
        '5802BR5918ESGOTADO INGRESSOS6009SAO PAULO62070503***63040000';
  }

  String _idWith(String kind, {int part = 0}) =>
      'de30$kind-${'$part'.padLeft(4, '0')}-4000-8000-'
      '${'$number'.padLeft(12, '0')}';
}
