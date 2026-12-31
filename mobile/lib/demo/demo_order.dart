import 'package:soldout/demo/demo_coupon.dart';
import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/demo/demo_price.dart';
import 'package:soldout/demo/demo_seats.dart';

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
  final bool hasCoupon = false,

  /// The oldest orders are from before the tickets went by e-mail.
  final String? ticketEmail = DemoLogin.email,

  /// When the app opened again, for an order from before it closed.
  final DateTime? _reopenedAt,
}) {
  String status = 'PENDING_PAYMENT';
  DateTime? confirmedAt;

  String get id => _idWith('fffe');

  bool get isPending => status == 'PENDING_PAYMENT';

  void confirm(DateTime when) {
    status = 'CONFIRMED';
    confirmedAt = when;
  }

  /// The bank of the demo takes a second to make a Pix.
  DateTime get _chargedAt => createdAt.add(const Duration(seconds: 1));

  /// It pays the Pix by itself a while later, and answers a card at once. But
  /// not with the app closed: there would be nobody to see the money come.
  DateTime get paidAt => (_reopenedAt ?? _chargedAt).add(
    Duration(seconds: method == 'PIX' ? 25 : 1),
  );

  Map<String, Object?> toJson(DateTime today) => {
    'orderId': id,
    'holdId': holdId,
    'eventId': event.id,
    'eventTitle': event.title,
    'startsAt': event.startsAt(today).toIso8601String(),
    'status': status,
    'paymentMethod': method,
    'totalAmount': _total / 100,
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

  /// One for each seat, if they were paid for. Nobody is at the door of the
  /// demo, so they are never used.
  List<Map<String, Object?>> toTicketsJson(DateTime today) => [
    if (status == 'CONFIRMED')
      for (final (index, MapEntry(key: seat, value: type))
          in tickets.entries.indexed)
        {
          'ticketId': _idWith('fffb', part: index + 1),
          'orderId': id,
          'eventId': event.id,
          'eventTitle': event.title,
          'venueName': event.venue.name,
          'city': event.venue.city,
          'startsAt': event.startsAt(today).toIso8601String(),
          'sectorName': seat.sector,
          'row': seat.row,
          'number': seat.number,
          'ticketType': type,
          'code': _codeOf(seat),
          'status': 'VALID',
          'checkedInAt': null,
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
      'amount': _total / 100,
      'chargeId': _idWith('fffc'),
      'pixCopyPaste': method == 'PIX' ? _pix : null,
      'expiresAt': expiresAt.toIso8601String(),
      'approvedAt': confirmedAt?.toIso8601String(),
    };
  }

  int get _total =>
      tickets.keys.fold(0, (sum, seat) => sum + _priceOf(seat).total);

  DemoPrice _priceOf(DemoSeat seat) => DemoPrice.of(
    seat.price,
    isHalf: tickets[seat] == 'HALF',
    percentOff: hasCoupon ? DemoCoupon.percentOff : 0,
  );

  /// It has the looks of a Pix, and no bank would take it.
  String get _pix {
    final amount = (_total / 100).toStringAsFixed(2);
    return '00020101021226810014br.gov.bcb.pix2559pix.esgotado.invalid/qr/v2/'
        '${_idWith('fffc').replaceAll('-', '')}5204000053039865'
        '4${'${amount.length}'.padLeft(2, '0')}$amount'
        '5802BR5918ESGOTADO INGRESSOS6009SAO PAULO62070503***63040000';
  }

  /// As long as a real one, to be as hard to read. Whoever points a camera at
  /// it gets words, and a gate would not take them.
  static String _codeOf(DemoSeat seat) =>
      'Este ingresso é da demonstração do Esgotado, e não abre nenhuma porta. '
              '${seat.sector}, fileira ${seat.row}, assento ${seat.number}.'
          .padRight(221);

  String _idWith(String kind, {int part = 0}) =>
      'de30$kind-${'$part'.padLeft(4, '0')}-4000-8000-'
      '${'$number'.padLeft(12, '0')}';
}
