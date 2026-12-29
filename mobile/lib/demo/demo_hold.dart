import 'package:soldout/demo/demo_coupon.dart';
import 'package:soldout/demo/demo_price.dart';
import 'package:soldout/demo/demo_seats.dart';

/// Seats of the demo that are kept for the person.
class DemoHold({
  /// Every one has its own, which goes in its id.
  required final int number,
  required final String key,
  required final DemoSeats from,
  required final DateTime expiresAt,
  required var List<DemoSeat> seats,
}) {
  String status = 'ACTIVE';

  /// From then on the seats wait for the money, and cannot be let go.
  bool hasOrder = false;

  String get id => 'de30ffff-0000-4000-8000-${'$number'.padLeft(12, '0')}';

  bool get isOpen => status == 'ACTIVE';

  bool isPastDueAt(DateTime now) => !now.isBefore(expiresAt);

  /// The seats go back on sale, or are of the person for good.
  void end(String status, {bool isSold = false}) {
    this.status = status;
    from.turn(seats, isSold ? .sold : .available);
    seats = const [];
  }

  /// What it takes to have it again when the app opens.
  Map<String, Object?> toMemory() => {
    'number': number,
    'key': key,
    'eventId': from.event.id,
    'expiresAt': expiresAt.toIso8601String(),
    'seatIds': [for (final seat in seats) seat.id],
    'status': status,
    'hasOrder': hasOrder,
  };

  Map<String, Object?> toJson({bool hasCoupon = false}) => {
    'holdId': id,
    'eventId': from.event.id,
    'status': status,
    'expiresAt': expiresAt.toIso8601String(),
    'seats': [
      for (final seat in seats)
        {
          'seatId': seat.id,
          'sectorName': seat.sector,
          'row': seat.row,
          'number': seat.number,
          'price': seat.price,
          'options': [
            for (final type in ['FULL', 'HALF'])
              {
                'type': type,
                ...DemoPrice.of(
                  seat.price,
                  isHalf: type == 'HALF',
                  percentOff: hasCoupon ? DemoCoupon.percentOff : 0,
                ).toJson(),
              },
          ],
        },
    ],
    'total': seats.fold<double>(0, (sum, seat) => sum + seat.price),
    'coupon': hasCoupon
        ? {'code': DemoCoupon.code, 'percentOff': DemoCoupon.percentOff}
        : null,
  };
}
