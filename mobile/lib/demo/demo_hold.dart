import 'package:soldout/demo/demo_coupon.dart';
import 'package:soldout/demo/demo_price.dart';
import 'package:soldout/demo/demo_seats.dart';

/// Seats of the demo that are kept for the person.
class DemoHold({
  required final String id,
  required final String key,
  required final DemoSeats from,
  required final DateTime expiresAt,
  required var List<DemoSeat> seats,
}) {
  String status = 'ACTIVE';

  /// From then on the seats wait for the money, and cannot be let go.
  bool hasOrder = false;

  bool get isOpen => status == 'ACTIVE';

  bool isPastDueAt(DateTime now) => !now.isBefore(expiresAt);

  /// The seats go back on sale, or are of the person for good.
  void end(String status, {bool isSold = false}) {
    this.status = status;
    from.turn(seats, isSold ? .sold : .available);
    seats = const [];
  }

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
